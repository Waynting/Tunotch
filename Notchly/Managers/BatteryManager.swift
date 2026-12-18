//
//  BatteryManager.swift
//  Notchly
//
//  Created by n0xbyte on 16.03.2026.
//

import Foundation
import IOKit
import IOKit.ps
import Combine

final class BatteryManager: ObservableObject {
    @Published var batteryLevel: Int = 0
    @Published var isCharging: Bool = false
    @Published var isBatteryAvailable: Bool = true
    @Published var powerSource: String = "Unknown"

    // Fork: upstream read the battery every 15 s from a timer. It now updates when
    // macOS reports a power source change.
    private var runLoopSource: CFRunLoopSource?
    private var needsUpdateAfterMusic = false
    private var musicContentCancellable: AnyCancellable?
    private let musicManager: MusicManager

    init(musicManager: MusicManager) {
        self.musicManager = musicManager

        updateBatteryInfo()
        startMonitoring()
    }

    deinit {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
    }

    func startMonitoring() {
        guard runLoopSource == nil else { return }

        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let manager = Unmanaged<BatteryManager>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                manager.handlePowerSourceChange()
            }
        }
        if let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            runLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }

        // Updates are held back while music is shown, as upstream did; catch up
        // as soon as it is not.
        musicContentCancellable = musicManager.hasNowPlayingContentPublisher
            .sink { [weak self] hasContent in
                guard let self, !hasContent, self.needsUpdateAfterMusic else { return }
                self.needsUpdateAfterMusic = false
                self.updateBatteryInfo()
            }
    }

    private func handlePowerSourceChange() {
        guard !shouldPauseBatteryUpdates else {
            needsUpdateAfterMusic = true
            return
        }

        updateBatteryInfo()
    }

    private var shouldPauseBatteryUpdates: Bool {
        musicManager.hasNowPlayingContent
    }

    func updateBatteryInfo() {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              let source = sources.first,
              let description = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.isBatteryAvailable {
                    self.isBatteryAvailable = false
                }
                if self.powerSource != "Unknown" {
                    self.powerSource = "Unknown"
                }
            }
            return
        }

        let current = description[kIOPSCurrentCapacityKey as String] as? Int ?? 0
        let max = description[kIOPSMaxCapacityKey as String] as? Int ?? 100
        let charging = description[kIOPSIsChargingKey as String] as? Bool ?? false
        let powerSourceState = description[kIOPSPowerSourceStateKey as String] as? String ?? ""
        let percent = max > 0 ? Int((Double(current) / Double(max)) * 100.0) : 0

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let nextIsCharging = charging || powerSourceState == kIOPSACPowerValue

            if self.batteryLevel != percent {
                self.batteryLevel = percent
            }
            if self.isCharging != nextIsCharging {
                self.isCharging = nextIsCharging
            }
            if !self.isBatteryAvailable {
                self.isBatteryAvailable = true
            }
            if self.powerSource != powerSourceState {
                self.powerSource = powerSourceState
            }
        }
    }
}

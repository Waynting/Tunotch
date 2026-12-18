//
//  PowerStateMonitor.swift
//  Notchly
//
//  Fork: one place that says whether the work the app does in the background
//  can be seen by anyone. Pollers and animations pause while the display is
//  asleep (and, for background checks, while the screen is locked) and pick up
//  again, with one refresh, when it wakes.
//

import AppKit
import Combine

@MainActor
final class PowerStateMonitor: ObservableObject {
    @Published private(set) var isDisplayAwake = true
    @Published private(set) var isScreenLocked = false
    @Published private(set) var isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled

    /// Background checks may run: the display is on and the user is past the lock screen.
    var allowsBackgroundWork: Bool {
        isDisplayAwake && !isScreenLocked
    }

    /// Emits the current value first, then every change. `@Published` emits before
    /// the property is set, so subscribers must use the value, not re-read the property.
    var allowsBackgroundWorkPublisher: AnyPublisher<Bool, Never> {
        $isDisplayAwake
            .combineLatest($isScreenLocked)
            .map { awake, locked in awake && !locked }
            .removeDuplicates()
            .eraseToAnyPublisher()
    }

    var displayAwakePublisher: AnyPublisher<Bool, Never> {
        $isDisplayAwake.removeDuplicates().eraseToAnyPublisher()
    }

    private var workspaceObservers: [NSObjectProtocol] = []
    private var powerStateObserver: NSObjectProtocol?
    private var lockStateCancellable: AnyCancellable?

    init(lockScreenModel: LockScreenOverlayModel) {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers = [
            workspaceCenter.addObserver(
                forName: NSWorkspace.screensDidSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.setDisplayAwake(false) }
            },
            workspaceCenter.addObserver(
                forName: NSWorkspace.screensDidWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.setDisplayAwake(true) }
            }
        ]

        // Posted on an arbitrary thread; the queue moves it to the main one.
        powerStateObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                let enabled = ProcessInfo.processInfo.isLowPowerModeEnabled
                guard let self, self.isLowPowerModeEnabled != enabled else { return }
                self.isLowPowerModeEnabled = enabled
            }
        }

        lockStateCancellable = lockScreenModel.$state
            .map { $0 == .locked }
            .removeDuplicates()
            .sink { [weak self] locked in
                guard let self, self.isScreenLocked != locked else { return }
                self.isScreenLocked = locked
            }
    }

    deinit {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            workspaceCenter.removeObserver(observer)
        }
        if let powerStateObserver {
            NotificationCenter.default.removeObserver(powerStateObserver)
        }
    }

    private func setDisplayAwake(_ awake: Bool) {
        guard isDisplayAwake != awake else { return }
        isDisplayAwake = awake
    }
}

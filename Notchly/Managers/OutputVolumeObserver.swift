//
//  OutputVolumeObserver.swift
//  Notchly
//
//  Fork: tells MusicManager when the output volume or mute state changes, so
//  it no longer has to read them every few seconds. Listens on the same
//  properties MusicManager reads (volume and mute on the main element, or on
//  channels 1 and 2), and moves its listeners when the default output device
//  changes.
//

import CoreAudio
import Foundation

@MainActor
final class OutputVolumeObserver {
    private struct Registration {
        let objectID: AudioObjectID
        var address: AudioObjectPropertyAddress
        let block: AudioObjectPropertyListenerBlock
    }

    private static let watchedElements: [AudioObjectPropertyElement] = [
        AudioObjectPropertyElement(kAudioObjectPropertyElementMain),
        AudioObjectPropertyElement(1),
        AudioObjectPropertyElement(2)
    ]

    private static let watchedSelectors: [AudioObjectPropertySelector] = [
        kAudioDevicePropertyVolumeScalar,
        kAudioDevicePropertyMute
    ]

    private let onVolumeChange: () -> Void
    private let onDeviceChange: () -> Void
    private var defaultDeviceRegistration: Registration?
    private var deviceRegistrations: [Registration] = []
    private var observedDeviceID: AudioDeviceID?

    /// - Parameters:
    ///   - onVolumeChange: called on the main queue after volume or mute changes.
    ///   - onDeviceChange: called on the main queue after the default output device changes.
    init(onVolumeChange: @escaping () -> Void, onDeviceChange: @escaping () -> Void) {
        self.onVolumeChange = onVolumeChange
        self.onDeviceChange = onDeviceChange
    }

    var isStarted: Bool {
        defaultDeviceRegistration != nil
    }

    func start() {
        guard defaultDeviceRegistration == nil else { return }

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: AudioObjectPropertyElement(kAudioObjectPropertyElementMain)
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.handleDefaultDeviceChange()
            }
        }
        let systemObject = AudioObjectID(kAudioObjectSystemObject)
        if AudioObjectAddPropertyListenerBlock(systemObject, &address, DispatchQueue.main, block) == noErr {
            defaultDeviceRegistration = Registration(objectID: systemObject, address: address, block: block)
        }

        attachDeviceListeners()
    }

    func stop() {
        detachDeviceListeners()
        if let registration = defaultDeviceRegistration {
            remove(registration)
        }
        defaultDeviceRegistration = nil
    }

    private func handleDefaultDeviceChange() {
        attachDeviceListeners()
        onDeviceChange()
    }

    private func attachDeviceListeners() {
        let deviceID = Self.defaultOutputDeviceID()
        guard deviceID != observedDeviceID || deviceRegistrations.isEmpty else { return }

        detachDeviceListeners()
        observedDeviceID = deviceID
        guard let deviceID else { return }

        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.onVolumeChange()
            }
        }

        for selector in Self.watchedSelectors {
            for element in Self.watchedElements {
                var address = AudioObjectPropertyAddress(
                    mSelector: selector,
                    mScope: AudioObjectPropertyScope(kAudioDevicePropertyScopeOutput),
                    mElement: element
                )
                guard AudioObjectHasProperty(deviceID, &address),
                      AudioObjectAddPropertyListenerBlock(deviceID, &address, DispatchQueue.main, block) == noErr else {
                    continue
                }
                deviceRegistrations.append(Registration(objectID: deviceID, address: address, block: block))
            }
        }
    }

    private func detachDeviceListeners() {
        for registration in deviceRegistrations {
            remove(registration)
        }
        deviceRegistrations = []
        observedDeviceID = nil
    }

    private func remove(_ registration: Registration) {
        var address = registration.address
        _ = AudioObjectRemovePropertyListenerBlock(
            registration.objectID,
            &address,
            DispatchQueue.main,
            registration.block
        )
    }

    private static func defaultOutputDeviceID() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: AudioObjectPropertyElement(kAudioObjectPropertyElementMain)
        )
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        guard status == noErr, deviceID != AudioDeviceID(kAudioObjectUnknown) else { return nil }
        return deviceID
    }
}

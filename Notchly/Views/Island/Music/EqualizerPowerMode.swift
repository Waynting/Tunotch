//
//  EqualizerPowerMode.swift
//  Notchly
//
//  Fork: lets the equalizer bars stop while the display is asleep and animate
//  at a lower frame rate in Low Power Mode.
//

import SwiftUI

nonisolated enum EqualizerPowerMode: Equatable, Sendable {
    case normal
    case lowPower
    case suspended

    init(isDisplayAwake: Bool, isLowPowerModeEnabled: Bool) {
        if !isDisplayAwake {
            self = .suspended
        } else if isLowPowerModeEnabled {
            self = .lowPower
        } else {
            self = .normal
        }
    }
}

extension EnvironmentValues {
    @Entry var equalizerPowerMode: EqualizerPowerMode = .normal
}

/// Puts the power monitor's state into the environment of the island.
struct EqualizerPowerModeModifier: ViewModifier {
    @ObservedObject var powerState: PowerStateMonitor

    func body(content: Content) -> some View {
        content.environment(
            \.equalizerPowerMode,
            EqualizerPowerMode(
                isDisplayAwake: powerState.isDisplayAwake,
                isLowPowerModeEnabled: powerState.isLowPowerModeEnabled
            )
        )
    }
}

//
//  ForkConfiguration.swift
//  Notchly
//
//  Switches that differ between this fork and upstream Notchly.
//

import Foundation

nonisolated enum ForkConfiguration {
    /// Upstream ships updates through Sparkle. Installing one would replace this
    /// fork with the official build, so the updater is never started here.
    static let allowsUpstreamUpdates = false
}

//
//  ForkConfiguration.swift
//  Notchly
//
//  Switches that differ between this fork and upstream Notchly.
//

import Foundation

nonisolated enum ForkConfiguration {
    /// Updates come from Tunotch's own GitHub releases, signed with Tunotch's own
    /// key (see Config/Info.plist), never from upstream. Debug builds do not
    /// update, so a release cannot replace a build that is being worked on.
    static let offersUpdates: Bool = {
#if DEBUG
        false
#else
        true
#endif
    }()
}

//
//  PlaybackTiming.swift
//  Tunotch
//
//  Fork: timing rules used by MusicManager to keep its background work small.
//

import Foundation

/// The views that show the playback position. The position is only ticked
/// forward while at least one of them is on screen.
nonisolated enum PlaybackProgressConsumer: Hashable, Sendable {
    case island
    case lockScreen
}

nonisolated enum PlaybackClock {
    /// Where playback is now, from the position last reported by the player.
    static func position(
        baseMs: Double,
        syncedAt: Date,
        rate: Double,
        durationMs: Double,
        now: Date = Date()
    ) -> Double {
        let delta = now.timeIntervalSince(syncedAt) * 1000.0 * rate
        return min(max(baseMs + delta, 0), max(durationMs, 0))
    }
}

/// How long to wait between checks for another player starting while the shown
/// one is paused. Each check launches a helper process, so the checks thin out
/// the longer nothing happens: the first few are as quick as they always were.
nonisolated enum PausedPlaybackScanSchedule {
    static let firstDelay = Duration.milliseconds(450)
    static let quickDelay = Duration.seconds(4)
    static let slowDelay = Duration.seconds(15)
    static let longestDelay = Duration.seconds(60)
    static let quickScans = 3
    static let slowScans = 4

    /// The delay before scan number `index`, counted from 0.
    static func delay(beforeScan index: Int) -> Duration {
        switch index {
        case ..<1:
            return firstDelay
        case 1...quickScans:
            return quickDelay
        case (quickScans + 1)...(quickScans + slowScans):
            return slowDelay
        default:
            return longestDelay
        }
    }
}

/// How long to wait before starting the Now Playing listener again after its
/// helper process exited by itself. A listener that keeps dying is retried more
/// and more slowly and then left alone; one that ran for a while starts over.
nonisolated struct ListenerRestartSchedule {
    static let delays: [Duration] = [.seconds(1), .seconds(2), .seconds(5), .seconds(15), .seconds(60)]
    static let settledAfter: TimeInterval = 180

    private var failures = 0
    private var lastExit: Date?

    /// The delay before the next start, or nil when it is time to give up.
    mutating func delayAfterExit(at now: Date) -> Duration? {
        if let lastExit, now.timeIntervalSince(lastExit) >= Self.settledAfter {
            failures = 0
        }
        lastExit = now
        guard failures < Self.delays.count else { return nil }
        defer { failures += 1 }
        return Self.delays[failures]
    }
}

import Foundation

/// Fork: the timing rules that keep background work small.
@MainActor
func testPowerTiming() {
    let synced = Date(timeIntervalSinceReferenceDate: 1_000)
    let position = { (seconds: Double, rate: Double) in
        PlaybackClock.position(
            baseMs: 30_000,
            syncedAt: synced,
            rate: rate,
            durationMs: 60_000,
            now: synced.addingTimeInterval(seconds)
        )
    }
    precondition(position(0, 1) == 30_000)
    precondition(position(10, 1) == 40_000)
    precondition(position(10, 2) == 50_000)
    precondition(position(10, 0) == 30_000)
    precondition(position(100, 1) == 60_000, "stops at the end of the track")
    precondition(position(-100, 1) == 0, "never goes below zero")

    let delays = (0..<12).map(PausedPlaybackScanSchedule.delay(beforeScan:))
    precondition(delays[0] == .milliseconds(450))
    precondition(delays[1...3].allSatisfy { $0 == .seconds(4) }, "the first scans are as quick as before")
    precondition(delays[4...7].allSatisfy { $0 == .seconds(15) })
    precondition(delays[8...].allSatisfy { $0 == .seconds(60) }, "the back-off is capped")
    precondition(zip(delays, delays.dropFirst()).allSatisfy { $0 <= $1 }, "never speeds up")

    var restarts = ListenerRestartSchedule()
    let exit = { (seconds: TimeInterval) in restarts.delayAfterExit(at: synced.addingTimeInterval(seconds)) }
    precondition(exit(0) == .seconds(1), "a listener that died is started again quickly")
    precondition([exit(2), exit(5), exit(11), exit(27)] == [.seconds(2), .seconds(5), .seconds(15), .seconds(60)])
    precondition(exit(90) == nil, "one that keeps dying is left alone")
    precondition(exit(90 + ListenerRestartSchedule.settledAfter) == .seconds(1), "a long run starts over")

    func event(_ kind: AgentEventKind, _ session: String, at seconds: TimeInterval) -> AgentEvent {
        AgentEvent(
            id: UUID(), source: "codex", kind: kind, title: "", message: nil, ttl: 4,
            createdAt: Date(timeIntervalSinceReferenceDate: seconds), sessionID: session, turnID: "t"
        )
    }
    let hour: TimeInterval = 60 * 60
    let timeout = CodexSessions.idleTimeout
    precondition(timeout >= 2 * hour, "long enough not to end a real session")
    var sessions = CodexSessions()
    precondition(sessions.nextExpiry() == nil)
    _ = sessions.receive(event(.started, "a", at: 0))
    _ = sessions.receive(event(.started, "b", at: 0))
    _ = sessions.receive(event(.accessRequest, "c", at: 0))
    let quiet = sessions
    _ = sessions.receive(event(.progress, "a", at: hour))
    precondition(sessions == quiet, "activity alone does not republish the sessions")
    precondition(sessions.nextExpiry() == Date(timeIntervalSinceReferenceDate: timeout))
    precondition(!sessions.expireIdleSessions(now: Date(timeIntervalSinceReferenceDate: timeout - 1)))
    precondition(sessions.expireIdleSessions(now: Date(timeIntervalSinceReferenceDate: timeout + 1)))
    precondition(sessions.count == 2, "b timed out; a was heard from later; c waits for an approval")
    precondition(sessions.pendingApproval != nil)
    precondition(sessions.nextExpiry() == Date(timeIntervalSinceReferenceDate: hour + timeout))
    precondition(sessions.expireIdleSessions(now: Date(timeIntervalSinceReferenceDate: hour + timeout + 1)))
    precondition(sessions.count == 1 && sessions.nextExpiry() == nil)
    print("Power timing passed.")
}

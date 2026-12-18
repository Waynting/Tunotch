import Foundation

struct CodexSessions: Equatable {
    /// Fork: a session that hears nothing for this long is taken to have ended
    /// without a stop hook (Codex was killed, the machine slept through it), so
    /// its running timer does not tick on forever. Codex sends a hook event on
    /// every model request and tool call, so a live session is never this quiet.
    /// Sessions waiting for an approval are kept, as upstream did.
    nonisolated static let idleTimeout: TimeInterval = 3 * 60 * 60

    private struct Session: Equatable {
        let turnID: String
        let startedAt: Date
        var approval: AgentEvent?
        /// When the last event for this session arrived. Not part of equality, so
        /// that progress events do not republish the sessions.
        var lastEventAt: Date

        static func == (lhs: Session, rhs: Session) -> Bool {
            lhs.turnID == rhs.turnID && lhs.startedAt == rhs.startedAt && lhs.approval == rhs.approval
        }
    }

    private var sessions: [String: Session] = [:]

    var count: Int { sessions.count }
    var oldestStart: Date? { sessions.values.map(\.startedAt).min() }
    var pendingApproval: AgentEvent? {
        sessions.values.compactMap(\.approval).min { $0.createdAt < $1.createdAt }
    }

    mutating func receive(_ event: AgentEvent) -> Bool {
        let id = event.sessionID
        let existing = sessions[id]
        let sameTurn = existing?.turnID == event.turnID || event.turnID.isEmpty || existing?.turnID == ""
        guard event.kind == .started || existing == nil || sameTurn else { return false }

        switch event.kind {
        case .started:
            if existing == nil || !sameTurn || event.turnID.isEmpty {
                sessions[id] = Session(turnID: event.turnID, startedAt: event.createdAt, lastEventAt: event.createdAt)
            }
        case .progress:
            guard existing != nil else { return false }
            sessions[id]?.approval = nil
        case .accessRequest:
            var session = existing ?? Session(
                turnID: event.turnID,
                startedAt: event.createdAt,
                lastEventAt: event.createdAt
            )
            if session.approval == nil { session.approval = event }
            sessions[id] = session
        case .clear, .completed, .failed, .cancelled:
            sessions[id] = nil
        case .waiting:
            break
        }
        if var session = sessions[id] {
            session.lastEventAt = max(session.lastEventAt, event.createdAt)
            sessions[id] = session
        }
        return true
    }

    /// Drops sessions that have been quiet for `timeout`. Returns whether any were dropped.
    mutating func expireIdleSessions(now: Date = Date(), timeout: TimeInterval = idleTimeout) -> Bool {
        let before = sessions.count
        sessions = sessions.filter { _, session in
            session.approval != nil || now.timeIntervalSince(session.lastEventAt) < timeout
        }
        return sessions.count != before
    }

    /// When the next session would expire, if nothing more is heard from it.
    func nextExpiry(timeout: TimeInterval = idleTimeout) -> Date? {
        sessions.values
            .filter { $0.approval == nil }
            .map { $0.lastEventAt.addingTimeInterval(timeout) }
            .min()
    }
}

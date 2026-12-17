//
//  SpotifyLocalPlayback.swift
//  Notchly
//
//  Fork feature: starts a playlist or album in the Spotify desktop app with
//  its scripting command `play track "<uri>"`. Used when no Spotify account is
//  connected, so it needs the Automation permission but no Client ID.
//

import AppKit

nonisolated enum SpotifyLocalPlayback {
    private static let bundleIdentifier = "com.spotify.client"

    /// Spotify does not report whether the URI could be played; only a failure
    /// to deliver the command throws.
    static func play(uri: String) async throws {
        guard let player = NSRunningApplication
            .runningApplications(withBundleIdentifier: bundleIdentifier).first else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(procNotFound))
        }
        let pid = player.processIdentifier

        try await Task.detached(priority: .userInitiated) {
            // 'spfy' / 'PCtx', from Spotify.app's scripting definition.
            let event = NSAppleEventDescriptor(
                eventClass: 0x73706679,
                eventID: 0x50437478,
                targetDescriptor: NSAppleEventDescriptor(processIdentifier: pid),
                returnID: -1,
                transactionID: 0
            )
            event.setParam(NSAppleEventDescriptor(string: uri), forKeyword: keyDirectObject)

            // Long enough to answer the Automation prompt on first use.
            let reply = try event.sendEvent(options: .waitForReply, timeout: 30)
            if let error = reply.paramDescriptor(forKeyword: keyErrorNumber), error.int32Value != 0 {
                throw NSError(domain: NSOSStatusErrorDomain, code: Int(error.int32Value))
            }
        }.value
    }

    static func message(for error: Error) -> String {
        switch (error as NSError).code {
        case Int(errAEEventNotPermitted):
            return "Allow Automation in Settings"
        case Int(procNotFound):
            return "Open Spotify to start playback."
        default:
            return "Spotify didn’t respond"
        }
    }
}

//
//  WhatsNewRelease.swift
//  Notchly
//
//  Created by n0xbyte on 19.07.2026.
//

import Foundation

struct WhatsNewRelease {
    static let version = "1.0.4"

    struct Feature: Identifiable {
        let id: String
        let title: String
        let description: String
    }

    let version: String
    let features: [Feature]

    static var current: WhatsNewRelease {
        WhatsNewRelease(
            version: version,
            features: [
                Feature(
                    id: "token-file",
                    title: "Updates without a password",
                    description: "macOS asks for your password one last time to move your Spotify sign-in. Later updates will not."
                ),
                Feature(
                    id: "albums",
                    title: "Playlists, albums or both",
                    description: "Choose what the island shows. With your Spotify account connected, your saved albums appear too."
                ),
                Feature(
                    id: "updates",
                    title: "Update in one click",
                    description: "Tunotch now tells you about new versions and installs them. You can also check from the menu bar."
                ),
                Feature(
                    id: "pin-links",
                    title: "Drag playlists onto the notch",
                    description: "This now works: drag a playlist or album from Spotify onto the notch to pin it, then click it to play."
                )
            ]
        )
    }
}

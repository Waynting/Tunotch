//
//  WhatsNewRelease.swift
//  Notchly
//
//  Created by n0xbyte on 19.07.2026.
//

import Foundation

struct WhatsNewRelease {
    static let version = "1.0.0"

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
                    id: "pin-links",
                    title: "Your playlists in the notch",
                    description: "Paste a Spotify share link in Settings to pin a playlist or album, then click it to play."
                ),
                Feature(
                    id: "add-button",
                    title: "Know what is already saved",
                    description: "With your Spotify account connected, a checkmark or a plus shows whether the song is in your playlist."
                ),
                Feature(
                    id: "smart-shuffle",
                    title: "Smart Shuffle indicator",
                    description: "A sparkle on the shuffle button shows when Spotify is mixing in recommendations."
                ),
                Feature(
                    id: "independent",
                    title: "A name of its own",
                    description: "Tunotch is based on Notchly and keeps its battery, Focus, lock screen and AI agent features."
                )
            ]
        )
    }
}

//
//  WhatsNewRelease.swift
//  Notchly
//
//  Created by n0xbyte on 19.07.2026.
//

import Foundation

struct WhatsNewRelease {
    static let version = "1.1.1"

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
                    id: "battery",
                    title: "Easier on the battery",
                    description: "Tunotch checks on players, volume, battery and the network far less often, and rests while the display is off."
                ),
                Feature(
                    id: "edit-pins",
                    title: "Arrange pins in the notch",
                    description: "Drag a cover sideways to move it, or right-click one to remove pins. A scroll bar below shows when there are more."
                ),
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
                )
            ]
        )
    }
}

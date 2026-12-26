//
//  UpstreamSettingsMigration.swift
//  Tunotch
//
//  Tunotch used to share its bundle identifier, and so its preferences, with
//  Notchly. On first launch this copies them over. Notchly's own preferences
//  are left untouched, and the Spotify sign-in has to be repeated because
//  keychain items are not copied.
//

import Foundation

enum UpstreamSettingsMigration {
    private static let upstreamDomain = "xyz.notchly.Notchly"
    private static let completedKey = "didMigrateNotchlySettings"

    static func runIfNeeded(defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: completedKey) else { return }
        defaults.set(true, forKey: completedKey)

        let stored = defaults.persistentDomain(forName: upstreamDomain) ?? [:]
        for (key, value) in settings(from: stored) where defaults.object(forKey: key) == nil {
            defaults.set(value, forKey: key)
        }
    }

    static func settings(from stored: [String: Any]) -> [String: Any] {
        stored.filter { key, _ in
            // Tied to the old app: Sparkle and window state, the login item,
            // the release notes it showed and the scopes of its sign-in.
            !key.hasPrefix("SU") &&
                !key.hasPrefix("NS") &&
                !["launchAtLogin", "lastPresentedWhatsNewVersion", "spotifyGrantedScopes"].contains(key)
        }
    }
}

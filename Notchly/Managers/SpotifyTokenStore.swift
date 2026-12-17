//
//  SpotifyTokenStore.swift
//  Notchly
//
//  Keeps the Spotify refresh token in a file only this user account can read.
//
//  It was in the login keychain up to 1.0.3. The keychain recognizes an app
//  without an Apple signing identity by the hash of one exact build, so every
//  update had to ask for the login password, twice.
//

import Foundation
import Security

nonisolated enum SpotifyTokenStore {
    static let defaultFileURL = URL.applicationSupportDirectory
        .appendingPathComponent("Tunotch", isDirectory: true)
        .appendingPathComponent("spotify-refresh-token")

    static func load() -> String? {
        if let token = read(from: defaultFileURL) {
            return token
        }
        // Asks for the password one last time when an older build stored it.
        guard let token = SpotifyKeychainToken.load() else { return nil }
        if write(token, to: defaultFileURL) {
            SpotifyKeychainToken.erase()
        }
        return token
    }

    @discardableResult
    static func save(_ token: String) -> Bool {
        let isFirst = read(from: defaultFileURL) == nil
        guard write(token, to: defaultFileURL) else { return false }
        if isFirst {
            SpotifyKeychainToken.erase()
        }
        return true
    }

    static func delete() {
        try? FileManager.default.removeItem(at: defaultFileURL)
        SpotifyKeychainToken.erase()
    }

    // MARK: - File

    static func read(from url: URL) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let token = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return token.isEmpty ? nil : token
    }

    /// The file is created with its final permissions and then moved into
    /// place, so it is never readable by others and never half written.
    static func write(_ token: String, to url: URL) -> Bool {
        let manager = FileManager.default
        let directory = url.deletingLastPathComponent()
        var temporary = directory.appendingPathComponent("." + UUID().uuidString)
        do {
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            return false
        }
        guard manager.createFile(
            atPath: temporary.path,
            contents: Data(token.utf8),
            attributes: [.posixPermissions: 0o600]
        ) else {
            return false
        }

        // Keeps the sign-in out of Time Machine backups.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? temporary.setResourceValues(values)

        guard rename(temporary.path, url.path) == 0 else {
            try? manager.removeItem(at: temporary)
            return false
        }
        return true
    }
}

/// The token as stored by Tunotch 1.0.3 and older.
nonisolated enum SpotifyKeychainToken {
    static let defaultService = "io.github.waynting.Tunotch.spotify"

    private static func query(_ service: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "refresh-token"
        ]
    }

    static func load(service: String = defaultService) -> String? {
        var query = query(service)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, !data.isEmpty else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    /// Another build's item can be overwritten without a password but maybe not
    /// removed, so the token is blanked first in case the item has to stay.
    static func erase(service: String = defaultService) {
        let query = query(service) as CFDictionary
        let blank = [kSecValueData as String: Data()] as CFDictionary
        // Cleaning up is not worth a password prompt.
        SecKeychainSetUserInteractionAllowed(false)
        defer { SecKeychainSetUserInteractionAllowed(true) }
        guard SecItemUpdate(query, blank) != errSecItemNotFound else { return }
        SecItemDelete(query)
    }
}

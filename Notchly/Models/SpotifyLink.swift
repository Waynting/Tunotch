//
//  SpotifyLink.swift
//  Notchly
//
//  Fork feature: turns a pasted Spotify share link into something that can be
//  pinned, without a Spotify developer app or sign-in.
//

import Foundation

/// A playlist or album named by a share link or a Spotify URI.
nonisolated struct SpotifyLink: Equatable {
    let kind: SpotifyQuickItem.Kind
    let spotifyID: String

    /// Accepts `https://open.spotify.com/playlist/<id>?si=…` (also with an
    /// `/intl-xx/` prefix), `spotify:album:<id>` and the legacy
    /// `spotify:user:<user>:playlist:<id>`.
    init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts: [String]

        if trimmed.lowercased().hasPrefix("spotify:") {
            parts = trimmed.split(separator: ":").map(String.init)
        } else {
            let address = trimmed.contains("://") ? trimmed : "https://" + trimmed
            guard let components = URLComponents(string: address),
                  components.host?.lowercased() == "open.spotify.com" else {
                return nil
            }
            parts = components.path.split(separator: "/").map(String.init)
        }

        guard parts.count >= 2,
              let kind = SpotifyQuickItem.Kind(rawValue: parts[parts.count - 2].lowercased()),
              let spotifyID = parts.last,
              spotifyID.count == 22,
              spotifyID.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else {
            return nil
        }

        self.kind = kind
        self.spotifyID = spotifyID
    }

    init(item: SpotifyQuickItem) {
        kind = item.kind
        spotifyID = item.spotifyID
    }

    /// Every distinct link in text that separates them with spaces or newlines,
    /// as when several items are dragged at once.
    static func links(in text: String) -> [SpotifyLink] {
        text.split(whereSeparator: \.isWhitespace).reduce(into: []) { links, part in
            if let link = SpotifyLink(String(part)), !links.contains(link) {
                links.append(link)
            }
        }
    }

    /// Whether the text points to anything on Spotify, pinnable or not.
    static func mentionsSpotify(_ text: String) -> Bool {
        text.split(whereSeparator: \.isWhitespace).contains { part in
            let part = part.lowercased()
            return part.hasPrefix("spotify:") || part.contains("open.spotify.com/")
        }
    }

    var webURL: String {
        "https://open.spotify.com/" + kind.rawValue + "/" + spotifyID
    }
}

nonisolated enum SpotifyLinkError: Error, Equatable {
    case unsupportedLink
    case notFound
    case unavailable

    var userMessage: String {
        switch self {
        case .unsupportedLink:
            return "Paste a link to a Spotify playlist or album."
        case .notFound:
            return "Spotify could not find this. Private playlists can only be pinned from a connected account."
        case .unavailable:
            return "Could not reach Spotify. Try again."
        }
    }
}

/// Looks up names and covers through Spotify's public oEmbed endpoint, which
/// needs no Client ID.
nonisolated enum SpotifyLinkLookup {
    private struct Response: Decodable {
        let title: String?
        let thumbnailUrl: String?
    }

    private static let session = URLSession(configuration: .ephemeral)

    static func item(for link: SpotifyLink) async throws -> SpotifyQuickItem {
        var components = URLComponents(string: "https://open.spotify.com/oembed")
        components?.queryItems = [URLQueryItem(name: "url", value: link.webURL)]
        guard let url = components?.url else { throw SpotifyLinkError.unsupportedLink }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch {
            throw SpotifyLinkError.unavailable
        }

        switch (response as? HTTPURLResponse)?.statusCode {
        case 200:
            return try item(for: link, oEmbed: data)
        case 400, 404:
            throw SpotifyLinkError.notFound
        default:
            throw SpotifyLinkError.unavailable
        }
    }

    static func item(for link: SpotifyLink, oEmbed data: Data) throws -> SpotifyQuickItem {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let response = try? decoder.decode(Response.self, from: data) else {
            throw SpotifyLinkError.unavailable
        }
        let title = (response.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return SpotifyQuickItem(
            kind: link.kind,
            spotifyID: link.spotifyID,
            name: title.isEmpty ? "Untitled" : title,
            imageURL: response.thumbnailUrl
        )
    }
}

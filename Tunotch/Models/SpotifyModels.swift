//
//  SpotifyModels.swift
//  Tunotch
//
//  Spotify Web API payloads used by the playlist features of this fork.
//  Decoded with `JSONDecoder.KeyDecodingStrategy.convertFromSnakeCase`.
//

import Foundation

/// What the "add to playlist" control in the expanded island should show.
nonisolated enum SpotifyTrackAddState: Equatable {
    /// Nothing to offer: not connected, or the playing track is unknown.
    case hidden
    /// Playing from a playlist the user can edit, and the track is not in it:
    /// one click adds it there.
    case canAddToContext
    /// Playing from a playlist the user can edit, and the track is already in
    /// it. The user can still pick another playlist.
    case inPlaylist
    /// Anything else (not playing from an editable playlist, or its tracks
    /// could not be read): the user picks where to add it.
    case needsPlaylistChoice
    /// A request to add the track is in flight.
    case adding

    var isActionable: Bool {
        self == .canAddToContext || self == .inPlaylist || self == .needsPlaylistChoice
    }
}

/// What the "like" control in the expanded island should show.
nonisolated enum SpotifyTrackLikeState: Equatable {
    /// Nothing to offer: not connected, not permitted, or the track is unknown.
    case hidden
    case notLiked
    /// The playing track is in the user's Liked Songs.
    case liked

    var toggled: SpotifyTrackLikeState {
        switch self {
        case .hidden: return .hidden
        case .notLiked: return .liked
        case .liked: return .notLiked
        }
    }
}

/// What the playlist list in the expanded island is being used for.
nonisolated enum SpotifyPlaylistPanelMode: Equatable {
    /// Pick a playlist to start playing.
    case browse
    /// Pick a playlist to add the playing track to.
    case addTrack
}

nonisolated struct SpotifyImage: Decodable, Hashable {
    let url: String
}

nonisolated struct SpotifyOwner: Decodable, Hashable {
    let id: String?
    let displayName: String?
}

nonisolated struct SpotifyPlaylist: Decodable, Identifiable, Hashable {
    let id: String
    let name: String?
    let uri: String
    let images: [SpotifyImage]?
    let owner: SpotifyOwner?
    let collaborative: Bool?
    let snapshotId: String?

    var displayName: String {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled" : trimmed
    }

    /// Spotify lists images largest first. Prefer the mid-size one for thumbnails.
    var thumbnailURL: URL? {
        guard let images, !images.isEmpty else { return nil }
        let image = images.count >= 3 ? images[1] : images[0]
        return URL(string: image.url)
    }
}

nonisolated struct SpotifyArtist: Decodable, Hashable {
    let name: String?
}

nonisolated struct SpotifyAlbum: Decodable, Hashable {
    let id: String?
    let name: String?
    let images: [SpotifyImage]?
    let artists: [SpotifyArtist]?
}

/// Something the island can start playing: a playlist or an album.
/// Pinned items are stored in this form, so the strip can be drawn before the
/// library has loaded.
nonisolated struct SpotifyQuickItem: Codable, Identifiable, Hashable {
    enum Kind: String, Codable {
        case playlist
        case album
    }

    let kind: Kind
    let spotifyID: String
    var name: String
    /// The album's artists. Unused for playlists.
    var subtitle: String?
    var imageURL: String?

    var id: String {
        Self.identifier(kind: kind, spotifyID: spotifyID)
    }

    var uri: String {
        "spotify:" + kind.rawValue + ":" + spotifyID
    }

    var thumbnailURL: URL? {
        guard let imageURL else { return nil }
        return URL(string: imageURL)
    }

    static func identifier(kind: Kind, spotifyID: String) -> String {
        kind.rawValue + ":" + spotifyID
    }

    init(kind: Kind, spotifyID: String, name: String, subtitle: String? = nil, imageURL: String? = nil) {
        self.kind = kind
        self.spotifyID = spotifyID
        self.name = name
        self.subtitle = subtitle
        self.imageURL = imageURL
    }

    init(playlist: SpotifyPlaylist) {
        kind = .playlist
        spotifyID = playlist.id
        name = playlist.displayName
        subtitle = nil
        imageURL = playlist.thumbnailURL?.absoluteString
    }

    init?(album: SpotifyAlbum) {
        guard let albumID = album.id, !albumID.isEmpty else { return nil }

        let trimmedName = (album.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let artistNames = (album.artists ?? []).compactMap(\.name).filter { !$0.isEmpty }
        let images = album.images ?? []

        kind = .album
        spotifyID = albumID
        name = trimmedName.isEmpty ? "Untitled" : trimmedName
        subtitle = artistNames.isEmpty ? nil : artistNames.joined(separator: ", ")
        // Spotify lists images largest first. Prefer the mid-size one for thumbnails.
        imageURL = images.isEmpty ? nil : (images.count >= 3 ? images[1].url : images[0].url)
    }
}

nonisolated struct SpotifySavedAlbumEntry: Decodable {
    let album: SpotifyAlbum?
}

nonisolated struct SpotifySavedAlbumsPage: Decodable {
    let items: [SpotifyLenient<SpotifySavedAlbumEntry>]?
    let next: String?
}

/// Decodes to `nil` instead of failing the surrounding page when one element is
/// `null` or malformed. Spotify returns `null` entries for unavailable items.
nonisolated struct SpotifyLenient<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: Decoder) throws {
        value = try? Value(from: decoder)
    }
}

nonisolated struct SpotifyPlaylistPage: Decodable {
    let items: [SpotifyLenient<SpotifyPlaylist>]?
    let next: String?
}

nonisolated struct SpotifyURIReference: Decodable {
    let uri: String?
}

nonisolated struct SpotifyPlaylistEntry: Decodable {
    /// Current field name.
    let item: SpotifyURIReference?
    /// Deprecated field name, still returned alongside `item`.
    let track: SpotifyURIReference?

    var uri: String? {
        item?.uri ?? track?.uri
    }
}

nonisolated struct SpotifyPlaylistItemsPage: Decodable {
    let items: [SpotifyLenient<SpotifyPlaylistEntry>]?
    let next: String?
}

nonisolated struct SpotifyPlaybackContext: Decodable {
    let type: String?
    let uri: String?

    /// The playlist ID when playback comes from a playlist, otherwise `nil`.
    var playlistID: String? {
        guard type == "playlist", let uri else { return nil }
        // "spotify:playlist:<id>" and the legacy "spotify:user:<user>:playlist:<id>".
        let parts = uri.split(separator: ":")
        guard let index = parts.lastIndex(of: "playlist"), index + 1 < parts.count else {
            return nil
        }
        return String(parts[index + 1])
    }

    /// The album ID when playback comes from an album, otherwise `nil`.
    var albumID: String? {
        guard type == "album", let uri else { return nil }
        let parts = uri.split(separator: ":")
        guard let index = parts.lastIndex(of: "album"), index + 1 < parts.count else {
            return nil
        }
        return String(parts[index + 1])
    }
}

nonisolated struct SpotifyPlaybackItem: Decodable {
    let uri: String?
    let name: String?
    let isLocal: Bool?
    /// Present when Spotify relinked the track to another market's version.
    let linkedFrom: SpotifyURIReference?
    let album: SpotifyAlbum?

    /// The URIs under which this track may sit in the user's Liked Songs: its
    /// own, then the one it was relinked from. Empty for anything that cannot
    /// be saved as a track (local files, episodes).
    var libraryTrackURIs: [String] {
        guard isLocal != true, let uri, uri.hasPrefix("spotify:track:") else { return [] }
        guard let original = linkedFrom?.uri, original.hasPrefix("spotify:track:"), original != uri else {
            return [uri]
        }
        return [uri, original]
    }
}

nonisolated struct SpotifyPlaybackState: Decodable {
    let isPlaying: Bool?
    let shuffleState: Bool?
    let smartShuffle: Bool?
    let context: SpotifyPlaybackContext?
    let item: SpotifyPlaybackItem?
}

nonisolated struct SpotifyDevice: Decodable {
    let id: String?
    let name: String?
    let type: String?
    let isActive: Bool?
    let isRestricted: Bool?
}

nonisolated struct SpotifyDevicesResponse: Decodable {
    let devices: [SpotifyDevice]?
}

nonisolated struct SpotifyProfile: Decodable {
    let id: String?
    let displayName: String?
}

nonisolated struct SpotifySnapshotResponse: Decodable {
    let snapshotId: String?
}

nonisolated struct SpotifyTokenResponse: Decodable {
    let accessToken: String
    let expiresIn: Double?
    let refreshToken: String?
    /// Space-separated scopes the token was granted.
    let scope: String?
}

/// How long to stay away from the Web API after an HTTP 429.
nonisolated enum SpotifyRateLimit {
    /// Used when Spotify sends no usable `Retry-After`.
    static let fallbackDelay: TimeInterval = 30
    /// A used-up quota can ask for hours; a day is the most that is believed.
    static let longestDelay: TimeInterval = 24 * 60 * 60

    /// The wait Spotify asked for in `Retry-After` (seconds), kept within bounds.
    static func delay(retryAfter header: String?) -> TimeInterval {
        let trimmed = (header ?? "").trimmingCharacters(in: .whitespaces)
        guard let seconds = Double(trimmed), seconds.isFinite else { return fallbackDelay }
        return min(max(seconds, 1), longestDelay)
    }
}

nonisolated enum SpotifyAPIError: Error, Equatable {
    case notConnected
    case missingClientID
    case invalidResponse
    case callbackServerUnavailable
    case authorization(String)
    case rateLimited
    case http(status: Int, message: String)

    var userMessage: String {
        switch self {
        case .notConnected:
            return "Spotify is not connected."
        case .missingClientID:
            return "Enter your Spotify Client ID first."
        case .invalidResponse:
            return "Spotify sent an unexpected response."
        case .callbackServerUnavailable:
            return "Could not listen for the Spotify sign-in callback."
        case .authorization(let message):
            return message
        case .rateLimited:
            return "Spotify is limiting requests. Try again later."
        case .http(let status, let message):
            return message.isEmpty ? "Spotify request failed (\(status))." : message
        }
    }
}

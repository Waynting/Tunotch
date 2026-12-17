//
//  SpotifyIslandContent.swift
//  Notchly
//
//  Fork feature: whether the island offers playlists, albums or both.
//

import Foundation

nonisolated enum SpotifyIslandContent: String, CaseIterable, Identifiable {
    case playlists
    case albums
    case both

    /// How many library items stand in until something is pinned.
    private static let suggestionCount = 8

    var id: String { rawValue }

    var title: String {
        switch self {
        case .playlists: "Playlists"
        case .albums: "Albums"
        case .both: "Both"
        }
    }

    func includes(_ kind: SpotifyQuickItem.Kind) -> Bool {
        switch self {
        case .playlists: kind == .playlist
        case .albums: kind == .album
        case .both: true
        }
    }

    /// The quick strip: the pinned items of this type, or the start of the
    /// library until one is pinned. Playlists and albums alternate there, so a
    /// long list of playlists does not push every album out.
    func quickItems(
        pinned: [SpotifyQuickItem],
        playlists: [SpotifyQuickItem],
        savedAlbums: [SpotifyQuickItem]
    ) -> [SpotifyQuickItem] {
        let visiblePins = pinned.filter { includes($0.kind) }
        guard visiblePins.isEmpty else { return visiblePins }

        let playlists = includes(.playlist) ? Array(playlists.prefix(Self.suggestionCount)) : []
        let albums = includes(.album) ? Array(savedAlbums.prefix(Self.suggestionCount)) : []
        var items: [SpotifyQuickItem] = []
        for index in 0..<max(playlists.count, albums.count) {
            if index < playlists.count { items.append(playlists[index]) }
            if index < albums.count { items.append(albums[index]) }
        }
        return Array(items.prefix(Self.suggestionCount))
    }

    /// Everything of this type that can be started: pinned items first, then
    /// the remaining playlists, then the remaining saved albums.
    func browseItems(
        pinned: [SpotifyQuickItem],
        playlists: [SpotifyQuickItem],
        savedAlbums: [SpotifyQuickItem]
    ) -> [SpotifyQuickItem] {
        let pinnedIDs = Set(pinned.map(\.id))
        let remaining = (playlists + savedAlbums).filter { !pinnedIDs.contains($0.id) }
        return (pinned + remaining).filter { includes($0.kind) }
    }
}

import Foundation

func testSpotifyIslandContent() {
    func items(_ kind: SpotifyQuickItem.Kind, _ count: Int) -> [SpotifyQuickItem] {
        (0..<count).map { SpotifyQuickItem(kind: kind, spotifyID: "\($0)", name: "\($0)") }
    }
    let playlists = items(.playlist, 20)
    let albums = items(.album, 2)
    func quick(_ content: SpotifyIslandContent, pinned: [SpotifyQuickItem] = []) -> [SpotifyQuickItem] {
        content.quickItems(pinned: pinned, playlists: playlists, savedAlbums: albums)
    }

    precondition(quick(.playlists) == Array(playlists.prefix(8)))
    precondition(quick(.albums) == albums)
    precondition(quick(.both).count == 8 && quick(.both).filter { $0.kind == .album } == albums)

    // Pins of a hidden type do not keep the saved albums out of the strip.
    let pinned = [playlists[5], albums[1]]
    precondition(quick(.both, pinned: pinned) == pinned)
    precondition(quick(.playlists, pinned: pinned) == [playlists[5]])
    precondition(quick(.albums, pinned: [playlists[5]]) == albums)

    let browse = SpotifyIslandContent.albums.browseItems(pinned: pinned, playlists: playlists, savedAlbums: albums)
    precondition(browse == [albums[1], albums[0]])
    let all = SpotifyIslandContent.both.browseItems(pinned: pinned, playlists: playlists, savedAlbums: albums)
    precondition(all.count == 22 && Array(all.prefix(2)) == pinned)
    precondition(SpotifyIslandContent.both.quickItems(pinned: [], playlists: [], savedAlbums: []).isEmpty)

    // Moving past a pin of the hidden type keeps the order that is visible.
    let mixed = [playlists[0], albums[0], playlists[1], playlists[2]]
    precondition(mixed.moving(playlists[0].id, to: playlists[1].id) == [albums[0], playlists[1], playlists[0], playlists[2]])
    precondition(mixed.moving(playlists[2].id, to: playlists[0].id) == [playlists[2], playlists[0], albums[0], playlists[1]])
    precondition(mixed.moving(playlists[0].id, to: "gone") == mixed)
    print("Spotify island content passed.")
}

func testSpotifyTrackLikes() {
    func item(_ uri: String?, linkedFrom: String? = nil, isLocal: Bool? = nil) -> SpotifyPlaybackItem {
        SpotifyPlaybackItem(
            uri: uri,
            name: nil,
            isLocal: isLocal,
            linkedFrom: linkedFrom.map { SpotifyURIReference(uri: $0) },
            album: nil
        )
    }

    precondition(item("spotify:track:a").libraryTrackURIs == ["spotify:track:a"])
    // A relinked track may be saved under either URI; the playing one comes first.
    precondition(item("spotify:track:a", linkedFrom: "spotify:track:b").libraryTrackURIs
        == ["spotify:track:a", "spotify:track:b"])
    precondition(item("spotify:track:a", linkedFrom: "spotify:track:a").libraryTrackURIs == ["spotify:track:a"])
    // Local files and episodes cannot be liked as tracks.
    precondition(item("spotify:local:x", isLocal: true).libraryTrackURIs.isEmpty)
    precondition(item("spotify:track:a", isLocal: true).libraryTrackURIs.isEmpty)
    precondition(item("spotify:episode:a").libraryTrackURIs.isEmpty)
    precondition(item(nil).libraryTrackURIs.isEmpty)

    precondition(SpotifyTrackLikeState.notLiked.toggled == .liked)
    precondition(SpotifyTrackLikeState.liked.toggled == .notLiked)
    precondition(SpotifyTrackLikeState.hidden.toggled == .hidden)
}

func testSpotifyRateLimit() {
    precondition(SpotifyRateLimit.delay(retryAfter: "7") == 7)
    precondition(SpotifyRateLimit.delay(retryAfter: " 3600 ") == 3600)
    precondition(SpotifyRateLimit.delay(retryAfter: "0") == 1)
    precondition(SpotifyRateLimit.delay(retryAfter: "-5") == 1)
    // A used-up quota can ask for hours, which is honoured up to a day.
    precondition(SpotifyRateLimit.delay(retryAfter: "40000") == 40000)
    precondition(SpotifyRateLimit.delay(retryAfter: "999999") == SpotifyRateLimit.longestDelay)
    for missing in [nil, "", "soon", "nan", "inf"] {
        precondition(SpotifyRateLimit.delay(retryAfter: missing) == SpotifyRateLimit.fallbackDelay)
    }
}

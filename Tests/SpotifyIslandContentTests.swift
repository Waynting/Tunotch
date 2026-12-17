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
    print("Spotify island content passed.")
}

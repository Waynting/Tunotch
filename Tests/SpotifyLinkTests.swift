import Foundation

func testSpotifyLinks() throws {
    let id = "37i9dQZF1DXcBWIGoYBM5M"
    for text in [
        "https://open.spotify.com/playlist/\(id)?si=abc123",
        " https://open.spotify.com/intl-ja/playlist/\(id)\n",
        "open.spotify.com/playlist/\(id)",
        "spotify:playlist:\(id)",
        "spotify:user:someone:playlist:\(id)"
    ] {
        let link = SpotifyLink(text)
        precondition(link?.kind == .playlist && link?.spotifyID == id, text)
    }
    precondition(SpotifyLink("https://open.spotify.com/album/\(id)")?.kind == .album)
    for text in [
        "",
        "https://open.spotify.com/track/\(id)",
        "https://open.spotify.com/playlist/short",
        "https://open.spotify.com.example.com/playlist/\(id)",
        "https://example.com/playlist/\(id)"
    ] {
        precondition(SpotifyLink(text) == nil, text)
    }

    let dragged = "https://open.spotify.com/playlist/\(id)?si=a\nspotify:album:\(id) title spotify:playlist:\(id)"
    precondition(SpotifyLink.links(in: dragged).map(\.kind) == [.playlist, .album])
    precondition(SpotifyLink.links(in: "").isEmpty)
    for text in [dragged, "https://open.spotify.com/track/\(id)", "spotify:artist:\(id)"] {
        precondition(SpotifyLink.mentionsSpotify(text), text)
    }
    for text in ["", "I like Spotify", "https://example.com/playlist/\(id)"] {
        precondition(!SpotifyLink.mentionsSpotify(text), text)
    }

    guard let link = SpotifyLink("spotify:album:\(id)") else { preconditionFailure() }
    let data = Data(#"{"title":"Global Warming","thumbnail_url":"https://example.com/a"}"#.utf8)
    let item = try SpotifyLinkLookup.item(for: link, oEmbed: data)
    precondition(item.uri == "spotify:album:\(id)" && item.name == "Global Warming")
    precondition(item.imageURL == "https://example.com/a")

    precondition(SpotifyTrackAddState.inPlaylist.isActionable && !SpotifyTrackAddState.adding.isActionable)
    print("Spotify links passed.")
}

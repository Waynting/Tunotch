//
//  SpotifyLinkDrop.swift
//  Notchly
//
//  Fork feature: lets playlists and albums be dragged from Spotify onto the
//  pinned card in Settings. The notch itself takes them too; see IslandDropCatcher.
//

import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// Calls `action` with the dropped links, or an empty list when what was
    /// dropped is not a playlist or album.
    func spotifyLinkDrop(
        isEnabled: Bool,
        action: @escaping ([SpotifyLink]) -> Void
    ) -> some View {
        modifier(SpotifyLinkDropModifier(isEnabled: isEnabled, action: action))
    }
}

private struct SpotifyLinkDropModifier: ViewModifier {
    let isEnabled: Bool
    let action: ([SpotifyLink]) -> Void

    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if isTargeted && isEnabled {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .onDrop(of: [.url, .plainText], isTargeted: $isTargeted) { providers in
                guard isEnabled else { return false }
                Task {
                    action(await providers.spotifyLinks())
                }
                return true
            }
    }
}

extension [NSItemProvider] {
    /// The distinct playlists and albums among the dropped items.
    func spotifyLinks() async -> [SpotifyLink] {
        var links: [SpotifyLink] = []
        for provider in self {
            for link in await Self.links(from: provider) where !links.contains(link) {
                links.append(link)
            }
        }
        return links
    }

    /// Text comes first because it can hold several links, while a URL holds
    /// one. The URL is used when the text is something else, such as a title.
    private static func links(from provider: NSItemProvider) async -> [SpotifyLink] {
        if provider.canLoadObject(ofClass: String.self) {
            let text: String? = await withCheckedContinuation { continuation in
                _ = provider.loadObject(ofClass: String.self) { text, _ in
                    continuation.resume(returning: text)
                }
            }
            let links = SpotifyLink.links(in: text ?? "")
            if !links.isEmpty { return links }
        }

        guard provider.canLoadObject(ofClass: URL.self) else { return [] }
        let url: URL? = await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                continuation.resume(returning: url)
            }
        }
        return SpotifyLink.links(in: url?.absoluteString ?? "")
    }
}

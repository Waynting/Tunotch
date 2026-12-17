//
//  SpotifyPlaylistViews.swift
//  Notchly
//
//  Fork feature: playlist controls shown in the expanded music island.
//

import SwiftUI

/// "Add to playlist" control, next to the track title.
struct SpotifyAddToPlaylistButton: View {
    let state: SpotifyTrackAddState
    let isChoosing: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                switch state {
                case .adding:
                    ProgressView()
                        .controlSize(.small)
                case .canAddToContext, .needsPlaylistChoice, .hidden:
                    Image(systemName: isChoosing ? "plus.circle.fill" : "plus.circle")
                        .foregroundStyle(.white.opacity(0.86))
                }
            }
            .font(.system(size: 18, weight: .semibold))
            .frame(width: 32, height: 32)
        }
        .buttonStyle(IslandControlButtonStyle())
        .allowsHitTesting(state.isActionable)
        .animation(.easeInOut(duration: 0.18), value: state)
    }
}

/// The quick strip: an "All" button followed by the pinned playlists.
/// Tapping a playlist starts it.
struct SpotifyPlaylistRow: View {
    let playlists: [SpotifyPlaylist]
    let activePlaylistID: String?
    let accentColor: Color
    let onSelect: (SpotifyPlaylist) -> Void
    let onBrowse: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 5) {
            Button(action: onBrowse) {
                VStack(spacing: 3) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.1))

                        Image(systemName: "list.bullet")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .frame(width: 34, height: 34)

                    Text("All")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                }
                .frame(width: 44)
                .padding(.vertical, 2)
            }
            .buttonStyle(IslandControlButtonStyle(pressedScale: 0.94, hoverScale: 1.04))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 5) {
                    ForEach(playlists) { playlist in
                        Button {
                            onSelect(playlist)
                        } label: {
                            SpotifyPlaylistTile(
                                playlist: playlist,
                                isActive: playlist.id == activePlaylistID,
                                accentColor: accentColor
                            )
                        }
                        .buttonStyle(IslandControlButtonStyle(pressedScale: 0.94, hoverScale: 1.04))
                    }
                }
                .padding(.horizontal, 1)
            }
        }
        .frame(height: IslandLayout.musicPlaylistRowHeight)
    }
}

/// The full, scrollable playlist list. Used both to start a playlist and to
/// pick the playlist the playing track is added to.
struct SpotifyPlaylistPanel: View {
    let mode: SpotifyPlaylistPanelMode
    let playlists: [SpotifyPlaylist]
    let activePlaylistID: String?
    let accentColor: Color
    let onSelect: (SpotifyPlaylist) -> Void
    let onClose: () -> Void

    private var title: String {
        mode == .addTrack ? "Add to playlist" : "Playlists"
    }

    private var emptyText: String {
        mode == .addTrack ? "No playlists you can add to." : "No playlists."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(IslandControlButtonStyle())
            }
            .frame(height: 20)

            if playlists.isEmpty {
                Text(emptyText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(playlists) { playlist in
                            Button {
                                onSelect(playlist)
                            } label: {
                                SpotifyPlaylistListRow(
                                    playlist: playlist,
                                    mode: mode,
                                    isActive: playlist.id == activePlaylistID,
                                    accentColor: accentColor
                                )
                            }
                            .buttonStyle(SubtleHoverButtonStyle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
        .frame(height: IslandLayout.musicPlaylistPanelHeight, alignment: .top)
    }
}

private struct SpotifyPlaylistListRow: View {
    let playlist: SpotifyPlaylist
    let mode: SpotifyPlaylistPanelMode
    let isActive: Bool
    let accentColor: Color

    var body: some View {
        HStack(spacing: 9) {
            SpotifyPlaylistCover(playlist: playlist, size: 28, cornerRadius: 6)

            Text(playlist.displayName)
                .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                .foregroundStyle(.white.opacity(isActive ? 1.0 : 0.85))
                .lineLimit(1)

            Spacer(minLength: 6)

            if mode == .addTrack {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.55))
            } else if isActive {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accentColor)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct SpotifyPlaylistTile: View {
    let playlist: SpotifyPlaylist
    let isActive: Bool
    let accentColor: Color

    var body: some View {
        VStack(spacing: 3) {
            SpotifyPlaylistCover(playlist: playlist, size: 34, cornerRadius: 8)
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(isActive ? accentColor : .clear, lineWidth: 1.5)
                }

            Text(playlist.displayName)
                .font(.system(size: 9, weight: isActive ? .semibold : .medium))
                .foregroundStyle(.white.opacity(isActive ? 0.95 : 0.62))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(width: 52)
        .padding(.vertical, 2)
    }
}

private struct SpotifyPlaylistCover: View {
    let playlist: SpotifyPlaylist
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let url = playlist.thumbnailURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var placeholder: some View {
        ZStack {
            Color.white.opacity(0.08)

            Image(systemName: "music.note.list")
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
        }
    }
}

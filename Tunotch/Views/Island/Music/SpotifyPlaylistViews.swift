//
//  SpotifyPlaylistViews.swift
//  Tunotch
//
//  Fork feature: playlist controls shown in the expanded music island.
//

import SwiftUI

/// "Add to playlist" control, next to the track title. A checkmark means the
/// track is already in the playlist it is playing from; a filled plus means it
/// is not and one click adds it; an outlined plus opens the playlist picker.
struct SpotifyAddToPlaylistButton: View {
    let state: SpotifyTrackAddState
    let isChoosing: Bool
    let accentColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                switch state {
                case .adding:
                    ProgressView()
                        .controlSize(.small)
                case .inPlaylist:
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(accentColor)
                case .canAddToContext:
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(.white)
                case .needsPlaylistChoice, .hidden:
                    Image(systemName: "plus.circle")
                        .foregroundStyle(.white.opacity(isChoosing ? 1.0 : 0.7))
                }
            }
            .font(.system(size: 18, weight: .semibold))
            .frame(width: 32, height: 32)
        }
        .buttonStyle(IslandControlButtonStyle())
        .allowsHitTesting(state.isActionable)
        .animation(.easeInOut(duration: 0.18), value: state)
        .help(label)
        .accessibilityLabel(label)
    }

    private var label: String {
        switch state {
        case .inPlaylist:
            return "Already in this playlist. Click to add it to another one."
        case .canAddToContext:
            return "Not in this playlist yet. Click to add it."
        case .adding:
            return "Adding…"
        case .needsPlaylistChoice, .hidden:
            return "Add to a playlist"
        }
    }
}

/// "Like" control, next to the track title: a filled heart when the playing
/// track is in Liked Songs. Clicking it adds or removes the track.
struct SpotifyLikeButton: View {
    let state: SpotifyTrackLikeState
    let accentColor: Color
    let action: () -> Void

    private var isLiked: Bool { state == .liked }

    var body: some View {
        Button(action: action) {
            Image(systemName: isLiked ? "heart.fill" : "heart")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isLiked ? AnyShapeStyle(accentColor) : AnyShapeStyle(.white.opacity(0.7)))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 32, height: 32)
        }
        .buttonStyle(IslandControlButtonStyle())
        .animation(.easeInOut(duration: 0.18), value: state)
        .help(label)
        .accessibilityLabel(label)
    }

    private var label: String {
        isLiked ? "In your Liked Songs. Click to remove it." : "Add to Liked Songs"
    }
}

/// The quick strip: an "All" button followed by the pinned playlists and
/// albums. Tapping one starts it; right-clicking one starts editing the pins.
struct SpotifyPlaylistRow: View {
    let items: [SpotifyQuickItem]
    let activeItemID: String?
    let accentColor: Color
    let pins: SpotifyPinActions
    let onSelect: (SpotifyQuickItem) -> Void
    let onBrowse: () -> Void

    @State private var isEditing = false

    var body: some View {
        HStack(alignment: .top, spacing: 5) {
            Button {
                if isEditing {
                    withAnimation(.smooth(duration: 0.22, extraBounce: 0)) { isEditing = false }
                } else {
                    onBrowse()
                }
            } label: {
                VStack(spacing: 3) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(isEditing ? 0.9 : 0.1))

                        Image(systemName: isEditing ? "checkmark" : "list.bullet")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isEditing ? .black : .white.opacity(0.85))
                    }
                    .frame(width: 34, height: 34)

                    Text(isEditing ? "Done" : "All")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white.opacity(isEditing ? 0.95 : 0.62))
                        .lineLimit(1)
                }
                .frame(width: 44)
                .padding(.vertical, 2)
            }
            .buttonStyle(IslandControlButtonStyle(pressedScale: 0.94, hoverScale: 1.04))

            SpotifyPinStrip(
                items: items,
                activeItemID: activeItemID,
                accentColor: accentColor,
                pins: pins,
                isEditing: $isEditing,
                onSelect: onSelect
            )
        }
        .frame(height: IslandLayout.musicPlaylistRowHeight, alignment: .top)
    }
}

/// The full, scrollable list. Used both to start a playlist or album and to
/// pick the playlist the playing track is added to.
struct SpotifyPlaylistPanel: View {
    let mode: SpotifyPlaylistPanelMode
    let items: [SpotifyQuickItem]
    let activeItemID: String?
    let accentColor: Color
    let pins: SpotifyPinActions
    let onSelect: (SpotifyQuickItem) -> Void
    let onClose: () -> Void

    /// The row that was right-clicked; it offers to pin or unpin the item.
    @State private var editedItemID: String?

    private var title: String {
        mode == .addTrack ? "Add to playlist" : "Library"
    }

    private var emptyText: String {
        mode == .addTrack ? "No playlists you can add to." : "Nothing in your library yet."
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

            if items.isEmpty {
                Text(emptyText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(items) { item in
                            Button {
                                onSelect(item)
                            } label: {
                                SpotifyPlaylistListRow(
                                    item: item,
                                    mode: mode,
                                    isActive: item.id == activeItemID,
                                    accentColor: accentColor
                                )
                            }
                            .buttonStyle(SubtleHoverButtonStyle(cornerRadius: 8))
                            .overlay(alignment: .trailing) {
                                if mode == .browse, item.id == editedItemID {
                                    pinButton(item)
                                }
                            }
                            .onSecondaryClick {
                                guard mode == .browse else { return }
                                editedItemID = editedItemID == item.id ? nil : item.id
                            }
                        }
                    }
                }
            }
        }
        .frame(height: IslandLayout.musicPlaylistPanelHeight, alignment: .top)
    }

    private func pinButton(_ item: SpotifyQuickItem) -> some View {
        let isPinned = pins.isPinned(item)

        return Button {
            editedItemID = nil
            withAnimation(.smooth(duration: 0.22, extraBounce: 0)) { pins.togglePinned(item) }
        } label: {
            Label(isPinned ? "Unpin" : "Pin", systemImage: isPinned ? "pin.slash.fill" : "pin.fill")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.black)
                .padding(.horizontal, 9)
                .frame(height: 22)
                .background(Capsule().fill(.white))
        }
        .buttonStyle(.plain)
        .padding(.trailing, 6)
    }
}

private struct SpotifyPlaylistListRow: View {
    let item: SpotifyQuickItem
    let mode: SpotifyPlaylistPanelMode
    let isActive: Bool
    let accentColor: Color

    /// Albums carry their artist so they can be told apart from playlists.
    private var detail: String? {
        guard item.kind == .album else { return nil }
        guard let artist = item.subtitle, !artist.isEmpty else { return "Album" }
        return "Album · " + artist
    }

    var body: some View {
        HStack(spacing: 9) {
            SpotifyCoverView(item: item, size: 28, cornerRadius: 6)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                    .foregroundStyle(.white.opacity(isActive ? 1.0 : 0.85))
                    .lineLimit(1)

                if let detail {
                    Text(detail)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(1)
                }
            }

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

struct SpotifyPlaylistTile: View {
    static let width: CGFloat = 52

    let item: SpotifyQuickItem
    let isActive: Bool
    let accentColor: Color

    var body: some View {
        VStack(spacing: 3) {
            SpotifyCoverView(item: item, size: 34, cornerRadius: 8)
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(isActive ? accentColor : .clear, lineWidth: 1.5)
                }

            Text(item.name)
                .font(.system(size: 9, weight: isActive ? .semibold : .medium))
                .foregroundStyle(.white.opacity(isActive ? 0.95 : 0.62))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(width: Self.width)
        .padding(.vertical, 2)
    }
}

/// Cover art for a playlist or album, with a placeholder while it loads.
struct SpotifyCoverView: View {
    let item: SpotifyQuickItem
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let url = item.thumbnailURL {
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

            Image(systemName: item.kind == .album ? "square.stack" : "music.note.list")
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
        }
    }
}

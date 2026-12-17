//
//  IslandPinDrop.swift
//  Notchly
//
//  Fork feature: drag a playlist or album from Spotify onto the notch to pin
//  it. The island grows into a drop target and then confirms what was pinned.
//  This is drawn over whatever the island is showing and does not touch the
//  island's own state.
//

import SwiftUI
import UniformTypeIdentifiers

/// What the drop target shows.
enum IslandPinDropPhase: Equatable {
    case targeted
    case pinning
    case pinned(String)
    case failed(String)

    /// The message after a drop. `names` are the dropped items that are pinned
    /// now, `newCount` is how many of them were not pinned before.
    static func result(names: [String], newCount: Int, linkCount: Int, error: String?) -> IslandPinDropPhase {
        guard linkCount > 0 else {
            return .failed("Only Spotify playlists and albums can be pinned")
        }
        guard !names.isEmpty else {
            return .failed(error ?? "Could not pin this")
        }
        if names.count < linkCount {
            return .pinned("Pinned \(names.count) of \(linkCount)")
        }
        guard newCount > 0 else { return .pinned("Already pinned") }
        return .pinned(names.count == 1 ? "Pinned \(names[0])" : "Pinned \(names.count) items")
    }
}

struct IslandPinDropModifier: ViewModifier {
    let spotifyManager: SpotifyWebAPIManager
    /// The island's current size; the drop target always covers it.
    let islandSize: CGSize
    let closedHeight: CGFloat
    let width: CGFloat

    @State private var isTargeted = false
    @State private var phase: IslandPinDropPhase?
    @State private var dismissTask: Task<Void, Never>?

    private let animation = Animation.smooth(duration: 0.3, extraBounce: 0)

    func body(content: Content) -> some View {
        ZStack(alignment: .top) {
            content

            if let phase {
                IslandPinDropView(
                    phase: phase,
                    size: CGSize(
                        width: max(width, islandSize.width),
                        height: max(closedHeight + 62, islandSize.height)
                    ),
                    topInset: closedHeight
                )
                .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .top)))
            }
        }
        .contentShape(Rectangle())
        .onDrop(of: [.url, .plainText], isTargeted: $isTargeted) { providers in
            guard phase != .pinning else { return false }
            dismissTask?.cancel()
            withAnimation(animation) { phase = .pinning }
            Task { await pin(providers) }
            return true
        }
        .onChange(of: isTargeted) { _, isTargeted in
            guard phase != .pinning else { return }
            if isTargeted {
                dismissTask?.cancel()
                withAnimation(animation) { phase = .targeted }
            } else if phase == .targeted {
                withAnimation(animation) { phase = nil }
            }
        }
    }

    private func pin(_ providers: [NSItemProvider]) async {
        let links = await providers.spotifyLinks()
        let before = Set(spotifyManager.pinnedItems.map(\.id))

        if !links.isEmpty {
            await spotifyManager.pinLinks(links)
        }

        let ids = Set(links.map { SpotifyQuickItem.identifier(kind: $0.kind, spotifyID: $0.spotifyID) })
        let pinned = spotifyManager.pinnedItems.filter { ids.contains($0.id) }
        let result = IslandPinDropPhase.result(
            names: pinned.map(\.name),
            newCount: pinned.filter { !before.contains($0.id) }.count,
            linkCount: links.count,
            error: spotifyManager.pinLinkError
        )
        // The island shows the problem itself; Settings need not repeat it.
        spotifyManager.clearPinLinkError()

        withAnimation(animation) { phase = result }
        dismissTask?.cancel()
        dismissTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(animation) { phase = nil }
        }
    }
}

struct IslandPinDropView: View {
    let phase: IslandPinDropPhase
    let size: CGSize
    /// Height of the physical notch, which hides anything drawn behind it.
    let topInset: CGFloat

    var body: some View {
        HStack(spacing: 8) {
            icon
                .font(.system(size: 15, weight: .semibold))

            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    .white.opacity(phase == .targeted ? 0.45 : 0),
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                )
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .padding(.top, topInset + 4)
        .frame(width: size.width, height: size.height)
        .background(.black)
        .clipShape(UnevenRoundedRectangle(
            bottomLeadingRadius: 26,
            bottomTrailingRadius: 26,
            style: .continuous
        ))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var icon: some View {
        switch phase {
        case .targeted:
            Image(systemName: "pin.fill").foregroundStyle(.white)
        case .pinning:
            ProgressView().controlSize(.small)
        case .pinned:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed:
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
        }
    }

    private var text: String {
        switch phase {
        case .targeted: "Drop a playlist or album to pin it"
        case .pinning: "Pinning…"
        case .pinned(let message), .failed(let message): message
        }
    }
}

//
//  IslandPinDrop.swift
//  Notchly
//
//  Fork feature: drag a playlist or album from Spotify onto the notch to pin
//  it. The island grows into a drop target and then confirms what was pinned.
//  This is drawn over whatever the island is showing and does not touch the
//  island's own state.
//

import Combine
import SwiftUI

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

/// What is being dropped on the notch. `IslandDropCatcher` reports the drag,
/// because the island's own window cannot receive one.
@MainActor
final class IslandPinDropModel: ObservableObject {
    static let shared = IslandPinDropModel(spotifyManager: .shared)

    @Published private(set) var phase: IslandPinDropPhase?
    /// Size of the drop target, kept up to date by the island.
    var targetSize = CGSize(width: 280, height: 98)

    private let spotifyManager: SpotifyWebAPIManager
    private var dismissTask: Task<Void, Never>?

    init(spotifyManager: SpotifyWebAPIManager) {
        self.spotifyManager = spotifyManager
    }

    func setTargeted(_ isTargeted: Bool) {
        guard phase != .pinning else { return }
        if isTargeted {
            dismissTask?.cancel()
            phase = .targeted
        } else if phase == .targeted {
            phase = nil
        }
    }

    func drop(_ links: [SpotifyLink]) -> Bool {
        guard phase != .pinning else { return false }
        dismissTask?.cancel()
        phase = .pinning
        Task { await pin(links) }
        return true
    }

    private func pin(_ links: [SpotifyLink]) async {
        let before = Set(spotifyManager.pinnedItems.map(\.id))

        if !links.isEmpty {
            await spotifyManager.pinLinks(links)
        }

        let ids = Set(links.map { SpotifyQuickItem.identifier(kind: $0.kind, spotifyID: $0.spotifyID) })
        let pinned = spotifyManager.pinnedItems.filter { ids.contains($0.id) }
        phase = .result(
            names: pinned.map(\.name),
            newCount: pinned.filter { !before.contains($0.id) }.count,
            linkCount: links.count,
            error: spotifyManager.pinLinkError
        )
        // The island shows the problem itself; Settings need not repeat it.
        spotifyManager.clearPinLinkError()

        dismissTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            phase = nil
        }
    }
}

struct IslandPinDropModifier: ViewModifier {
    @ObservedObject var model: IslandPinDropModel
    /// The island's current size; the drop target always covers it.
    let islandSize: CGSize
    let closedHeight: CGFloat
    let width: CGFloat

    private var size: CGSize {
        CGSize(width: max(width, islandSize.width), height: max(closedHeight + 62, islandSize.height))
    }

    func body(content: Content) -> some View {
        ZStack(alignment: .top) {
            content

            if let phase = model.phase {
                IslandPinDropView(phase: phase, size: size, topInset: closedHeight)
                    .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .top)))
            }
        }
        .animation(.smooth(duration: 0.3, extraBounce: 0), value: model.phase)
        .onChange(of: size, initial: true) { _, size in
            model.targetSize = size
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

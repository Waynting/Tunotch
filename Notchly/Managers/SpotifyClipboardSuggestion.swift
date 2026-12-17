//
//  SpotifyClipboardSuggestion.swift
//  Notchly
//
//  Fork feature: offers the Spotify playlist or album whose link is on the
//  clipboard. Checked only while the Spotify settings are visible, never in
//  the background.
//

import AppKit
import Combine

final class SpotifyClipboardSuggestion: ObservableObject {
    /// The playlist or album behind the copied link.
    @Published private(set) var item: SpotifyQuickItem?
    /// A link was copied, but macOS would ask before letting the app read it.
    /// The settings page then offers the system paste button instead.
    @Published private(set) var needsPasteButton = false

    private let pasteboard = NSPasteboard.general
    private var checkedChangeCount: Int?
    private var refreshTask: Task<Void, Never>?

    /// Looks at the clipboard again if it changed since the last check.
    func refresh() {
        let changeCount = pasteboard.changeCount
        guard changeCount != checkedChangeCount else { return }
        checkedChangeCount = changeCount

        refreshTask?.cancel()
        item = nil
        needsPasteButton = false
        refreshTask = Task { [weak self] in
            await self?.check()
        }
    }

    /// Hides the suggestion until something else is copied.
    func dismiss() {
        refreshTask?.cancel()
        item = nil
        needsPasteButton = false
    }

    private func check() async {
        if #available(macOS 15.4, *), pasteboard.accessBehavior != .alwaysAllow {
            // Detecting a pattern does not read the contents, so it never alerts.
            let webURL: PartialKeyPath<NSPasteboard.DetectedValues> = \.probableWebURL
            let patterns = try? await pasteboard.detectedPatterns(for: [webURL])
            guard !Task.isCancelled, patterns?.contains(webURL) == true else { return }

            // `.default` means macOS has not asked yet. Once it has, the app
            // must not cause another alert every time a link is copied.
            guard pasteboard.accessBehavior == .default else {
                needsPasteButton = true
                return
            }
        }

        guard let text = pasteboard.string(forType: .string) ?? pasteboard.string(forType: .URL),
              let link = SpotifyLink(text) else { return }

        let found = try? await SpotifyLinkLookup.item(for: link)
        guard !Task.isCancelled else { return }
        if found == nil {
            // Let the next visit retry, for example after being offline.
            checkedChangeCount = nil
        }
        item = found
    }
}

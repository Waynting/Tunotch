//
//  SpotifySettingsView.swift
//  Tunotch
//
//  Fork feature: connect a Spotify Web API app and choose the playlists and
//  albums that appear in the island.
//
//  Pinning by link needs no account, so until one is connected the pinned card
//  comes first and the account is presented as optional. Once connected, the
//  order is the account, what is pinned, and the library to pin from. Nothing here scrolls on its
//  own; the surrounding settings page does the scrolling.
//

import SwiftUI
import AppKit

struct SpotifySettingsView: View {
    @ObservedObject var spotifyManager: SpotifyWebAPIManager

    private enum LibraryTab: Hashable {
        case playlists
        case albums
    }

    @State private var libraryTab: LibraryTab = .playlists
    @State private var searchText = ""
    @State private var showsEntireLibrary = false
    @State private var showsConnectionDetails = false
    @State private var didCopyRedirectURI = false
    @State private var linkText = ""
    @StateObject private var clipboard = SpotifyClipboardSuggestion()

    /// How many library rows are shown before "Show all".
    private let collapsedLibraryCount = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if spotifyManager.isConnected {
                accountSection
                pinnedSection
                librarySection
            } else {
                pinnedSection
                accountSection
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onAppear(perform: clipboard.refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            clipboard.refresh()
        }
    }

    // MARK: - Account

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(spotifyManager.isConnected ? "Spotify" : "Connect Spotify (Optional)")

            SettingsCard {
                VStack(spacing: 0) {
                    if spotifyManager.isConnected {
                        connectedRows
                    } else {
                        setupRows
                    }
                }
            }

            if let error = spotifyManager.lastError {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(.red.opacity(0.9))
                    .padding(.horizontal, 4)
            }

            if !spotifyManager.isConnected {
                caption(
                    "Connecting lets the island add the playing track to a playlist, show whether it is already " +
                    "there, list your whole library and show Smart Shuffle. Spotify Premium is required."
                )
            }
        }
    }

    @ViewBuilder
    private var connectedRows: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 15))
                .foregroundStyle(.green)

            rowLabel(title: connectedTitle, subtitle: "The island shows playlist controls while Spotify is playing.")

            Spacer(minLength: 16)

            Button("Disconnect") {
                spotifyManager.disconnect()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)

        if !spotifyManager.canLikeTracks {
            SettingsDivider()

            HStack(spacing: 12) {
                rowLabel(
                    title: "Allow access to your Liked Songs",
                    subtitle: "This connection was made before the like button was added. Sign in once more to show it."
                )
                Spacer(minLength: 16)
                Button("Allow Access") {
                    spotifyManager.connect()
                }
                .disabled(spotifyManager.isConnecting)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }

        SettingsDivider()

        Button {
            showsConnectionDetails.toggle()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: showsConnectionDetails ? "chevron.down" : "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 12)

                Text("Connection details")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)

        if showsConnectionDetails {
            SettingsDivider()
            detailRow(title: "Client ID", value: spotifyManager.trimmedClientID)
            SettingsDivider()
            redirectURIContent(title: "Redirect URI")
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private var setupRows: some View {
        HStack(spacing: 12) {
            stepBadge(1)
            rowLabel(
                title: "Create a Spotify app",
                subtitle: "In the Spotify Developer Dashboard, signed in with your Premium account."
            )
            Spacer(minLength: 16)
            Button("Open Dashboard") {
                if let url = URL(string: SpotifyWebAPIManager.dashboardURL) {
                    NSWorkspace.shared.open(url)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)

        SettingsDivider()

        HStack(spacing: 12) {
            stepBadge(2)
            redirectURIContent(title: "Add this Redirect URI to the app")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)

        SettingsDivider()

        HStack(spacing: 12) {
            stepBadge(3)
            rowLabel(title: "Paste the app's Client ID", subtitle: "Found under Settings in your Spotify app.")
            Spacer(minLength: 16)
            TextField("Client ID", text: $spotifyManager.clientID)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12, design: .monospaced))
                .frame(width: 250)
                .disabled(spotifyManager.isConnecting)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)

        SettingsDivider()

        HStack(spacing: 12) {
            if spotifyManager.isConnecting {
                ProgressView()
                    .controlSize(.small)

                Text("Finish signing in from your browser.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)

                Spacer()

                Button("Cancel") {
                    spotifyManager.cancelConnect()
                }
            } else {
                Spacer()

                Button("Connect Spotify") {
                    spotifyManager.connect()
                }
                .buttonStyle(.borderedProminent)
                .disabled(spotifyManager.trimmedClientID.isEmpty)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var connectedTitle: String {
        if let accountName = spotifyManager.accountName, !accountName.isEmpty {
            return "Connected as \(accountName)"
        }
        return "Connected"
    }

    // MARK: - Pinned

    private var pinnedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(spotifyManager.isConnected ? "In the Island" : "Spotify in the Island")

            SettingsCard {
                VStack(spacing: 0) {
                    islandContentRow
                    SettingsDivider()

                    if let copied = clipboardSuggestion {
                        suggestionRow(copied, title: "Copied link", buttonTitle: "Pin") {
                            spotifyManager.togglePinned(copied)
                            clipboard.dismiss()
                        }
                        SettingsDivider()
                    } else if clipboard.needsPasteButton {
                        clipboardPasteRow
                        SettingsDivider()
                    }

                    if let suggestion = pinSuggestion, suggestion.id != clipboardSuggestion?.id {
                        suggestionRow(suggestion, title: "Now playing", buttonTitle: "Pin Album") {
                            spotifyManager.togglePinned(suggestion)
                        }
                        SettingsDivider()
                    }

                    if spotifyManager.pinnedItems.isEmpty {
                        Text(emptyPinnedText)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                    } else {
                        ForEach(Array(spotifyManager.pinnedItems.enumerated()), id: \.element.id) { index, item in
                            if index > 0 {
                                SettingsDivider()
                            }
                            pinnedRow(item, index: index)
                        }
                    }

                    SettingsDivider()
                    pinLinkRow
                }
            }
            .spotifyLinkDrop(isEnabled: !spotifyManager.isPinningLink) { links in
                Task {
                    await spotifyManager.pinLinks(links)
                }
            }

            if let error = spotifyManager.pinLinkError {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(.red.opacity(0.9))
                    .padding(.horizontal, 4)
            }

            caption(pinnedCaption)
        }
    }

    private var islandContentRow: some View {
        HStack(spacing: 12) {
            rowLabel(title: "Show", subtitle: islandContentDetail)

            Spacer(minLength: 16)

            Picker("Show", selection: $spotifyManager.islandContent) {
                ForEach(SpotifyIslandContent.allCases) { content in
                    Text(content.title).tag(content)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 220)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var islandContentDetail: String {
        guard spotifyManager.isConnected else { return "Which of your pins the island shows." }
        if spotifyManager.islandContent != .playlists, !spotifyManager.canReadLibrary {
            return "To include saved albums, allow access under Your Library > Albums."
        }
        return "Albums are the ones saved in your Spotify library."
    }

    private var emptyPinnedText: String {
        if spotifyManager.isConnected {
            return "Nothing pinned yet. Until you pin something, the island shows " +
                "the first few items from your library."
        }
        return "Nothing pinned yet. Drag a playlist or album from Spotify onto the notch, or copy its link with Share and come back."
    }

    private var pinnedCaption: String {
        let order = "These appear under the playback controls, left to right in this order."
        guard !spotifyManager.isConnected else { return order }
        return order + " macOS asks for Automation permission the first time you start one."
    }

    private var pinLinkRow: some View {
        HStack(spacing: 10) {
            TextField("Paste a Spotify playlist or album link", text: $linkText)
                .textFieldStyle(.roundedBorder)
                .onSubmit(pinLink)
                .onChange(of: linkText) { _, _ in
                    spotifyManager.clearPinLinkError()
                }

            if spotifyManager.isPinningLink {
                ProgressView()
                    .controlSize(.small)
            }

            Button("Pin Link", action: pinLink)
                .disabled(
                    spotifyManager.isPinningLink ||
                        linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func pinLink() {
        Task {
            if await spotifyManager.pinLink(linkText) {
                linkText = ""
            }
        }
    }

    /// The album of the playing track, offered when it is not pinned yet.
    private var pinSuggestion: SpotifyQuickItem? {
        guard let album = spotifyManager.nowPlayingAlbum, !spotifyManager.isPinned(album) else {
            return nil
        }
        return album
    }

    /// The copied playlist or album, offered when it is not pinned yet.
    private var clipboardSuggestion: SpotifyQuickItem? {
        clipboard.item.flatMap { spotifyManager.isPinned($0) ? nil : $0 }
    }

    /// Shown when macOS restricts clipboard access: the system paste button is
    /// always allowed to read it.
    private var clipboardPasteRow: some View {
        HStack(spacing: 10) {
            Text("If you copied a Spotify link, paste it to pin it.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            Spacer(minLength: 12)

            PasteButton(payloadType: String.self) { texts in
                let links = SpotifyLink.links(in: texts.joined(separator: "\n"))
                Task {
                    if await spotifyManager.pinLinks(links) {
                        clipboard.dismiss()
                    }
                }
            }
            .disabled(spotifyManager.isPinningLink)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func suggestionRow(
        _ item: SpotifyQuickItem,
        title: String,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            SpotifyCoverView(item: item, size: 30, cornerRadius: 6)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)

                Text(item.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            Button(buttonTitle, action: action)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func pinnedRow(_ item: SpotifyQuickItem, index: Int) -> some View {
        let isFirst = index == 0
        let isLast = index == spotifyManager.pinnedItems.count - 1

        return HStack(spacing: 10) {
            // Dimmed while the island is set to hide this type.
            HStack(spacing: 10) {
                SpotifyCoverView(item: item, size: 30, cornerRadius: 6)
                itemLabel(item)
            }
            .opacity(spotifyManager.islandContent.includes(item.kind) ? 1 : 0.45)

            Spacer(minLength: 12)

            iconButton("chevron.up", help: "Move earlier", isDisabled: isFirst) {
                spotifyManager.movePinned(item, by: -1)
            }
            iconButton("chevron.down", help: "Move later", isDisabled: isLast) {
                spotifyManager.movePinned(item, by: 1)
            }
            iconButton("xmark", help: "Unpin", isDisabled: false) {
                spotifyManager.togglePinned(item)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    // MARK: - Library

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                sectionTitle("Your Library")

                Spacer()

                if spotifyManager.isLoadingPlaylists {
                    ProgressView()
                        .controlSize(.small)
                }

                Button("Refresh") {
                    Task {
                        await spotifyManager.reloadLibrary()
                    }
                }
                .disabled(spotifyManager.isLoadingPlaylists)
            }

            HStack(spacing: 10) {
                Picker("", selection: $libraryTab) {
                    Text("Playlists").tag(LibraryTab.playlists)
                    Text("Albums").tag(LibraryTab.albums)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 190)

                TextField("Search", text: $searchText)
                    .textFieldStyle(.roundedBorder)
            }

            SettingsCard {
                VStack(spacing: 0) {
                    libraryRows
                }
            }
        }
        .onChange(of: libraryTab) { _, _ in
            showsEntireLibrary = false
        }
    }

    @ViewBuilder
    private var libraryRows: some View {
        if libraryTab == .albums && !spotifyManager.canReadLibrary {
            HStack(spacing: 12) {
                rowLabel(
                    title: "Allow access to your saved albums",
                    subtitle: "This connection was made before albums were supported. Sign in once more to list them."
                )
                Spacer(minLength: 16)
                Button("Allow Access") {
                    spotifyManager.connect()
                }
                .disabled(spotifyManager.isConnecting)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        } else if filteredLibrary.isEmpty {
            Text(emptyLibraryText)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
        } else {
            ForEach(Array(visibleLibrary.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    SettingsDivider()
                }
                libraryRow(item)
            }

            if hiddenLibraryCount > 0 {
                SettingsDivider()

                Button {
                    showsEntireLibrary = true
                } label: {
                    Text("Show all \(filteredLibrary.count)")
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
        }
    }

    private var library: [SpotifyQuickItem] {
        libraryTab == .playlists ? spotifyManager.playlistItems : spotifyManager.savedAlbums
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredLibrary: [SpotifyQuickItem] {
        let query = trimmedSearchText
        guard !query.isEmpty else { return library }

        return library.filter { item in
            item.name.localizedCaseInsensitiveContains(query) ||
                (item.subtitle ?? "").localizedCaseInsensitiveContains(query)
        }
    }

    /// Searching already narrows the list, so only the unfiltered library is collapsed.
    private var visibleLibrary: [SpotifyQuickItem] {
        if showsEntireLibrary || !trimmedSearchText.isEmpty {
            return filteredLibrary
        }
        return Array(filteredLibrary.prefix(collapsedLibraryCount))
    }

    private var hiddenLibraryCount: Int {
        filteredLibrary.count - visibleLibrary.count
    }

    private var emptyLibraryText: String {
        if spotifyManager.isLoadingPlaylists {
            return "Loading…"
        }
        if !trimmedSearchText.isEmpty {
            return "No matches."
        }
        return libraryTab == .playlists ? "No playlists found." : "No saved albums found."
    }

    private func libraryRow(_ item: SpotifyQuickItem) -> some View {
        let isPinned = spotifyManager.isPinned(item)

        return HStack(spacing: 10) {
            SpotifyCoverView(item: item, size: 30, cornerRadius: 6)

            itemLabel(item)

            Spacer(minLength: 12)

            Button(isPinned ? "Pinned" : "Pin") {
                spotifyManager.togglePinned(item)
            }
            .foregroundStyle(isPinned ? Color.secondary : Color.primary)
            .help(isPinned ? "Remove from the island" : "Show in the island")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    // MARK: - Shared pieces

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 4)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }

    private func stepBadge(_ number: Int) -> some View {
        Text("\(number)")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .frame(width: 20, height: 20)
            .background(Circle().fill(.white.opacity(0.1)))
    }

    private func rowLabel(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }

    private func itemLabel(_ item: SpotifyQuickItem) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(item.name)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text(itemDetail(item))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func itemDetail(_ item: SpotifyQuickItem) -> String {
        guard item.kind == .album else { return "Playlist" }
        guard let artist = item.subtitle, !artist.isEmpty else { return "Album" }
        return "Album · " + artist
    }

    private func detailRow(title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            Spacer(minLength: 16)

            Text(value)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .textSelection(.enabled)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private func redirectURIContent(title: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(SpotifyWebAPIManager.redirectURI)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .textSelection(.enabled)
            }

            Spacer(minLength: 16)

            Button(didCopyRedirectURI ? "Copied" : "Copy") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(SpotifyWebAPIManager.redirectURI, forType: .string)
                didCopyRedirectURI = true
            }
        }
    }

    private func iconButton(
        _ systemName: String,
        help: String,
        isDisabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(isDisabled)
        .help(help)
    }
}

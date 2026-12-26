//
//  SpotifyWebAPIManager.swift
//  Tunotch
//
//  Fork feature: Spotify playlist actions in the expanded island.
//  - Add the playing track to the playlist it is playing from (the tracks
//    Smart Shuffle mixes in are not in the playlist yet).
//  - Start one of the pinned playlists or albums.
//
//  Pinning by link and starting pinned items also work without an account; see
//  SpotifyLink and SpotifyLocalPlayback.
//
//  Playback transport (play/pause/skip) still goes through MusicManager; the
//  Web API is only called when the track changes or the user taps a control.
//

import AppKit
import Combine
import CryptoKit
import Foundation

@MainActor
final class SpotifyWebAPIManager: ObservableObject {
    static let shared = SpotifyWebAPIManager()

    static let callbackPort: UInt16 = 43879
    static let callbackPath = "/callback"
    /// Must be registered verbatim as a Redirect URI in the Spotify Developer Dashboard.
    static let redirectURI = "http://127.0.0.1:43879/callback"
    static let dashboardURL = "https://developer.spotify.com/dashboard"

    private static let scopes = [
        "user-read-playback-state",
        "user-modify-playback-state",
        "playlist-read-private",
        "playlist-read-collaborative",
        "playlist-modify-private",
        "playlist-modify-public",
        "user-library-read",
        "user-library-modify"
    ]
    private static let libraryScope = "user-library-read"
    private static let libraryModifyScope = "user-library-modify"

    private enum DefaultsKey {
        static let clientID = "spotifyClientID"
        static let pinnedItems = "spotifyPinnedItems"
        static let islandContent = "spotifyIslandContent"
        static let grantedScopes = "spotifyGrantedScopes"
        /// Written by earlier builds of this fork; migrated to `pinnedItems`.
        static let legacyPinnedPlaylistIDs = "spotifyPinnedPlaylistIDs"
    }

    private struct PendingAuthorization {
        let state: String
        let verifier: String
        let clientID: String
    }

    private struct AddTarget: Equatable {
        let playlistID: String
        let playlistName: String
        let trackURI: String
    }

    private struct PlaylistDetailsCache {
        let playlist: SpotifyPlaylist
        let loadedAt: Date
    }

    private struct PlaylistTrackCache {
        var snapshotID: String?
        var uris: Set<String>
    }

    // MARK: - Published state

    @Published var clientID: String {
        didSet {
            UserDefaults.standard.set(clientID, forKey: DefaultsKey.clientID)
            client.clientID = trimmedClientID
        }
    }

    /// Playlists and albums shown in the island's quick strip, in order.
    @Published private(set) var pinnedItems: [SpotifyQuickItem] {
        didSet {
            let data = try? JSONEncoder().encode(pinnedItems)
            UserDefaults.standard.set(data, forKey: DefaultsKey.pinnedItems)
        }
    }

    /// Whether the island offers playlists, albums or both.
    @Published var islandContent: SpotifyIslandContent {
        didSet {
            UserDefaults.standard.set(islandContent.rawValue, forKey: DefaultsKey.islandContent)
        }
    }

    /// Scopes granted at the last sign-in. Connections made before saved
    /// albums were supported lack the library scope until the user reconnects.
    @Published private(set) var grantedScopes: Set<String> {
        didSet {
            UserDefaults.standard.set(grantedScopes.sorted(), forKey: DefaultsKey.grantedScopes)
        }
    }

    @Published private(set) var isConnected = false
    @Published private(set) var isConnecting = false
    @Published private(set) var accountName: String?
    @Published private(set) var lastError: String?
    @Published private(set) var playlists: [SpotifyPlaylist] = []
    @Published private(set) var savedAlbums: [SpotifyQuickItem] = []
    @Published private(set) var isLoadingPlaylists = false
    /// The `SpotifyQuickItem.id` of the playlist or album being played.
    @Published private(set) var activeItemID: String?
    /// The album of the playing track, so it can be pinned from Settings.
    @Published private(set) var nowPlayingAlbum: SpotifyQuickItem?
    @Published private(set) var trackAddState: SpotifyTrackAddState = .hidden
    @Published private(set) var trackLikeState: SpotifyTrackLikeState = .hidden
    /// Whether Spotify reports Smart Shuffle as on. Read-only: the Web API can
    /// report this mode but has no way to switch it on.
    @Published private(set) var isSmartShuffleOn = false
    @Published private(set) var isPinningLink = false
    @Published private(set) var pinLinkError: String?
    /// Short confirmation or failure text shown in place of the artist name.
    @Published private(set) var feedback: String?

    // MARK: - Private state

    private let client = SpotifyAPIClient()
    private let callbackServer = SpotifyAuthCallbackServer()
    private weak var musicManager: MusicManager?
    private var cancellables = Set<AnyCancellable>()
    private var isStarted = false

    private var userID: String?
    private var pendingAuthorization: PendingAuthorization?
    private var authorizationTimeoutTask: Task<Void, Never>?
    private var contextTask: Task<Void, Never>?
    private var playTask: Task<Void, Never>?
    private var shuffleModeTask: Task<Void, Never>?
    private var feedbackTask: Task<Void, Never>?
    private var likeCheckTask: Task<Void, Never>?
    private var likeUpdateTask: Task<Void, Never>?
    /// The playing track's URIs in the user's library; see `libraryTrackURIs`.
    private var likeURIs: [String] = []
    /// Spotify refused the saved-tracks check, so stop asking until the next sign-in.
    private var isLikeCheckForbidden = false
    private var addTarget: AddTarget?
    private var currentTrackURI: String?
    private var activePlaylistID: String?
    private var playlistTrackCache: [String: PlaylistTrackCache] = [:]
    private var playlistDetailsCache: [String: PlaylistDetailsCache] = [:]
    /// When `/me/player` was last read, by a track change or for the shuffle mode.
    private var playbackStateReadAt = Date.distantPast
    private var rateLimitNoticeTask: Task<Void, Never>?
    private var isShowingRateLimitNotice = false
    private var trackFetchTasks: [String: Task<Set<String>, Error>] = [:]
    private var playlistsLoadedAt = Date.distantPast
    private var pinsRefreshedAt = Date.distantPast

    private let playlistsRefreshInterval: TimeInterval = 6 * 60 * 60
    private let maximumCachedPlaylists = 6
    /// Skipping through a playlist asks for its details once in this long, not per track.
    private let playlistDetailsLifetime: TimeInterval = 120
    /// Opening the island re-reads the shuffle mode only if nothing read it this recently.
    static let shuffleModeLifetimeOnOpen: TimeInterval = 120

    private init() {
        let defaults = UserDefaults.standard
        clientID = defaults.string(forKey: DefaultsKey.clientID) ?? ""
        let storedPinnedItems = defaults.data(forKey: DefaultsKey.pinnedItems)
            .flatMap { try? JSONDecoder().decode([SpotifyQuickItem].self, from: $0) }
        pinnedItems = storedPinnedItems ?? []
        islandContent = defaults.string(forKey: DefaultsKey.islandContent)
            .flatMap(SpotifyIslandContent.init(rawValue:)) ?? .both
        grantedScopes = Set(defaults.stringArray(forKey: DefaultsKey.grantedScopes) ?? [])
        client.clientID = trimmedClientID
        client.onAuthorizationLost = { [weak self] in
            self?.handleAuthorizationLost()
        }
    }

    // MARK: - Derived state

    var trimmedClientID: String {
        clientID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether the connection may read the user's saved albums.
    var canReadLibrary: Bool {
        grantedScopes.contains(Self.libraryScope)
    }

    /// Whether the connection may read and change the user's Liked Songs.
    /// Connections made before the like button lack the scope until the user reconnects.
    var canLikeTracks: Bool {
        grantedScopes.contains(Self.libraryScope) && grantedScopes.contains(Self.libraryModifyScope)
    }

    var playlistItems: [SpotifyQuickItem] {
        playlists.map { SpotifyQuickItem(playlist: $0) }
    }

    /// Whether there is anything to offer in the island: something to start, or
    /// a playlist to add the playing track to.
    var hasQuickItems: Bool {
        !browseItems.isEmpty || !editablePlaylistItems.isEmpty
    }

    /// The island's quick strip.
    var quickItems: [SpotifyQuickItem] {
        islandContent.quickItems(pinned: pinnedItems, playlists: playlistItems, savedAlbums: savedAlbums)
    }

    /// Everything that can be started from the island's full list.
    var browseItems: [SpotifyQuickItem] {
        islandContent.browseItems(pinned: pinnedItems, playlists: playlistItems, savedAlbums: savedAlbums)
    }

    /// The playlists the user can add tracks to, pinned ones first.
    var editablePlaylistItems: [SpotifyQuickItem] {
        let editable = playlists.filter { canEdit($0) }.map { SpotifyQuickItem(playlist: $0) }
        let editableIDs = Set(editable.map(\.id))
        let pinnedFirst = pinnedItems.filter { editableIDs.contains($0.id) }
        let pinnedIDs = Set(pinnedFirst.map(\.id))
        return pinnedFirst + editable.filter { !pinnedIDs.contains($0.id) }
    }

    // MARK: - Pinning

    func isPinned(_ item: SpotifyQuickItem) -> Bool {
        pinnedItems.contains { $0.id == item.id }
    }

    func togglePinned(_ item: SpotifyQuickItem) {
        if let index = pinnedItems.firstIndex(where: { $0.id == item.id }) {
            pinnedItems.remove(at: index)
        } else {
            pin(item)
        }
    }

    /// Pinning something the island is set to hide shows that type again, so
    /// the new pin never seems to go missing.
    private func pin(_ item: SpotifyQuickItem) {
        pinnedItems.append(item)
        if !islandContent.includes(item.kind) {
            islandContent = .both
        }
    }

    /// Pins the playlist or album behind a share link. Works without an account.
    /// Returns whether the item is now pinned.
    func pinLink(_ text: String) async -> Bool {
        await pinLinks(SpotifyLink(text).map { [$0] } ?? [])
    }

    /// Pins everything in `links` that can be looked up. Returns whether all of
    /// them are now pinned; an empty list is reported as an unsupported link.
    @discardableResult
    func pinLinks(_ links: [SpotifyLink]) async -> Bool {
        guard !isPinningLink else { return false }
        guard !links.isEmpty else {
            pinLinkError = SpotifyLinkError.unsupportedLink.userMessage
            return false
        }

        isPinningLink = true
        pinLinkError = nil
        defer { isPinningLink = false }

        for link in links {
            do {
                let item = try await SpotifyLinkLookup.item(for: link)
                if !isPinned(item) {
                    pin(item)
                } else if !islandContent.includes(item.kind) {
                    islandContent = .both
                }
            } catch {
                pinLinkError = (error as? SpotifyLinkError ?? .unavailable).userMessage
            }
        }
        return pinLinkError == nil
    }

    func clearPinLinkError() {
        pinLinkError = nil
    }

    /// Without an account there is no library to refresh pinned items from, so
    /// names and covers are looked up from their public links instead.
    private func refreshPinnedItemsFromLinks() {
        guard !isConnected, !pinnedItems.isEmpty,
              Date().timeIntervalSince(pinsRefreshedAt) > playlistsRefreshInterval else { return }
        pinsRefreshedAt = Date()

        let items = pinnedItems
        Task { [weak self] in
            for item in items {
                guard let fresh = try? await SpotifyLinkLookup.item(for: SpotifyLink(item: item)) else { continue }
                guard let self, let index = self.pinnedItems.firstIndex(where: { $0.id == item.id }) else { continue }

                var updated = self.pinnedItems[index]
                updated.name = fresh.name
                updated.imageURL = fresh.imageURL ?? updated.imageURL
                if updated != self.pinnedItems[index] {
                    self.pinnedItems[index] = updated
                }
            }
        }
    }

    /// Moves a pinned item one place earlier (`offset` -1) or later (+1).
    func movePinned(_ item: SpotifyQuickItem, by offset: Int) {
        guard let index = pinnedItems.firstIndex(where: { $0.id == item.id }) else { return }
        let destination = index + offset
        guard pinnedItems.indices.contains(destination) else { return }
        pinnedItems.swapAt(index, destination)
    }

    /// Moves a pinned item to where `target` is, as when it is dragged there.
    func movePinned(_ item: SpotifyQuickItem, to target: SpotifyQuickItem) {
        let reordered = pinnedItems.moving(item.id, to: target.id)
        if reordered != pinnedItems {
            pinnedItems = reordered
        }
    }

    /// Keeps the stored copies of pinned items in step with the library:
    /// names change, and Spotify's playlist image URLs expire within a day.
    private func refreshPinnedItems() {
        var fresh: [String: SpotifyQuickItem] = [:]
        for item in playlistItems + savedAlbums where fresh[item.id] == nil {
            fresh[item.id] = item
        }

        var updated = pinnedItems.map { fresh[$0.id] ?? $0 }

        // Earlier builds stored pinned playlists as bare IDs.
        let defaults = UserDefaults.standard
        if let legacyIDs = defaults.stringArray(forKey: DefaultsKey.legacyPinnedPlaylistIDs) {
            if !playlists.isEmpty {
                for legacyID in legacyIDs {
                    let itemID = SpotifyQuickItem.identifier(kind: .playlist, spotifyID: legacyID)
                    if let item = fresh[itemID], !updated.contains(where: { $0.id == itemID }) {
                        updated.append(item)
                    }
                }
                defaults.removeObject(forKey: DefaultsKey.legacyPinnedPlaylistIDs)
            }
        }

        if updated != pinnedItems {
            pinnedItems = updated
        }
    }

    // MARK: - Lifecycle

    func start(observing musicManager: MusicManager) {
        guard !isStarted else { return }
        isStarted = true
        self.musicManager = musicManager

        musicManager.$currentTrackIdentity
            .combineLatest(musicManager.$currentSource)
            .map { identity, source in
                source == .spotify ? identity : ""
            }
            .removeDuplicates()
            .debounce(for: .milliseconds(500), scheduler: DispatchQueue.main)
            .sink { [weak self] identity in
                self?.handleTrackChange(identity: identity)
            }
            .store(in: &cancellables)

        guard !trimmedClientID.isEmpty, client.hasRefreshToken else { return }
        isConnected = true

        Task { [weak self] in
            await self?.bootstrap()
        }
    }

    private func bootstrap() async {
        await loadProfile()
        await reloadLibrary()
        refreshPlaybackContext()
    }

    // MARK: - Connecting

    func connect() {
        guard !isConnecting else { return }

        let clientID = trimmedClientID
        guard !clientID.isEmpty else {
            lastError = SpotifyAPIError.missingClientID.userMessage
            return
        }

        let pending = PendingAuthorization(
            state: Self.randomToken(byteCount: 16),
            verifier: Self.randomToken(byteCount: 64),
            clientID: clientID
        )
        guard let url = Self.authorizationURL(for: pending) else {
            lastError = SpotifyAPIError.invalidResponse.userMessage
            return
        }

        do {
            try callbackServer.start(
                port: Self.callbackPort,
                path: Self.callbackPath
            ) { [weak self] parameters in
                Task { @MainActor [weak self] in
                    await self?.handleAuthorizationCallback(parameters)
                }
            }
        } catch {
            lastError = SpotifyAPIError.callbackServerUnavailable.userMessage
            return
        }

        pendingAuthorization = pending
        isConnecting = true
        lastError = nil
        NSWorkspace.shared.open(url)

        authorizationTimeoutTask?.cancel()
        authorizationTimeoutTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(180))
            guard !Task.isCancelled else { return }
            self?.finishAuthorization(error: "Spotify sign-in timed out.")
        }
    }

    func cancelConnect() {
        guard isConnecting else { return }
        finishAuthorization(error: nil)
    }

    func disconnect() {
        finishAuthorization(error: nil)
        client.clearTokens()
        resetSessionState()
    }

    private func handleAuthorizationCallback(_ parameters: [String: String]) async {
        guard let pending = pendingAuthorization else { return }

        if let error = parameters["error"] {
            let message: String
            switch error {
            case "callback_server_failed":
                message = "Port \(Self.callbackPort) is in use. Quit the app using it and try again."
            case "access_denied":
                message = "Spotify sign-in was cancelled."
            default:
                message = "Spotify sign-in failed (\(error))."
            }
            finishAuthorization(error: message)
            return
        }

        guard parameters["state"] == pending.state,
              let code = parameters["code"],
              !code.isEmpty else {
            finishAuthorization(error: "Spotify sign-in returned an unexpected response.")
            return
        }

        // Claim the callback so a repeated request cannot redeem the code twice.
        pendingAuthorization = nil

        do {
            client.clientID = pending.clientID
            grantedScopes = try await client.exchangeAuthorizationCode(
                code,
                verifier: pending.verifier,
                redirectURI: Self.redirectURI
            )
            finishAuthorization(error: nil)
            isLikeCheckForbidden = false
            isConnected = true
            await bootstrap()
        } catch {
            finishAuthorization(error: Self.message(for: error))
        }
    }

    private func finishAuthorization(error: String?) {
        authorizationTimeoutTask?.cancel()
        authorizationTimeoutTask = nil
        pendingAuthorization = nil
        callbackServer.stop()
        isConnecting = false
        lastError = error
    }

    private func handleAuthorizationLost() {
        resetSessionState()
        lastError = "Spotify sign-in expired. Connect again."
    }

    private func resetSessionState() {
        contextTask?.cancel()
        contextTask = nil
        playTask?.cancel()
        playTask = nil
        shuffleModeTask?.cancel()
        shuffleModeTask = nil
        resetLikeState()
        likeUpdateTask?.cancel()
        likeUpdateTask = nil
        isLikeCheckForbidden = false
        isSmartShuffleOn = false
        isConnected = false
        accountName = nil
        userID = nil
        playlists = []
        savedAlbums = []
        playlistsLoadedAt = .distantPast
        activePlaylistID = nil
        activeItemID = nil
        nowPlayingAlbum = nil
        addTarget = nil
        currentTrackURI = nil
        trackAddState = .hidden
        playlistTrackCache = [:]
        playlistDetailsCache = [:]
        playbackStateReadAt = .distantPast
    }

    private func loadProfile() async {
        do {
            let profile = try await client.get(SpotifyProfile.self, "/me")
            userID = profile.id
            accountName = profile.displayName ?? profile.id
        } catch {
            record(error)
        }
    }

    // MARK: - Playlists

    /// Reloads the user's playlists and, when permitted, their saved albums.
    func reloadLibrary() async {
        guard isConnected, !isLoadingPlaylists else { return }
        isLoadingPlaylists = true
        defer { isLoadingPlaylists = false }

        do {
            playlists = try await fetchPlaylists()
            playlistsLoadedAt = Date()
            lastError = nil
        } catch {
            record(error)
        }

        if canReadLibrary {
            do {
                savedAlbums = try await fetchSavedAlbums()
            } catch SpotifyAPIError.http(let status, _) where status == 403 {
                // The token no longer carries the library scope.
                savedAlbums = []
                grantedScopes.remove(Self.libraryScope)
            } catch {
                record(error)
            }
        } else {
            savedAlbums = []
        }

        refreshPinnedItems()
    }

    private func fetchPlaylists() async throws -> [SpotifyPlaylist] {
        var loaded: [SpotifyPlaylist] = []
        var offset = 0
        let pageSize = 50

        while offset < 500 {
            let page = try await client.get(
                SpotifyPlaylistPage.self,
                "/me/playlists",
                query: [
                    URLQueryItem(name: "limit", value: String(pageSize)),
                    URLQueryItem(name: "offset", value: String(offset))
                ]
            )
            let entries = page.items ?? []
            loaded.append(contentsOf: entries.compactMap(\.value))
            offset += pageSize

            if page.next == nil || entries.isEmpty {
                break
            }
        }

        return loaded
    }

    private func fetchSavedAlbums() async throws -> [SpotifyQuickItem] {
        var loaded: [SpotifyQuickItem] = []
        var offset = 0
        let pageSize = 50

        while offset < 500 {
            let page = try await client.get(
                SpotifySavedAlbumsPage.self,
                "/me/albums",
                query: [
                    URLQueryItem(name: "limit", value: String(pageSize)),
                    URLQueryItem(name: "offset", value: String(offset))
                ]
            )
            let entries = page.items ?? []
            for entry in entries {
                if let album = entry.value?.album, let item = SpotifyQuickItem(album: album) {
                    loaded.append(item)
                }
            }
            offset += pageSize

            if page.next == nil || entries.isEmpty {
                break
            }
        }

        return loaded
    }

    /// Starts a playlist or album: on the active Spotify device when an account
    /// is connected, otherwise in the Spotify app on this Mac.
    func play(_ item: SpotifyQuickItem) {
        guard isConnected else {
            playLocally(item)
            return
        }

        let previousActiveItemID = activeItemID
        let previousActivePlaylistID = activePlaylistID
        activeItemID = item.id
        activePlaylistID = item.kind == .playlist ? item.spotifyID : nil

        playTask?.cancel()
        playTask = Task { [weak self] in
            guard let self else { return }

            do {
                try await self.startPlayback(contextURI: item.uri)
                guard !Task.isCancelled else { return }
                self.showFeedback("Playing \(item.name)")
            } catch {
                guard !Task.isCancelled else { return }
                self.activeItemID = previousActiveItemID
                self.activePlaylistID = previousActivePlaylistID
                self.record(error)
                self.showFeedback(Self.message(for: error))
            }
        }
    }

    /// `activeItemID` stays unset here: without the Web API there is no way to
    /// tell when Spotify moves on to another playlist.
    private func playLocally(_ item: SpotifyQuickItem) {
        playTask?.cancel()
        playTask = Task { [weak self] in
            do {
                try await SpotifyLocalPlayback.play(uri: item.uri)
                guard !Task.isCancelled else { return }
                self?.showFeedback("Playing \(item.name)")
            } catch {
                guard !Task.isCancelled else { return }
                self?.showFeedback(SpotifyLocalPlayback.message(for: error))
            }
        }
    }

    private func startPlayback(contextURI: String) async throws {
        let body: [String: Any] = ["context_uri": contextURI]

        do {
            try await client.send("PUT", "/me/player/play", json: body)
        } catch SpotifyAPIError.http(let status, _) where status == 404 {
            // No active device. Spotify keeps a paused desktop app in the device
            // list, so target one explicitly.
            guard let deviceID = try await preferredDeviceID() else {
                throw SpotifyAPIError.http(status: 404, message: "Open Spotify to start playback.")
            }
            try await client.send(
                "PUT",
                "/me/player/play",
                query: [URLQueryItem(name: "device_id", value: deviceID)],
                json: body
            )
        }
    }

    private func preferredDeviceID() async throws -> String? {
        let response = try await client.get(SpotifyDevicesResponse.self, "/me/player/devices")
        let usable = (response.devices ?? []).filter { device in
            device.id != nil && device.isRestricted != true
        }

        if let active = usable.first(where: { $0.isActive == true }) {
            return active.id
        }
        if let computer = usable.first(where: { $0.type == "Computer" }) {
            return computer.id
        }
        return usable.first?.id
    }

    // MARK: - Playing track ↔ playlist

    /// Re-reads what Spotify is playing and whether it belongs to its playlist.
    func refreshPlaybackContext() {
        let identity = musicManager?.currentSource == .spotify
            ? (musicManager?.currentTrackIdentity ?? "")
            : ""
        handleTrackChange(identity: identity)
    }

    private func handleTrackChange(identity: String) {
        contextTask?.cancel()
        contextTask = nil
        addTarget = nil
        currentTrackURI = nil
        trackAddState = .hidden
        resetLikeState()

        guard isConnected, !identity.isEmpty else {
            if identity.isEmpty {
                activePlaylistID = nil
                activeItemID = nil
                nowPlayingAlbum = nil
            } else {
                refreshPinnedItemsFromLinks()
            }
            return
        }

        if Date().timeIntervalSince(playlistsLoadedAt) > playlistsRefreshInterval {
            Task { [weak self] in
                await self?.reloadLibrary()
            }
        }

        let expectedTitle = musicManager?.trackTitle ?? ""
        contextTask = Task { [weak self] in
            await self?.resolvePlaybackContext(expectedTitle: expectedTitle)
        }
    }

    private func resolvePlaybackContext(expectedTitle: String) async {
        // The Web API can lag behind the local player right after a skip, so
        // wait until it reports the track the island is showing.
        var resolved: SpotifyPlaybackState?

        for attempt in 0..<3 {
            if attempt > 0 {
                try? await Task.sleep(for: .milliseconds(900))
            }
            guard !Task.isCancelled else { return }

            do {
                let state = try await client.getIfPresent(SpotifyPlaybackState.self, "/me/player")
                playbackStateReadAt = Date()
                if let state, Self.titlesMatch(state.item?.name, expectedTitle) {
                    resolved = state
                    break
                }
            } catch {
                guard !Task.isCancelled else { return }
                record(error)
                return
            }
        }

        guard !Task.isCancelled else { return }
        guard let state = resolved, let trackURI = state.item?.uri else { return }

        isSmartShuffleOn = state.smartShuffle == true

        let playlistID = state.context?.playlistID
        activePlaylistID = playlistID
        if let playlistID {
            activeItemID = SpotifyQuickItem.identifier(kind: .playlist, spotifyID: playlistID)
        } else if let albumID = state.context?.albumID {
            activeItemID = SpotifyQuickItem.identifier(kind: .album, spotifyID: albumID)
        } else {
            activeItemID = nil
        }
        nowPlayingAlbum = state.item?.album.flatMap { SpotifyQuickItem(album: $0) }
        checkLikeState(for: state.item?.libraryTrackURIs ?? [])

        // Only catalog tracks can be added to a playlist through the Web API.
        guard trackURI.hasPrefix("spotify:track:"), state.item?.isLocal != true else {
            return
        }
        currentTrackURI = trackURI

        // Anywhere other than a playlist the user can edit (an album, a radio,
        // someone else's playlist), the user chooses where the track goes.
        guard let playlistID else {
            trackAddState = .needsPlaylistChoice
            return
        }
        if let known = playlists.first(where: { $0.id == playlistID }), !canEdit(known) {
            trackAddState = .needsPlaylistChoice
            return
        }

        do {
            let playlist = try await playlistDetails(playlistID)
            guard !Task.isCancelled else { return }
            guard canEdit(playlist) else {
                trackAddState = .needsPlaylistChoice
                return
            }

            let uris = try await trackURIs(for: playlist)
            guard !Task.isCancelled else { return }

            var isInPlaylist = uris.contains(trackURI)
            if !isInPlaylist, let originalURI = state.item?.linkedFrom?.uri {
                isInPlaylist = uris.contains(originalURI)
            }

            if isInPlaylist {
                // Already there: the button says so and offers the other playlists.
                trackAddState = .inPlaylist
            } else {
                // Typically a track Smart Shuffle mixed in.
                addTarget = AddTarget(
                    playlistID: playlist.id,
                    playlistName: playlist.displayName,
                    trackURI: trackURI
                )
                trackAddState = .canAddToContext
            }
        } catch SpotifyAPIError.http(let status, _) where status == 403 || status == 404 {
            // Spotify-owned and other unreadable playlists.
            guard !Task.isCancelled else { return }
            trackAddState = .needsPlaylistChoice
        } catch {
            guard !Task.isCancelled else { return }
            record(error)
            trackAddState = .needsPlaylistChoice
        }
    }

    /// Adds the playing track to the playlist it is playing from.
    func addCurrentTrackToPlaylist() {
        guard trackAddState == .canAddToContext, let target = addTarget else { return }
        trackAddState = .adding

        Task { [weak self] in
            await self?.performAdd(target, stateOnFailure: .canAddToContext)
        }
    }

    /// Adds the playing track to a playlist the user picked.
    func addCurrentTrack(to item: SpotifyQuickItem) {
        guard item.kind == .playlist else { return }
        guard isConnected, trackAddState != .adding, let trackURI = currentTrackURI else { return }

        let target = AddTarget(
            playlistID: item.spotifyID,
            playlistName: item.name,
            trackURI: trackURI
        )
        let previousState = trackAddState
        trackAddState = .adding

        Task { [weak self] in
            await self?.performAdd(target, stateOnFailure: previousState)
        }
    }

    private func performAdd(_ target: AddTarget, stateOnFailure: SpotifyTrackAddState) async {
        var message = ""
        var succeeded = false

        do {
            // Re-check against the live playlist first: the track may have been
            // added from the Spotify app since the last look, and the Web API
            // does not reject duplicates.
            let playlist = try await playlistDetails(target.playlistID, fresh: true)
            let uris = try await trackURIs(for: playlist)

            if uris.contains(target.trackURI) {
                message = "Already in \(target.playlistName)"
            } else {
                let data = try await client.send(
                    "POST",
                    "/playlists/\(target.playlistID)/items",
                    json: ["uris": [target.trackURI]]
                )
                let snapshot = try? client.decode(SpotifySnapshotResponse.self, from: data)

                var cache = playlistTrackCache[target.playlistID]
                    ?? PlaylistTrackCache(snapshotID: nil, uris: uris)
                cache.uris.insert(target.trackURI)
                cache.snapshotID = snapshot?.snapshotId
                playlistTrackCache[target.playlistID] = cache
                // The playlist has a new snapshot now.
                playlistDetailsCache[target.playlistID] = nil

                message = "Added to \(target.playlistName)"
            }
            succeeded = true
        } catch {
            record(error)
            message = Self.message(for: error)
        }

        // Only touch the button if the same track is still playing.
        if currentTrackURI == target.trackURI, trackAddState == .adding {
            if succeeded, target.playlistID == addTarget?.playlistID {
                // The track is now in the playlist it is playing from, so the
                // one-click add no longer applies.
                addTarget = nil
                trackAddState = .inPlaylist
            } else {
                trackAddState = stateOnFailure
            }
        }
        showFeedback(message)
    }

    /// A playlist's name, owner and snapshot. Unless `fresh` is asked for, an
    /// answer from the last two minutes is reused, so each track of a playlist
    /// does not cost a request.
    private func playlistDetails(_ playlistID: String, fresh: Bool = false) async throws -> SpotifyPlaylist {
        if !fresh, let cached = playlistDetailsCache[playlistID],
           Date().timeIntervalSince(cached.loadedAt) < playlistDetailsLifetime {
            return cached.playlist
        }

        let playlist = try await fetchPlaylistDetails(playlistID)
        if playlistDetailsCache.count >= maximumCachedPlaylists, playlistDetailsCache[playlistID] == nil {
            playlistDetailsCache.removeAll()
        }
        playlistDetailsCache[playlistID] = PlaylistDetailsCache(playlist: playlist, loadedAt: Date())
        return playlist
    }

    private func fetchPlaylistDetails(_ playlistID: String) async throws -> SpotifyPlaylist {
        try await client.get(
            SpotifyPlaylist.self,
            "/playlists/\(playlistID)",
            query: [
                URLQueryItem(
                    name: "fields",
                    value: "id,name,uri,snapshot_id,collaborative,owner(id)"
                )
            ]
        )
    }

    private func canEdit(_ playlist: SpotifyPlaylist) -> Bool {
        if playlist.collaborative == true {
            return true
        }
        // When ownership cannot be determined, let Spotify decide on add.
        guard let userID, let ownerID = playlist.owner?.id else {
            return true
        }
        return ownerID == userID
    }

    /// The track URIs of a playlist, cached per playlist snapshot.
    private func trackURIs(for playlist: SpotifyPlaylist) async throws -> Set<String> {
        if let cached = playlistTrackCache[playlist.id],
           let cachedSnapshotID = cached.snapshotID,
           cachedSnapshotID == playlist.snapshotId {
            return cached.uris
        }

        let playlistID = playlist.id
        let fetchKey = playlistID + "|" + (playlist.snapshotId ?? "")

        // The download is not tied to the track that asked for it, so skipping
        // through a long playlist does not restart it every time.
        let task: Task<Set<String>, Error>
        if let running = trackFetchTasks[fetchKey] {
            task = running
        } else {
            let client = client
            task = Task<Set<String>, Error> {
                try await SpotifyWebAPIManager.fetchAllTrackURIs(playlistID: playlistID, client: client)
            }
            trackFetchTasks[fetchKey] = task
        }

        let uris: Set<String>
        do {
            uris = try await task.value
        } catch {
            trackFetchTasks[fetchKey] = nil
            throw error
        }
        trackFetchTasks[fetchKey] = nil

        if playlistTrackCache.count >= maximumCachedPlaylists, playlistTrackCache[playlistID] == nil {
            playlistTrackCache.removeAll()
        }
        playlistTrackCache[playlistID] = PlaylistTrackCache(snapshotID: playlist.snapshotId, uris: uris)
        return uris
    }

    private static func fetchAllTrackURIs(
        playlistID: String,
        client: SpotifyAPIClient
    ) async throws -> Set<String> {
        var uris = Set<String>()
        var offset = 0
        let pageSize = 100

        while offset < 10_000 {
            let page = try await client.get(
                SpotifyPlaylistItemsPage.self,
                "/playlists/\(playlistID)/items",
                query: [
                    URLQueryItem(name: "fields", value: "next,items(item(uri),track(uri))"),
                    URLQueryItem(name: "limit", value: String(pageSize)),
                    URLQueryItem(name: "offset", value: String(offset))
                ]
            )

            let entries = page.items ?? []
            for entry in entries {
                if let uri = entry.value?.uri {
                    uris.insert(uri)
                }
            }
            offset += pageSize

            if page.next == nil || entries.isEmpty {
                break
            }
        }

        return uris
    }

    // MARK: - Liked Songs

    private func resetLikeState() {
        likeCheckTask?.cancel()
        likeCheckTask = nil
        // A request to like or unlike is left to finish: the user asked for it,
        // even if the track has changed since.
        likeURIs = []
        trackLikeState = .hidden
    }

    /// Asks once per track whether it is in the user's Liked Songs. Runs beside
    /// the playlist check so neither button waits for the other.
    private func checkLikeState(for uris: [String]) {
        guard canLikeTracks, !isLikeCheckForbidden, !uris.isEmpty else { return }

        likeCheckTask = Task { [weak self] in
            guard let self else { return }
            do {
                let saved = try await self.client.get(
                    [Bool].self,
                    "/me/library/contains",
                    query: [URLQueryItem(name: "uris", value: uris.joined(separator: ","))]
                )
                guard !Task.isCancelled else { return }
                self.likeURIs = uris
                self.trackLikeState = saved.contains(true) ? .liked : .notLiked
            } catch SpotifyAPIError.http(let status, _) where status == 403 {
                guard !Task.isCancelled else { return }
                self.isLikeCheckForbidden = true
                self.lastError = "Spotify did not allow reading your Liked Songs. Disconnect and connect again."
            } catch {
                guard !Task.isCancelled else { return }
                self.record(error)
            }
        }
    }

    /// Adds the playing track to Liked Songs, or removes it. The heart flips at
    /// once and flips back if Spotify refuses.
    func toggleCurrentTrackLike() {
        // One request at a time, so a quick double click cannot leave the
        // heart and the library disagreeing.
        guard isConnected, likeUpdateTask == nil, trackLikeState != .hidden,
              let trackURI = likeURIs.first else { return }

        let uris = likeURIs
        let previous = trackLikeState
        let target = previous.toggled
        trackLikeState = target

        likeUpdateTask = Task { [weak self] in
            guard let self else { return }
            let message: String
            var succeeded = false
            do {
                // Save under the playing URI; remove every URI it may be saved under.
                let changed = target == .liked ? [trackURI] : uris
                try await self.client.send(
                    target == .liked ? "PUT" : "DELETE",
                    "/me/library",
                    query: [URLQueryItem(name: "uris", value: changed.joined(separator: ","))]
                )
                message = target == .liked ? "Added to Liked Songs" : "Removed from Liked Songs"
                succeeded = true
            } catch {
                self.record(error)
                message = Self.message(for: error)
            }

            self.likeUpdateTask = nil
            // Only touch the heart if the same track is still playing.
            guard !Task.isCancelled, self.likeURIs == uris else { return }
            if !succeeded {
                self.trackLikeState = previous
            }
            self.showFeedback(message)
        }
    }

    // MARK: - Shuffle mode

    /// Re-reads whether Smart Shuffle is on, for example after the island was
    /// opened or the shuffle button was pressed.
    ///
    /// Every hover over the notch opens the island, so that caller passes
    /// `unlessReadWithin`: the request is skipped when the playback state was
    /// read that recently, by a track change or by an earlier call.
    func refreshShuffleMode(after delay: Duration = .zero, unlessReadWithin lifetime: TimeInterval = 0) {
        guard isConnected else { return }
        guard Date().timeIntervalSince(playbackStateReadAt) >= lifetime else { return }
        playbackStateReadAt = Date()

        shuffleModeTask?.cancel()
        shuffleModeTask = Task { [weak self] in
            if delay > .zero {
                try? await Task.sleep(for: delay)
            }
            guard !Task.isCancelled, let self else { return }

            let state = try? await self.client.getIfPresent(SpotifyPlaybackState.self, "/me/player")
            guard !Task.isCancelled, let state else { return }
            self.isSmartShuffleOn = state.smartShuffle == true
        }
    }

    /// The island can only switch plain shuffle on and off, and either change
    /// takes Spotify out of Smart Shuffle.
    func shuffleWasToggledFromIsland() {
        isSmartShuffleOn = false
        refreshShuffleMode(after: .milliseconds(1500))
    }

    // MARK: - Feedback and errors

    private func showFeedback(_ message: String) {
        feedbackTask?.cancel()
        feedback = message
        feedbackTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.feedback = nil
        }
    }

    private func record(_ error: Error) {
        if error is CancellationError {
            return
        }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return
        }
        if let apiError = error as? SpotifyAPIError, apiError == .rateLimited {
            showRateLimitNotice()
            return
        }
        isShowingRateLimitNotice = false
        lastError = Self.message(for: error)
    }

    /// Says until when Spotify asked to be left alone, and takes the notice
    /// down at that time even if nothing is playing by then.
    private func showRateLimitNotice() {
        let until = client.rateLimitedUntil
        let time = until.formatted(date: .omitted, time: .shortened)
        let notice = "Spotify is limiting requests. Tunotch will ask again after \(time)."
        lastError = notice
        isShowingRateLimitNotice = true

        rateLimitNoticeTask?.cancel()
        rateLimitNoticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(until.timeIntervalSinceNow, 0) + 1))
            guard !Task.isCancelled, let self, self.isShowingRateLimitNotice else { return }
            self.isShowingRateLimitNotice = false
            if self.lastError == notice {
                self.lastError = nil
            }
        }
    }

    private static func message(for error: Error) -> String {
        if let apiError = error as? SpotifyAPIError {
            return apiError.userMessage
        }
        return error.localizedDescription
    }

    // MARK: - Helpers

    private static func titlesMatch(_ remoteTitle: String?, _ localTitle: String) -> Bool {
        let local = normalizedTitle(localTitle)
        guard !local.isEmpty else { return true }

        let remote = normalizedTitle(remoteTitle ?? "")
        guard !remote.isEmpty else { return false }

        return remote == local || remote.contains(local) || local.contains(remote)
    }

    private static func normalizedTitle(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func authorizationURL(for pending: PendingAuthorization) -> URL? {
        let fields = [
            "client_id": pending.clientID,
            "response_type": "code",
            "redirect_uri": redirectURI,
            "code_challenge_method": "S256",
            "code_challenge": codeChallenge(for: pending.verifier),
            "scope": scopes.joined(separator: " "),
            "state": pending.state
        ]
        return URL(string: "https://accounts.spotify.com/authorize?" + SpotifyAPIClient.formEncoded(fields))
    }

    private static func randomToken(byteCount: Int) -> String {
        var bytes = [UInt8]()
        bytes.reserveCapacity(byteCount)
        for _ in 0..<byteCount {
            bytes.append(UInt8.random(in: UInt8.min...UInt8.max))
        }
        return base64URLEncoded(Data(bytes))
    }

    private static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return base64URLEncoded(Data(digest))
    }

    private static func base64URLEncoded(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

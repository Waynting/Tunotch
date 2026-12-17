//
//  SpotifySettingsView.swift
//  Notchly
//
//  Fork feature: connect a Spotify Web API app and choose the playlists that
//  appear in the island.
//

import SwiftUI
import AppKit

struct SpotifySettingsView: View {
    @ObservedObject var spotifyManager: SpotifyWebAPIManager

    @State private var didCopyRedirectURI = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Spotify Playlists")
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 4)

            SettingsCard {
                VStack(spacing: 0) {
                    clientIDRow
                    SettingsDivider()
                    redirectURIRow
                    SettingsDivider()
                    connectionRow
                }
            }

            if let error = spotifyManager.lastError {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(.red.opacity(0.9))
                    .padding(.horizontal, 4)
            }

            Text(
                "Create an app in the Spotify Developer Dashboard, add the redirect URI above to it, " +
                "then paste its Client ID here. Spotify Premium is required. " +
                "Once connected, the island can add the playing track to its playlist and switch playlists."
            )
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)

            if spotifyManager.isConnected {
                pinnedPlaylistsSection
                    .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - Connection

    private var clientIDRow: some View {
        HStack(spacing: 12) {
            rowLabel(
                title: "Client ID",
                subtitle: "From your app in the Spotify Developer Dashboard."
            )

            Spacer(minLength: 16)

            TextField("Client ID", text: $spotifyManager.clientID)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12, design: .monospaced))
                .frame(width: 260)
                .disabled(spotifyManager.isConnected || spotifyManager.isConnecting)

            Button("Dashboard") {
                if let url = URL(string: SpotifyWebAPIManager.dashboardURL) {
                    NSWorkspace.shared.open(url)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var redirectURIRow: some View {
        HStack(spacing: 12) {
            rowLabel(
                title: "Redirect URI",
                subtitle: SpotifyWebAPIManager.redirectURI
            )

            Spacer(minLength: 16)

            Button(didCopyRedirectURI ? "Copied" : "Copy") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(SpotifyWebAPIManager.redirectURI, forType: .string)
                didCopyRedirectURI = true
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var connectionRow: some View {
        HStack(spacing: 12) {
            rowLabel(title: "Account", subtitle: connectionSubtitle)

            Spacer(minLength: 16)

            if spotifyManager.isConnected {
                Button("Disconnect") {
                    spotifyManager.disconnect()
                }
            } else if spotifyManager.isConnecting {
                ProgressView()
                    .controlSize(.small)

                Button("Cancel") {
                    spotifyManager.cancelConnect()
                }
            } else {
                Button("Connect Spotify") {
                    spotifyManager.connect()
                }
                .disabled(spotifyManager.trimmedClientID.isEmpty)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var connectionSubtitle: String {
        if spotifyManager.isConnected {
            if let accountName = spotifyManager.accountName, !accountName.isEmpty {
                return "Connected as \(accountName)."
            }
            return "Connected."
        }
        if spotifyManager.isConnecting {
            return "Finish signing in from your browser."
        }
        return "Not connected."
    }

    // MARK: - Pinned playlists

    private var pinnedPlaylistsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Playlists in the Island")
                    .font(.system(size: 13, weight: .semibold))

                Spacer()

                if spotifyManager.isLoadingPlaylists {
                    ProgressView()
                        .controlSize(.small)
                }

                Button("Refresh") {
                    Task {
                        await spotifyManager.reloadPlaylists()
                    }
                }
                .disabled(spotifyManager.isLoadingPlaylists)
            }
            .padding(.horizontal, 4)

            SettingsCard {
                if spotifyManager.playlists.isEmpty {
                    Text(spotifyManager.isLoadingPlaylists ? "Loading playlists…" : "No playlists found.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(spotifyManager.playlists) { playlist in
                                playlistRow(playlist)
                            }
                        }
                    }
                    .frame(maxHeight: 280)
                }
            }

            Text(
                "Pinned playlists appear in the expanded island in the order you pin them. " +
                "With nothing pinned, the first few playlists from your library are shown."
            )
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
        }
    }

    private func playlistRow(_ playlist: SpotifyPlaylist) -> some View {
        let isPinned = spotifyManager.isPinned(playlist)

        return Button {
            spotifyManager.togglePinned(playlist)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isPinned ? Color.accentColor : Color.secondary)
                    .frame(width: 18)

                Text(playlist.displayName)
                    .font(.system(size: 13, weight: isPinned ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 12)

                if let owner = playlist.owner?.displayName, !owner.isEmpty {
                    Text(owner)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
                .textSelection(.enabled)
        }
    }
}

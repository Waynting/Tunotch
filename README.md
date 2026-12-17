<p align="center">
  <img src="Notchly/Resources/Assets.xcassets/AppIcon.appiconset/logo_256x256.png" width="96" height="96" alt="Notchly app icon">
</p>

<h1 align="center">Notchly — Spotify playlists fork</h1>

<p align="center">
  A fork of <a href="https://github.com/Notchly/Notchly">Notchly</a> that adds Spotify playlist controls to the MacBook notch.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.6%2B-black?style=flat-square&logo=apple" alt="macOS 14.6+">
  <img src="https://img.shields.io/badge/SwiftUI-Native-orange?style=flat-square&logo=swift" alt="Native SwiftUI app">
  <img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT license">
</p>

> This fork is maintained independently of the Notchly project. It is built from source and is not notarized. For the original app, its releases and its support, see [Notchly/Notchly](https://github.com/Notchly/Notchly).

**中文簡介：** 這是 [Notchly](https://github.com/Notchly/Notchly) 的 fork，在 MacBook 瀏海的播放器上加了兩個 Spotify 功能：把正在播的歌加入歌單，以及快速切換歌單。需要自己從原始碼編譯，並使用自己的 Spotify Client ID。

---

## What this fork adds

Everything in upstream Notchly still works. When Spotify is the active player and you have connected your account, the expanded music island gains:

- **Add to playlist.** A `+` sits next to the track title.
  - Playing from one of your own playlists, and the track is not in it yet (the tracks Smart Shuffle mixes in): one click adds it to that playlist, and "Added to …" appears briefly under the title.
  - In every other case (an album, someone else's playlist, or a track that is already in the playlist): the `+` opens a list of the playlists you can edit, and you pick one.
- **Switch playlists and albums.** A strip of your pinned playlists and albums sits under the transport controls; click one to start it. **All** opens a scrollable list of your whole library.
- **Smart Shuffle indicator.** The shuffle button shows a sparkle while Spotify reports Smart Shuffle as on.

Play, pause, skip and shuffle still go through the local player, as in upstream. The Spotify Web API is only called when the track changes, when the island is opened, or when you click one of these controls.

## Requirements

- A MacBook with a notch, running macOS 14.6 or newer.
- Xcode 26 or newer, to build the app.
- A Spotify **Premium** account. Spotify requires Premium both for the account that owns the developer app and for playback control.
- Your own Spotify developer app (free to create). **No Client ID is included in this repository**, and you should not share yours: see [Why you need your own Client ID](#why-you-need-your-own-client-id).

## Setup

### 1. Create a Spotify app

1. Open the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) and sign in with your Premium account.
2. Choose **Create app**. Enter any name and description.
3. Set the **Redirect URI** to exactly:

   ```
   http://127.0.0.1:43879/callback
   ```

   It must match character for character. `localhost` will not work; Spotify only accepts plain `http` on a loopback IP address.
4. Accept the Developer Terms of Service and save.
5. Open the app's **Settings** and copy the **Client ID**.

You do not need the Client Secret. Sign-in uses Authorization Code with PKCE, which is designed for apps that cannot keep a secret. Never commit a Client Secret anywhere.

### 2. Build and run

```sh
git clone https://github.com/Waynting/Notchly.git
cd Notchly
open Notchly.xcodeproj
```

Press **Run** in Xcode. Or, from the command line:

```sh
scripts/build-fork.zsh --run
```

Quit the official Notchly first if it is running. Both use the same bundle identifier, and Notchly exits at launch when another copy is already running.

The project is set to **Sign to Run Locally**, so no Apple developer account is needed. The trade-off is that macOS may ask again for the Automation and Keychain permissions after a rebuild. To avoid that, select your own team under **Signing & Capabilities** in Xcode.

### 3. Connect Spotify

1. Click the Notchly icon in the menu bar and choose **Settings**.
2. Open **Now Playing** and scroll to **Spotify Playlists**.
3. Paste your Client ID and choose **Connect Spotify**.
4. Approve the request in the browser tab that opens. The tab then says you can close it, and Settings shows **Connected as …**.
5. Under **Your Library**, pin the playlists and saved albums you want in the island, and reorder them under **In the Island**. The album of the track that is playing can be pinned from there in one click. With nothing pinned, the first few playlists from your library are shown.

## Why you need your own Client ID

Spotify places new developer apps on its **Personal** tier, which is meant for personal, non-commercial projects. On that tier, an app works for its owner plus at most five other Spotify users that the owner adds by hand under **User Management** in the dashboard. A Client ID published in a repository would therefore work for almost nobody, and requests from everyone using it would count against one person's quota.

So each person who builds this fork creates their own app. It takes about two minutes and costs nothing beyond the Premium subscription Spotify already requires.

By creating an app you agree to Spotify's [Developer Terms](https://developer.spotify.com/terms). Using this fork for anything commercial is outside what the Personal tier allows.

## Permissions and privacy

The fork requests these Spotify scopes:

| Scope | Used for |
| --- | --- |
| `user-read-playback-state` | Reading the playing track, the playlist it is playing from, and the shuffle mode |
| `user-modify-playback-state` | Starting a playlist |
| `playlist-read-private`, `playlist-read-collaborative` | Listing your playlists and checking whether the playing track is already in one |
| `playlist-modify-private`, `playlist-modify-public` | Adding the playing track to a playlist |
| `user-library-read` | Listing your saved albums so they can be pinned |

What is stored, and where:

- The Client ID and your pinned playlists and albums (ID, name, cover URL) are kept in the app's preferences (`UserDefaults`).
- The Spotify refresh token is kept in your login keychain. Access tokens stay in memory.
- Nothing is sent anywhere except `accounts.spotify.com` and `api.spotify.com`. The fork adds no analytics or telemetry.
- During sign-in only, the app listens on `127.0.0.1:43879` to receive Spotify's redirect. The listener is bound to the loopback interface and is closed as soon as sign-in finishes or is cancelled.

**Disconnect** in Settings deletes the stored token. To revoke access on Spotify's side as well, remove the app under [Apps in your Spotify account](https://www.spotify.com/account/apps/).

## Known limitations

- **Smart Shuffle cannot be switched on from the island.** Spotify's Web API reports whether Smart Shuffle is on but offers no way to enable it, so the shuffle button only toggles plain shuffle. Turn Smart Shuffle on in the Spotify app; the island then shows it.
- Tracks can only be added to playlists you own or collaborate on. Liked Songs is not offered as a target yet.
- Local files and podcast episodes cannot be added.
- Right after a skip, the `+` can take a second to appear, because the Web API lags slightly behind the local player.
- The build is not notarized and does not update itself.

## Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| The browser shows `INVALID_CLIENT: Invalid redirect URI` | The Redirect URI in the Spotify dashboard does not match `http://127.0.0.1:43879/callback` exactly. Fix it, save, and connect again. |
| The app quits right after launch | Another copy of Notchly is running. Quit it from its menu bar icon first. |
| Settings shows "Could not listen for the Spotify sign-in callback." | Another program is using port 43879. Quit it and connect again. |
| Requests fail with 403 | The signed-in Spotify account is not Premium, or it is not the app's owner and has not been added under User Management in the dashboard. |
| No `+` or playlist strip | Spotify is not the active player, the account is not connected, or the playlists have not loaded yet. Use **Refresh** in Settings. |

## Differences from upstream

- New files: `Notchly/Managers/Spotify*.swift`, `Notchly/Models/SpotifyModels.swift`, `Notchly/Views/Island/Music/SpotifyPlaylistViews.swift`, `Notchly/Views/Settings/SpotifySettingsView.swift`, `Notchly/App/ForkConfiguration.swift`, `scripts/build-fork.zsh`.
- The expanded music island and its window are taller, to fit the playlist controls.
- Sparkle updates are turned off (`ForkConfiguration.allowsUpstreamUpdates`), because an upstream update would replace this build with the official one.
- Code signing is set to Sign to Run Locally instead of the upstream team.
- The bundle identifier is unchanged, so this build shares its settings with an installed copy of official Notchly. Run one or the other.

To pull in upstream changes:

```sh
git remote add upstream https://github.com/Notchly/Notchly.git
git fetch upstream
git merge upstream/main
```

## Upstream features

Music controls for Spotify, Apple Music and other sources, battery and charging indicators, lock screen music controls, Focus animations, swipe gestures, multi-display behavior, and Codex / Claude Code / Cursor alerts all come from upstream Notchly. See the [upstream README](https://github.com/Notchly/Notchly#readme) and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how they work.

## Dependencies

- [Sparkle](https://sparkle-project.org/) (linked, but the updater is not started in this fork).
- [SkyLightWindow](https://github.com/Lakr233/SkyLightWindow) for overlay windows.
- [mediaremote-adapter](https://github.com/ejbills/mediaremote-adapter) for Now Playing / MediaRemote access.

The app uses Apple's private `MediaRemote` framework through `mediaremote-adapter`, as upstream does.

## Contributing

Issues and pull requests about the Spotify playlist features are welcome here. Anything about Notchly itself belongs [upstream](https://github.com/Notchly/Notchly/issues).

Please do not commit a Client ID, a Client Secret, tokens, or local signing changes. See [CONTRIBUTING.md](CONTRIBUTING.md) for the project's code layout.

## Credits and license

Notchly is created and maintained by the [Notchly contributors](https://github.com/Notchly/Notchly). This fork's changes are released under the same terms.

Released under the MIT License. See [LICENSE](LICENSE).

Spotify is a trademark of Spotify AB. This project is an independent, non-commercial tool that uses the Spotify Web API and is not affiliated with, sponsored by, or endorsed by Spotify.

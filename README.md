<p align="center">
  <img src="Notchly/Resources/Assets.xcassets/AppIcon.appiconset/logo_256x256.png" width="96" height="96" alt="Notchly app icon">
</p>

<h1 align="center">Notchly — Spotify playlists fork</h1>

<p align="center">
  A fork of <a href="https://github.com/Notchly/Notchly">Notchly</a> that adds Spotify playlist controls to the MacBook notch.
</p>

<p align="center">
  <a href="https://github.com/Waynting/Notchly/releases/latest/download/Notchly-Spotify.dmg"><strong>Download</strong></a>
  ·
  <a href="https://github.com/Waynting/Notchly/releases">Releases</a>
</p>

**中文簡介：** [Notchly](https://github.com/Notchly/Notchly) 的 fork，在 MacBook 瀏海的播放器上加了 Spotify 歌單功能。貼上分享連結就能釘選、切換歌單和專輯，不需要 Client ID；想把正在播的歌加入歌單，再填自己的 Client ID。下載 DMG 就能安裝，第一次開啟要到「系統設定 → 隱私權與安全性」按「強制打開」。

## Install

You need an Apple silicon MacBook with a notch and macOS 14.6 or newer.

1. Download [Notchly-Spotify.dmg](https://github.com/Waynting/Notchly/releases/latest/download/Notchly-Spotify.dmg) and open it.
2. Quit the official Notchly if you use it, then drag Notchly to Applications. This replaces the official app.
3. Open Notchly. macOS blocks it the first time, because this build is not notarized by Apple. Go to **System Settings → Privacy & Security** and choose **Open Anyway**.

### Build from source

Or build it yourself with Xcode 26 or newer:

```sh
git clone https://github.com/Waynting/Notchly.git
cd Notchly
scripts/build-fork.zsh --run
```

macOS may ask for permissions again after each rebuild. To avoid that, pick your own team under **Signing & Capabilities** in Xcode.

## Pin playlists and albums

No Client ID needed.

1. In Spotify, choose **Share** and copy the link of a public playlist or album.
2. In Notchly, open **Settings → Now Playing → Spotify in the Island** and paste it.
3. While Spotify is the active player, expand the island and click a cover to play it. macOS asks for Automation permission the first time.

## Connect your account (optional)

With your own Client ID, the island can also:

- add the playing track to a playlist and show whether it is already there
- list your whole library, including private playlists
- show a sparkle on the shuffle button while Smart Shuffle is on

The button next to the title tells you at a glance whether you need to add the song, which is handy for the tracks Smart Shuffle mixes in:

![The add button in three states: a filled plus when the track is not in the playlist, a checkmark when it already is, and an outlined plus when you are not playing from your own playlist](docs/images/add-button.png)

| Button next to the title | Meaning |
| --- | --- |
| Filled `+` | Not in the playlist you are playing from. Click to add it. |
| Checkmark | Already in that playlist. Click to pick another one. |
| Outlined `+` | Click to pick a playlist. |

To set it up (requires Spotify Premium):

1. Create an app in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) with this exact Redirect URI:

   ```
   http://127.0.0.1:43879/callback
   ```

2. Copy its **Client ID** (not the Client Secret).
3. In Notchly, open **Settings → Now Playing → Connect Spotify (Optional)**, paste it and choose **Connect Spotify**.

Why your own? Spotify limits a personal app to its owner plus five users added by hand, so a shared Client ID would not work.

## Good to know

- Without an account, the island does not highlight what is playing and cannot tell you when Spotify fails to play a link.
- Smart Shuffle can only be switched on in Spotify itself.
- The sign-in token stays in your keychain. The Spotify features talk only to Spotify, and the fork adds no analytics.
- Automatic updates are off, because an official update would replace this build. Download new versions from [Releases](https://github.com/Waynting/Notchly/releases).
- This build shares its settings with the official Notchly, so run only one at a time.

## Credits

Everything else comes from [Notchly](https://github.com/Notchly/Notchly) and its contributors. Report Spotify playlist issues here, and anything else [upstream](https://github.com/Notchly/Notchly/issues).

[MIT License](LICENSE). Not affiliated with or endorsed by Spotify.

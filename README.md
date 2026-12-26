<p align="center">
  <img src="Tunotch/Resources/Assets.xcassets/AppIcon.appiconset/logo_256x256.png" width="96" height="96" alt="Tunotch app icon">
</p>

<h1 align="center">Tunotch</h1>

<p align="center">
  Your Spotify playlists in the MacBook notch.
</p>

<p align="center">
  <a href="https://github.com/Waynting/Tunotch/releases/latest/download/Tunotch.dmg"><strong>Download</strong></a>
  ·
  <a href="https://waynting.github.io/Tunotch/">Website</a>
  ·
  <a href="CHANGELOG.md">Changelog</a>
</p>

<p align="center">
  <img src="site/media/demo.gif" width="720" alt="Animated demo: clicking a pinned cover in the notch plays it, a playlist dragged from Spotify onto the notch gets pinned, covers are reordered by dragging and removed after a right-click, and the add button puts the playing song in a playlist">
</p>

## Hand it to your AI

Copy this and send it to an AI agent that can run commands on your Mac, such as Claude Code, Codex or Cursor. It installs Tunotch and takes care of the optional Spotify setup with you.

```text
Please install and set up Tunotch on this Mac for me.
Read the whole guide first, then follow it step by step:
https://raw.githubusercontent.com/Waynting/Tunotch/main/docs/AI_SETUP.md

Do everything you can yourself, and tell me exactly what to click when you need me.
I will sign in to Spotify and accept its terms myself. Never ask for my password or Client Secret.
Ask me before you replace or delete anything, and do not change macOS security settings.
```

## About

Switch Spotify playlists and add the playing song to one, right from the notch.

Tunotch is a modified version of the open source app [Notchly](https://github.com/Notchly/Notchly), and keeps its battery, Focus, lock screen and AI agent features.

- **No Client ID needed:** drag a playlist or album from Spotify onto the notch to pin it, then click to play it.
- **With your own Client ID:** add the playing song to a playlist or your Liked Songs, and see whether it is already there.

### Controls

| To | Do this |
| --- | --- |
| Open the island | Hover over the notch |
| Pin a playlist or album | Drag it from Spotify onto the notch |
| Play a pin | Click its cover |
| Reorder pins | Drag a cover sideways |
| Remove pins | Right-click a cover, click **×** on the ones to remove, then **Done** |
| Pin from your library | Click **All**, right-click an item, then **Pin** or **Unpin** |
| Add the playing song to a playlist | Click the button next to the title (needs your Client ID) |
| Like the playing song | Click the heart next to the title (needs your Client ID) |

### 中文簡介

在 MacBook 瀏海直接切換 Spotify 歌單，並把正在播的歌加入歌單。

Tunotch 改自開源專案 [Notchly](https://github.com/Notchly/Notchly)，保留了它的電池、專注模式、鎖定畫面和 AI 提醒功能。

- **不需要 Client ID：** 把歌單或專輯從 Spotify 拖到瀏海上就能釘選，點一下就播放。
- **填入自己的 Client ID：** 可以把正在播的歌加入歌單或「已按讚的歌曲」，也看得出它是否已經在裡面。

#### 操作方式

| 想要 | 這樣做 |
| --- | --- |
| 打開瀏海 | 滑鼠移到瀏海上 |
| 釘選歌單或專輯 | 從 Spotify 拖到瀏海上放開 |
| 播放釘選的項目 | 點它的封面 |
| 調整順序 | 左右拖曳封面 |
| 移除釘選 | 在封面上按右鍵，點要移除的 **×**，再按 **Done** |
| 從資料庫釘選 | 點 **All**，在項目上按右鍵，選 **Pin** 或 **Unpin** |
| 把正在播的歌加入歌單 | 點歌名旁的按鈕（需要 Client ID） |
| 對正在播的歌按讚 | 點歌名旁的愛心（需要 Client ID） |

#### 丟給你的 AI

複製下面這段，丟給能在你的 Mac 上執行指令的 AI（例如 Claude Code、Codex 或 Cursor）。它會幫你安裝，並陪你完成選填的 Spotify 設定。

```text
請幫我在這台 Mac 上安裝並設定 Tunotch。
先完整讀過這份說明，再照著步驟做：
https://raw.githubusercontent.com/Waynting/Tunotch/main/docs/AI_SETUP.md

請用繁體中文跟我說明。你能做的都直接做，需要我操作時，告訴我要按哪裡。
Spotify 的登入和同意條款由我自己來，不要向我要密碼或 Client Secret。
要取代或刪除任何東西之前先問我，也不要更改 macOS 的安全性設定。
```

#### 自己安裝

下載 DMG，把 Tunotch 拖進「應用程式」。第一次開啟時，到「系統設定 → 隱私權與安全性」按「強制打開」。

## Install

You need an Apple silicon MacBook with a notch and macOS 14.6 or newer.

1. Download [Tunotch.dmg](https://github.com/Waynting/Tunotch/releases/latest/download/Tunotch.dmg) and open it.
2. Drag Tunotch to Applications. If you also use Notchly, quit it first so the two do not overlap in the notch.
3. Open Tunotch. macOS blocks it the first time, because this build is not notarized by Apple. Go to **System Settings → Privacy & Security** and choose **Open Anyway**.

Coming from Notchly? Your settings are copied over on first launch. If you connected Spotify, connect it once more.

### Build from source

Or build it yourself with Xcode 26 or newer:

```sh
git clone https://github.com/Waynting/Tunotch.git
cd Tunotch
scripts/build-fork.zsh --run
```

macOS may ask for permissions again after each rebuild. To avoid that, pick your own team under **Signing & Capabilities** in Xcode.

## Pin playlists and albums

No Client ID needed.

1. Drag a public playlist or album from Spotify onto the notch, and drop it when the notch opens up.
2. While Spotify is the active player, expand the island and click a cover to play it. macOS asks for Automation permission the first time.

To reorder pins, drag a cover sideways in the island. To remove one, right-click a cover and click its **×**. In the **All** list, right-click an item to pin or unpin it.

To paste a share link instead, or to show only playlists or only albums, open **Settings → Now Playing → Spotify in the Island**.

## Connect your account (optional)

With your own Client ID, the island can also:

- add the playing track to a playlist and show whether it is already there
- add the playing track to your Liked Songs, or remove it, with the heart next to the title
- list your whole library, including private playlists and the albums you saved
- show a sparkle on the shuffle button while Smart Shuffle is on

The button next to the title tells you at a glance whether you need to add the song, which is handy for the tracks Smart Shuffle mixes in:

![The add button in three states: a filled plus when the track is not in the playlist, a checkmark when it already is, and an outlined plus when you are not playing from your own playlist](docs/images/add-button.png)

| Button next to the title | Meaning |
| --- | --- |
| Filled `+` | Not in the playlist you are playing from. Click to add it. |
| Checkmark | Already in that playlist. Click to pick another one. |
| Outlined `+` | Click to pick a playlist. |

To set it up, [hand it to your AI](#hand-it-to-your-ai) or follow these steps (requires Spotify Premium):

1. Create an app in the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) with this exact Redirect URI:

   ```
   http://127.0.0.1:43879/callback
   ```

2. Copy its **Client ID** (not the Client Secret).
3. In Tunotch, open **Settings → Now Playing → Connect Spotify (Optional)**, paste it and choose **Connect Spotify**.

Why your own? Spotify limits a personal app to its owner plus five users added by hand, so a shared Client ID would not work.

## Good to know

- Without an account, the island does not highlight what is playing and cannot tell you when Spotify fails to play a link.
- Smart Shuffle can only be switched on in Spotify itself.
- The sign-in token is a file on your Mac that only your user account can read (`~/Library/Application Support/Tunotch/spotify-refresh-token`). It is not encrypted, so other programs you run could read it. It never includes your Spotify password, and you can revoke it at [spotify.com/account/apps](https://www.spotify.com/account/apps/). The Spotify features talk only to Spotify, and the app adds no analytics.
- From 1.0.2, Tunotch checks GitHub for a new version once a day and can install it for you. To check yourself, choose **Check for Updates...** in the menu bar. Versions 1.0.1 and older have to be updated once by downloading the app again.

## What's new

See the [changelog](CHANGELOG.md).

## Credits

Tunotch is based on [Notchly](https://github.com/Notchly/Notchly) by the Notchly contributors. The battery, Focus, lock screen and AI agent features come from there. Tunotch is an independent project and is not affiliated with Notchly or Spotify.

[MIT License](LICENSE). Report problems in [Issues](https://github.com/Waynting/Tunotch/issues).

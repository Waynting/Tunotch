# Changelog

What changed in each Tunotch release. Versions before 1.0.0 are [Notchly's](https://github.com/Notchly/Notchly/releases).

When you change something users will notice, add a line under **Unreleased**. On release, rename that heading to the version and date and start a new **Unreleased** section.

## Unreleased

## 1.2.1 (2026-12-27)

### Changed
- Updated the part that reads Now Playing ([mediaremote-adapter](https://github.com/Waynting/mediaremote-adapter)). While something plays, Tunotch is no longer woken four times a second for nothing, and play, pause and skip for players other than Spotify and Music no longer start a helper process on every click.

### Fixed
- If the helper process that reads Now Playing stops, Tunotch starts it again. Before, the island showed nothing new until you restarted the app.
- Fixes from the newer adapter: a small thumbnail no longer replaces the full-size cover, and a crash and a hang in reading the helper's output are gone.

## 1.2.0 (2026-12-26)

### Added
- A heart next to the title adds the playing song to your Liked Songs, or removes it. It needs your Spotify account connected; if you connected before this version, click **Allow Access** under **Settings → Now Playing → Spotify** once.

### Changed
- Asks Spotify far less often. Opening the island no longer sends a request on every hover; the shuffle mode is re-read at most every 2 minutes. Skipping through a playlist asks for its details once in 2 minutes instead of once per track.
- When Spotify limits requests, Tunotch waits as long as Spotify asks, also after a restart, instead of asking again every 10 minutes. Settings shows the time it will ask again, and the message goes away by itself.
- While nothing is playing, dragging things around the screen no longer makes Tunotch read the drag pasteboard.

### Fixed
- The shuffle button can no longer start Spotify or Music after you quit it.
- A paused player that has quit is cleared from the island instead of being checked on every minute.

## 1.1.1 (2026-12-18)

### Added
- A website at [waynting.github.io/Tunotch](https://waynting.github.io/Tunotch/) with a demo video.
- This changelog.

### Changed
- Uses less battery. While playback is paused, Tunotch checks for another player less and less often instead of every 4 seconds, and stops checking while the display is off or the Mac is locked.
- The playback position only updates while the expanded island or the lock screen player is showing it, so the island no longer redraws every second while music plays.
- Volume, mute and battery changes are picked up as macOS reports them instead of by asking every few seconds.
- The internet check runs only while network alerts are turned on and the display is on and unlocked.
- The equalizer bars stop while the display is off and animate at a lower frame rate in Low Power Mode.
- A Codex session that has sent nothing for 3 hours is taken to have ended, so its timer stops.

## 1.1.0 (2026-12-17)

### Added
- Drag a cover sideways in the island to reorder your pins.
- Right-click a cover to remove pins, or right-click an item in the **All** list to pin or unpin it.
- A scroll bar below the covers shows when there are more. Drag it or click it to move along.

## 1.0.4 (2026-12-17)

### Changed
- Updating no longer asks for your Mac password. If Spotify is connected, macOS asks one last time after this update so Tunotch can move your sign-in out of the keychain.
- Your Spotify sign-in is now a file that only your user account can read (`~/Library/Application Support/Tunotch/spotify-refresh-token`). It is not encrypted and does not contain your Spotify password.

## 1.0.3 (2026-12-17)

### Added
- Choose whether the island shows playlists, albums or both, under **Settings → Now Playing → Spotify in the Island**.
- With your Spotify account connected, the albums you saved appear in the island by themselves until you pin something.

### Fixed
- Dragging a playlist or album from Spotify onto the notch works. In 1.0.1 and 1.0.2 the notch did not react to it.

## 1.0.2 (2026-12-17)

### Added
- Tunotch updates itself from its GitHub releases. It checks once a day, and **Check for Updates...** is in the menu bar and on the About page.

## 1.0.1 (2026-12-17)

### Added
- Drag a playlist or album from Spotify onto the notch to pin it. Several at once works too.
- Settings offers to pin the Spotify playlist or album whose link you just copied, and accepts drags.

## 1.0.0 (2026-12-17)

First release under the name Tunotch, previously the Spotify playlists fork of Notchly 1.2.3.

### Added
- Pin Spotify playlists and albums by share link and play them from the notch. No Client ID needed.
- With your own Client ID: add the playing track to a playlist in one click, and see a checkmark when it is already there.
- Your Notchly settings are copied over on first launch.

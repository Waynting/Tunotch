#!/bin/zsh
set -eu
cd "${0:A:h:h}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc -module-cache-path "$work/cache" -default-isolation MainActor \
  Notchly/Managers/{PlaybackCommand,AgentEventManager,AgentHookInstallState,CodexHookIntegrationManager,SettingsManager}.swift \
  Notchly/Managers/WallpaperSnapshot.swift Notchly/Models/{CodexSessions,LockScreenOverlayState,PlaybackTiming}.swift \
  Tests/PowerTimingTests.swift \
  Notchly/Views/Island/LockScreenArtworkBackdrop.swift Tests/ArtworkBackdropTests.swift \
  Notchly/Models/{SpotifyModels,SpotifyLink,SpotifyIslandContent}.swift Tests/Spotify{Link,IslandContent,TokenStore}Tests.swift Notchly/Managers/SpotifyTokenStore.swift \
  Notchly/App/NotchlySettingsMigration.swift Tests/SettingsMigrationTests.swift \
  Tests/WallpaperSnapshotTests.swift Tests/Regression.swift -o "$work/regression"
"$work/regression"

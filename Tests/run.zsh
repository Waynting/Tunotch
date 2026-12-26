#!/bin/zsh
set -eu
cd "${0:A:h:h}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc -module-cache-path "$work/cache" -default-isolation MainActor \
  Tunotch/Managers/{PlaybackCommand,AgentEventManager,AgentHookInstallState,CodexHookIntegrationManager,SettingsManager}.swift \
  Tunotch/Managers/WallpaperSnapshot.swift Tunotch/Models/{CodexSessions,LockScreenOverlayState,PlaybackTiming}.swift \
  Tests/PowerTimingTests.swift \
  Tunotch/Views/Island/LockScreenArtworkBackdrop.swift Tests/ArtworkBackdropTests.swift \
  Tunotch/Models/{SpotifyModels,SpotifyLink,SpotifyIslandContent}.swift Tests/Spotify{Link,IslandContent,TokenStore}Tests.swift Tunotch/Managers/SpotifyTokenStore.swift \
  Tunotch/App/UpstreamSettingsMigration.swift Tests/SettingsMigrationTests.swift \
  Tests/WallpaperSnapshotTests.swift Tests/Regression.swift -o "$work/regression"
"$work/regression"

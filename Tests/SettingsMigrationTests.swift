import Foundation

func testSettingsMigration() {
    let migrated = UpstreamSettingsMigration.settings(from: [
        "spotifyClientID": "abc",
        "islandWidth": 300,
        "launchAtLogin": true,
        "SUHasLaunchedBefore": true,
        "NSWindow Frame settings": "0 0 1 1",
        "spotifyGrantedScopes": ["user-library-read"]
    ])
    precondition(Set(migrated.keys) == ["spotifyClientID", "islandWidth"])
    print("Settings migration passed.")
}

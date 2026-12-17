import Foundation

func testSpotifyTokenStore() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appendingPathComponent("Tunotch/token")

    precondition(SpotifyTokenStore.read(from: file) == nil)
    for token in ["first", "second"] {
        precondition(SpotifyTokenStore.write(token, to: file))
        precondition(SpotifyTokenStore.read(from: file) == token)
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        precondition((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
    }
    let names = try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path)
    precondition(names == ["token"])
    precondition(SpotifyTokenStore.write("", to: file) && SpotifyTokenStore.read(from: file) == nil)
    precondition(!SpotifyTokenStore.write("x", to: URL(fileURLWithPath: "/dev/null/token")))
    print("Spotify token file passed.")
}

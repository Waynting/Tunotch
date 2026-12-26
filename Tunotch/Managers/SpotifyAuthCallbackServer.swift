//
//  SpotifyAuthCallbackServer.swift
//  Tunotch
//
//  A minimal HTTP listener on 127.0.0.1 that receives the Spotify
//  authorization redirect. Spotify only allows plain HTTP redirect URIs on a
//  loopback IP literal, so this is how a desktop app completes PKCE sign-in.
//
//  Written against BSD sockets instead of Network.framework: this target adds
//  /System/Library/PrivateFrameworks to its framework search paths, which
//  shadows the public Network module and makes `import Network` fail to build.
//

import Darwin
import Foundation

nonisolated final class SpotifyAuthCallbackServer: @unchecked Sendable {
    typealias Handler = @Sendable ([String: String]) -> Void

    private let queue = DispatchQueue(label: "io.github.waynting.Tunotch.spotify-auth-callback")
    private var acceptSource: DispatchSourceRead?

    /// Starts listening. Throws if the port cannot be bound.
    /// `onCallback` receives the redirect's query parameters on a background queue.
    func start(port: UInt16, path: String, onCallback: @escaping Handler) throws {
        stop()

        let descriptor = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else {
            throw SpotifyAPIError.callbackServerUnavailable
        }

        var reuseAddress: Int32 = 1
        _ = Darwin.setsockopt(
            descriptor,
            SOL_SOCKET,
            SO_REUSEADDR,
            &reuseAddress,
            socklen_t(MemoryLayout<Int32>.size)
        )

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))

        let addressLength = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bindResult = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                Darwin.bind(descriptor, socketAddress, addressLength)
            }
        }

        guard bindResult == 0, Darwin.listen(descriptor, 4) == 0 else {
            Darwin.close(descriptor)
            throw SpotifyAPIError.callbackServerUnavailable
        }

        let source = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: queue)
        source.setEventHandler {
            let connection = Darwin.accept(descriptor, nil, nil)
            guard connection >= 0 else { return }

            SpotifyAuthCallbackServer.serve(
                connection,
                expectedPath: path,
                onCallback: onCallback
            )
        }
        source.setCancelHandler {
            Darwin.close(descriptor)
        }
        source.resume()
        acceptSource = source
    }

    func stop() {
        acceptSource?.cancel()
        acceptSource = nil
    }

    private static func serve(_ connection: Int32, expectedPath: String, onCallback: Handler) {
        defer { Darwin.close(connection) }

        var noSigPipe: Int32 = 1
        _ = Darwin.setsockopt(
            connection,
            SOL_SOCKET,
            SO_NOSIGPIPE,
            &noSigPipe,
            socklen_t(MemoryLayout<Int32>.size)
        )

        // Browsers open speculative connections that never send a request.
        var receiveTimeout = timeval(tv_sec: 3, tv_usec: 0)
        _ = Darwin.setsockopt(
            connection,
            SOL_SOCKET,
            SO_RCVTIMEO,
            &receiveTimeout,
            socklen_t(MemoryLayout<timeval>.size)
        )

        var buffer = [UInt8](repeating: 0, count: 16_384)
        let received = Darwin.recv(connection, &buffer, buffer.count, 0)
        let request = received > 0 ? String(decoding: buffer[0..<received], as: UTF8.self) : ""

        let target = SpotifyAuthCallbackServer.requestTarget(from: request)
        let components = URLComponents(string: "http://127.0.0.1" + target)
        let matchesPath = components?.path == expectedPath

        var parameters: [String: String] = [:]
        for item in components?.queryItems ?? [] {
            parameters[item.name] = item.value ?? ""
        }

        let succeeded = matchesPath && parameters["code"] != nil
        let response = SpotifyAuthCallbackServer.httpResponse(found: matchesPath, succeeded: succeeded)
        response.withUnsafeBytes { bytes in
            _ = Darwin.send(connection, bytes.baseAddress, bytes.count, 0)
        }

        if matchesPath {
            onCallback(parameters)
        }
    }

    /// Extracts "/callback?code=…" from "GET /callback?code=… HTTP/1.1".
    private static func requestTarget(from request: String) -> String {
        let firstLine = request.components(separatedBy: "\r\n").first ?? ""
        let parts = firstLine.components(separatedBy: " ")
        return parts.count >= 2 ? parts[1] : ""
    }

    private static func httpResponse(found: Bool, succeeded: Bool) -> Data {
        let statusLine = found ? "200 OK" : "404 Not Found"
        let headline: String
        if !found {
            headline = "Not found"
        } else if succeeded {
            headline = "Spotify is connected. You can close this tab."
        } else {
            headline = "Spotify sign-in was not completed. You can close this tab and try again."
        }

        let body = """
        <!doctype html><html><head><meta charset="utf-8"><title>Tunotch</title></head>\
        <body style="font-family:-apple-system,sans-serif;background:#111;color:#eee;\
        display:flex;align-items:center;justify-content:center;height:100vh;margin:0">\
        <p>\(headline)</p></body></html>
        """

        let head = "HTTP/1.1 \(statusLine)\r\n" +
            "Content-Type: text/html; charset=utf-8\r\n" +
            "Content-Length: \(body.utf8.count)\r\n" +
            "Connection: close\r\n\r\n"

        return Data((head + body).utf8)
    }
}

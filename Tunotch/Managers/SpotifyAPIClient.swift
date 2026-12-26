//
//  SpotifyAPIClient.swift
//  Tunotch
//
//  Token lifecycle and HTTP transport for the Spotify Web API.
//  Feature logic lives in `SpotifyWebAPIManager`.
//

import Foundation

@MainActor
final class SpotifyAPIClient {
    private static let apiBase = "https://api.spotify.com/v1"
    private static let tokenEndpoint = "https://accounts.spotify.com/api/token"
    private static let unreservedCharacters = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    var clientID = ""

    /// Called when Spotify rejects the stored refresh token and it has been discarded.
    var onAuthorizationLost: (() -> Void)?

    private let session: URLSession
    private let decoder: JSONDecoder

    private var accessToken: String?
    private var accessTokenExpiry = Date.distantPast
    private var cachedRefreshToken: String?
    private var didLoadRefreshToken = false
    private var refreshTask: Task<String, Error>?
    private static let rateLimitedUntilKey = "spotifyRateLimitedUntil"

    /// Until when Spotify asked to be left alone. Kept across launches, so
    /// restarting the app does not send requests into a limit that still holds.
    private(set) var rateLimitedUntil: Date {
        didSet {
            UserDefaults.standard.set(rateLimitedUntil.timeIntervalSince1970, forKey: Self.rateLimitedUntilKey)
        }
    }

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        session = URLSession(configuration: configuration)

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        self.decoder = decoder

        let stored = UserDefaults.standard.double(forKey: Self.rateLimitedUntilKey)
        // A date further away than the longest wait is a changed clock, not a limit.
        let latest = Date().addingTimeInterval(SpotifyRateLimit.longestDelay)
        rateLimitedUntil = stored > 0 ? min(Date(timeIntervalSince1970: stored), latest) : .distantPast
    }

    // MARK: - Tokens

    var hasRefreshToken: Bool {
        storedRefreshToken() != nil
    }

    func clearTokens() {
        accessToken = nil
        accessTokenExpiry = .distantPast
        cachedRefreshToken = nil
        didLoadRefreshToken = true
        SpotifyTokenStore.delete()
    }

    /// Redeems the authorization code and returns the scopes that were granted.
    @discardableResult
    func exchangeAuthorizationCode(
        _ code: String,
        verifier: String,
        redirectURI: String
    ) async throws -> Set<String> {
        let response = try await requestToken([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURI,
            "client_id": clientID,
            "code_verifier": verifier
        ])

        guard let refreshToken = response.refreshToken, !refreshToken.isEmpty else {
            throw SpotifyAPIError.authorization("Spotify did not return a refresh token.")
        }

        install(response)
        return Set((response.scope ?? "").split(separator: " ").map(String.init))
    }

    private func storedRefreshToken() -> String? {
        if !didLoadRefreshToken {
            cachedRefreshToken = SpotifyTokenStore.load()
            didLoadRefreshToken = true
        }
        return cachedRefreshToken
    }

    private func install(_ response: SpotifyTokenResponse) {
        accessToken = response.accessToken
        accessTokenExpiry = Date().addingTimeInterval(response.expiresIn ?? 3600)

        // PKCE refresh tokens rotate: keep whichever one Spotify sent last.
        if let rotated = response.refreshToken, !rotated.isEmpty {
            cachedRefreshToken = rotated
            didLoadRefreshToken = true
            SpotifyTokenStore.save(rotated)
        }
    }

    private func validAccessToken() async throws -> String {
        if let accessToken, accessTokenExpiry.timeIntervalSinceNow > 30 {
            return accessToken
        }

        // Share one refresh between concurrent callers: a rotated refresh token
        // can only be redeemed once.
        if let refreshTask {
            return try await refreshTask.value
        }

        let task = Task<String, Error> { [weak self] in
            guard let self else { throw SpotifyAPIError.notConnected }
            return try await self.refreshAccessToken()
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    private func refreshAccessToken() async throws -> String {
        guard !clientID.isEmpty else { throw SpotifyAPIError.missingClientID }
        guard let currentRefreshToken = storedRefreshToken() else {
            throw SpotifyAPIError.notConnected
        }

        do {
            let response = try await requestToken([
                "grant_type": "refresh_token",
                "refresh_token": currentRefreshToken,
                "client_id": clientID
            ])
            install(response)
            return response.accessToken
        } catch SpotifyAPIError.http(let status, _) where status == 400 || status == 401 {
            clearTokens()
            onAuthorizationLost?()
            throw SpotifyAPIError.authorization("Spotify sign-in expired. Connect again.")
        }
    }

    private func requestToken(_ fields: [String: String]) async throws -> SpotifyTokenResponse {
        guard let url = URL(string: Self.tokenEndpoint) else {
            throw SpotifyAPIError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(Self.formEncoded(fields).utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyAPIError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw SpotifyAPIError.http(status: http.statusCode, message: Self.errorMessage(from: data))
        }

        return try decode(SpotifyTokenResponse.self, from: data)
    }

    // MARK: - Requests

    func get<Response: Decodable>(
        _ type: Response.Type,
        _ path: String,
        query: [URLQueryItem] = []
    ) async throws -> Response {
        let data = try await send("GET", path, query: query)
        return try decode(type, from: data)
    }

    /// Like `get`, but returns `nil` for an empty body (HTTP 204).
    func getIfPresent<Response: Decodable>(
        _ type: Response.Type,
        _ path: String,
        query: [URLQueryItem] = []
    ) async throws -> Response? {
        let data = try await send("GET", path, query: query)
        guard !data.isEmpty else { return nil }
        return try decode(type, from: data)
    }

    @discardableResult
    func send(
        _ method: String,
        _ path: String,
        query: [URLQueryItem] = [],
        json: [String: Any]? = nil
    ) async throws -> Data {
        guard rateLimitedUntil < Date() else { throw SpotifyAPIError.rateLimited }

        var token = try await validAccessToken()
        var (data, response) = try await perform(method, path, query: query, json: json, token: token)

        if response.statusCode == 401 {
            accessToken = nil
            token = try await validAccessToken()
            (data, response) = try await perform(method, path, query: query, json: json, token: token)
        }

        if response.statusCode == 429 {
            // Fork note: this waited at most 10 minutes. A used-up quota asks
            // for much longer, and asking again early only keeps it used up.
            let header = response.value(forHTTPHeaderField: "Retry-After")
            rateLimitedUntil = Date().addingTimeInterval(SpotifyRateLimit.delay(retryAfter: header))
            throw SpotifyAPIError.rateLimited
        }

        guard (200..<300).contains(response.statusCode) else {
            throw SpotifyAPIError.http(
                status: response.statusCode,
                message: Self.errorMessage(from: data)
            )
        }

        return data
    }

    func decode<Response: Decodable>(_ type: Response.Type, from data: Data) throws -> Response {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw SpotifyAPIError.invalidResponse
        }
    }

    private func perform(
        _ method: String,
        _ path: String,
        query: [URLQueryItem],
        json: [String: Any]?,
        token: String
    ) async throws -> (Data, HTTPURLResponse) {
        guard var components = URLComponents(string: Self.apiBase + path) else {
            throw SpotifyAPIError.invalidResponse
        }
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let url = components.url else {
            throw SpotifyAPIError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let json {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: json)
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyAPIError.invalidResponse
        }
        return (data, http)
    }

    // MARK: - Encoding helpers

    static func formEncoded(_ fields: [String: String]) -> String {
        fields
            .sorted { $0.key < $1.key }
            .map { percentEncoded($0.key) + "=" + percentEncoded($0.value) }
            .joined(separator: "&")
    }

    static func percentEncoded(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: unreservedCharacters) ?? value
    }

    private static func errorMessage(from data: Data) -> String {
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return ""
        }
        if let error = object["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        if let description = object["error_description"] as? String {
            return description
        }
        if let error = object["error"] as? String {
            return error
        }
        return ""
    }
}

import Foundation
import Observation
import RadioCore
import Security

/// The sign-in at Spotify, with the developer app of the person. The refresh token is in the keychain of this phone.
@MainActor @Observable
final class SpotifyAccount {
    private(set) var isConnected: Bool
    /// Not a secret, so it may be kept with the other choices.
    private(set) var clientID: String

    @ObservationIgnored private var access: (token: String, until: Date)?
    @ObservationIgnored private var refreshing: Task<String, any Error>?

    private static let clientIDKey = "spotifyClientID"

    private struct Tokens: Decodable {
        let access_token: String
        let expires_in: Double
        let refresh_token: String?
    }

    init() {
        clientID = UserDefaults.standard.string(forKey: Self.clientIDKey) ?? ""
        isConnected = Keychain.read() != nil
    }

    /// Finishes a sign-in with the address Spotify came back with.
    func finish(_ login: SpotifyLogin, callback: URL) async throws {
        let tokens = try await request([
            "grant_type": "authorization_code",
            "code": login.code(from: callback),
            "redirect_uri": SpotifyLogin.redirect,
            "client_id": login.clientID,
            "code_verifier": login.verifier,
        ])
        guard let refresh = tokens.refresh_token, Keychain.write(refresh) else { throw MusicProblem.denied }
        access = (tokens.access_token, Date.now + tokens.expires_in)
        clientID = login.clientID
        UserDefaults.standard.set(clientID, forKey: Self.clientIDKey)
        isConnected = true
    }

    /// Forgets the sign-in. The Client ID stays, so connecting again is one tap.
    func disconnect() {
        refreshing?.cancel()
        refreshing = nil
        access = nil
        Keychain.delete()
        isConnected = false
    }

    /// Call when Spotify no longer takes the token, so the next one is fresh.
    func forgetAccess() {
        access = nil
    }

    /// A token that still works. Several calls at once share one refresh, because a refresh token may work only once.
    func token() async throws -> String {
        if let access, access.until > Date.now + 60 { return access.token }
        if let refreshing { return try await refreshing.value }
        let task = Task { try await refresh() }
        refreshing = task
        defer { refreshing = nil }
        return try await task.value
    }

    private func refresh() async throws -> String {
        guard let old = Keychain.read() else { throw MusicProblem.denied }
        do {
            let tokens = try await request([
                "grant_type": "refresh_token", "refresh_token": old, "client_id": clientID,
            ])
            try Task.checkCancellation()
            if let new = tokens.refresh_token { _ = Keychain.write(new) }
            access = (tokens.access_token, Date.now + tokens.expires_in)
            return tokens.access_token
        } catch MusicProblem.denied {
            // Withdrawn, or older than the 180 days Spotify allows.
            disconnect()
            throw MusicProblem.denied
        }
    }

    private func request(_ fields: [String: String]) async throws -> Tokens {
        var body = URLComponents()
        body.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = body.percentEncodedQuery.map { Data($0.replacingOccurrences(of: "+", with: "%2B").utf8) }
        let (data, response) = try await URLSession.shared.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: return try JSONDecoder().decode(Tokens.self, from: data)
        case 400, 401: throw MusicProblem.denied
        default: throw URLError(.badServerResponse)
        }
    }
}

/// One secret in the keychain: readable after the first unlock, because switching happens on a locked phone.
private enum Keychain {
    private static let item: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "nl.dcsbl.radiomixup.spotify",
        kSecAttrAccount as String: "refresh-token",
    ]

    static func read() -> String? {
        var query = item
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func write(_ secret: String) -> Bool {
        delete()
        var new = item
        new[kSecValueData as String] = Data(secret.utf8)
        new[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(new as CFDictionary, nil) == errSecSuccess
    }

    static func delete() {
        SecItemDelete(item as CFDictionary)
    }
}

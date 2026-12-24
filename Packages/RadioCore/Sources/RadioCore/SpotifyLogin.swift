import CryptoKit
import Foundation

/// One sign-in at Spotify with PKCE, so no client secret is needed on the phone.
public struct SpotifyLogin: Sendable {
    public static let scheme = "radio-mixup-login"
    /// Has to be in the Spotify app of the person exactly like this.
    public static let redirect = "radio-mixup-login://callback"
    /// Reading playlists, seeing where Spotify can play, and play and pause. Nothing else.
    static let scopes = "playlist-read-private playlist-read-collaborative user-read-playback-state user-modify-playback-state"

    public enum Problem: Error {
        case notAClientID, refused
    }

    public let clientID: String
    public let verifier: String
    let state: String

    public init(clientID: String) {
        self.init(clientID: clientID, verifier: Self.random(64), state: Self.random(24))
    }

    init(clientID: String, verifier: String, state: String) {
        self.clientID = clientID
        self.verifier = verifier
        self.state = state
    }

    /// Cleans a typed or pasted Client ID: 32 letters and digits.
    public static func cleaned(clientID: String) throws -> String {
        var text = clientID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if text.hasPrefix("client id") {
            text = String(text.dropFirst(9)).trimmingCharacters(in: CharacterSet(charactersIn: ": \n\t"))
        }
        guard text.count == 32, text.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { throw Problem.notAClientID }
        return text
    }

    /// The page where someone gives permission.
    public var page: URL {
        var page = URLComponents(string: "https://accounts.spotify.com/authorize")!
        page.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirect),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "scope", value: Self.scopes),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
        ]
        return page.url!
    }

    /// Takes the code out of the address Spotify came back with. Refuses an answer to another sign-in.
    public func code(from callback: URL) throws -> String {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("state") == state, let code = value("code"), !code.isEmpty else { throw Problem.refused }
        return code
    }

    var challenge: String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func random(_ length: Int) -> String {
        let characters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
        return String((0..<length).map { _ in characters.randomElement()! })
    }
}

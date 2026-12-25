import Foundation
import RadioCore

/// Lets the Spotify app on this phone play, through the Web API.
///
/// Experiment for personal use. Spotify's developer policy (III.5) does not allow mixing with another stream,
/// so this may not go into a build for anyone else.
@MainActor
final class SpotifyPlayer: PlaylistPlayer {
    let account: SpotifyAccount
    /// A pause that is still on its way, so a quick play after it does not arrive first.
    private var pausing: Task<Void, Never>?

    init(account: SpotifyAccount) {
        self.account = account
    }

    private struct Page: Decodable {
        struct Playlist: Decodable {
            let uri: String
            let name: String
        }

        /// Spotify can send null for a playlist it no longer has.
        let items: [Playlist?]
        let next: URL?
    }

    private struct Devices: Decodable {
        let devices: [SpotifyDevice]
    }

    private struct State: Decodable {
        struct Context: Decodable {
            let uri: String
        }

        let context: Context?
        let isPlaying: Bool

        private enum CodingKeys: String, CodingKey {
            case context
            case isPlaying = "is_playing"
        }
    }

    func playlists() async throws -> [ChosenPlaylist] {
        var found: [ChosenPlaylist] = []
        var next = URL(string: "https://api.spotify.com/v1/me/playlists?limit=50")
        while let url = next {
            // The token goes along, so never follow a page to another server.
            guard url.scheme == "https", url.host() == "api.spotify.com" else { break }
            let page = try JSONDecoder().decode(Page.self, from: try await send("GET", url))
            found += page.items.compactMap { $0 }.map { ChosenPlaylist(id: $0.uri, name: $0.name, service: .spotify) }
            next = page.next
        }
        return found.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func play(_ chosen: ChosenPlaylist) async throws {
        await pausing?.value
        let devices = try JSONDecoder().decode(Devices.self, from: try await send("GET", player("devices"))).devices
        guard let phone = SpotifyDevice.phone(in: devices)?.id else { throw MusicProblem.spotifyAsleep }
        // Empty when nothing has played for a while.
        let state = try? JSONDecoder().decode(State.self, from: try await send("GET", player()))
        let isChosen = state?.context?.uri == chosen.id
        // Spotify refuses to start what is already playing.
        if isChosen, state?.isPlaying == true { return }
        let body = isChosen ? nil : try JSONEncoder().encode(["context_uri": chosen.id])
        let url = player("play").appending(queryItems: [URLQueryItem(name: "device_id", value: phone)])
        _ = try await send("PUT", url, body: body)
    }

    func pause() async {
        let task = Task {
            // Already paused gives an error too, and there is nothing to do about either.
            _ = try? await send("PUT", player("pause"))
        }
        pausing = task
        await task.value
    }

    private func player(_ path: String = "") -> URL {
        let player = URL(string: "https://api.spotify.com/v1/me/player")!
        return path.isEmpty ? player : player.appending(path: path)
    }

    private func send(_ method: String, _ url: URL, body: Data? = nil, retry: Bool = true) async throws -> Data {
        let token = try await account.token()
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if method == "PUT" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body ?? Data()
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200..<300:
            return data
        case 401 where retry:
            account.forgetAccess()
            return try await send(method, url, body: body, retry: false)
        case 401: throw MusicProblem.denied
        case 403: throw MusicProblem.spotifyRefuses
        case 404: throw MusicProblem.spotifyAsleep
        default: throw URLError(.badServerResponse)
        }
    }
}

import Foundation
import MusicKit

/// The playlist a person picked. Only the id and name are kept, on the phone.
struct ChosenPlaylist: Codable, Hashable, Identifiable {
    let id: String
    let name: String
}

/// Reads playlists from the library and plays one in the Music app.
@MainActor
final class PlaylistPlayer {
    /// No permission to use Apple Music.
    struct Denied: Error {}
    /// The playlist is no longer in the library.
    struct Missing: Error {}

    private let player = SystemMusicPlayer.shared
    private var queued: String?

    func playlists() async throws -> [ChosenPlaylist] {
        try await askPermission()
        var request = MusicLibraryRequest<Playlist>()
        request.sort(by: \.name, ascending: true)
        return try await request.response().items.map { ChosenPlaylist(id: $0.id.rawValue, name: $0.name) }
    }

    /// Goes on where the playlist was left, or starts it.
    func play(_ chosen: ChosenPlaylist) async throws {
        try await askPermission()
        if queued != chosen.id {
            var request = MusicLibraryRequest<Playlist>()
            request.filter(matching: \.id, equalTo: MusicItemID(chosen.id))
            guard let playlist = try await request.response().items.first else { throw Missing() }
            player.queue = [playlist]
            queued = chosen.id
        }
        do {
            try await player.play()
        } catch {
            queued = nil
            throw error
        }
    }

    func pause() {
        player.pause()
    }

    private func askPermission() async throws {
        guard await MusicAuthorization.request() == .authorized else { throw Denied() }
    }
}

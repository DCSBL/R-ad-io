import Foundation
import MusicKit

/// Reads playlists from the library and plays one in the Music app.
@MainActor
final class AppleMusicPlayer: PlaylistPlayer {
    private let player = SystemMusicPlayer.shared
    private var queued: String?

    func playlists() async throws -> [ChosenPlaylist] {
        try await askPermission()
        var request = MusicLibraryRequest<Playlist>()
        request.sort(by: \.name, ascending: true)
        return try await request.response().items.map {
            ChosenPlaylist(id: $0.id.rawValue, name: $0.name, service: .appleMusic)
        }
    }

    func play(_ chosen: ChosenPlaylist) async throws {
        try await askPermission()
        if queued != chosen.id {
            var request = MusicLibraryRequest<Playlist>()
            request.filter(matching: \.id, equalTo: MusicItemID(chosen.id))
            guard let playlist = try await request.response().items.first else { throw MusicProblem.playlistGone }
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

    func pause() async {
        player.pause()
    }

    private func askPermission() async throws {
        guard await MusicAuthorization.request() == .authorized else { throw MusicProblem.denied }
    }
}

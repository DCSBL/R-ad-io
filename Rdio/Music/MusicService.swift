import Foundation

/// Where a playlist comes from.
enum MusicService: String, Codable, CaseIterable, Identifiable {
    case appleMusic, spotify
    var id: Self { self }
}

/// The playlist a person picked. Only this is kept, on the phone.
struct ChosenPlaylist: Codable, Hashable, Identifiable {
    let id: String
    let name: String
    let service: MusicService
}

/// Reads playlists from a music service and plays one.
@MainActor
protocol PlaylistPlayer {
    func playlists() async throws -> [ChosenPlaylist]
    /// Goes on where the playlist was left, or starts it.
    func play(_ chosen: ChosenPlaylist) async throws
    func pause() async
}

/// What a person can do something about.
enum MusicProblem: Error {
    /// No permission, or not signed in.
    case denied
    /// The playlist is no longer there.
    case playlistGone
    /// Spotify is not open on this phone, so nothing can play.
    case spotifyAsleep
    /// Spotify refuses: no Premium, or the account is not on the list of the developer app.
    case spotifyRefuses
}

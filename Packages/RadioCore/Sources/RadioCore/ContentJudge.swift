/// What the title in the stream says about the moment.
public enum StreamTitle: Equatable, Sendable {
    case song(Track)
    /// The station says there is no music: talk, news or ads.
    case noMusic
    /// Nothing that helps.
    case empty

    public init(_ text: String, station: Station) {
        if let track = Track(streamTitle: text, station: station) {
            self = .song(track)
        } else {
            self = station.saysNoMusic(text) ? .noMusic : .empty
        }
    }
}

/// Decides between music and talk: by what the station says itself, with the network as backup.
///
/// A title that says there is no music counts for every station that sends one. A song only counts for NPO, because
/// other stations leave it there while someone talks. Titles hold through a whole block of ads, where the network takes
/// jingles for music. Measured on 25 December 2026, see docs/architecture.md.
public struct ContentJudge {
    private var meter = TalkMeter()
    private var title = StreamTitle.empty
    /// How many scores the network has said the same.
    private var same = 0

    public init() {}

    /// The average chance of talk according to the network.
    public var average: Float { meter.average }

    public var content: Content {
        let seconds = Double(same) * LogMelStream.secondsPerPatch
        switch title {
        case .empty:
            return meter.content
        case .noMusic:
            return meter.content == .music && seconds >= Limits.networkOverrulesTitle ? .music : .talk
        case .song:
            return meter.content == .talk && seconds >= Limits.networkOverrulesTitle ? .talk : .music
        }
    }

    public mutating func add(_ score: Float) {
        let before = meter.content
        meter.add(score)
        same = meter.content == before ? same + 1 : 1
    }

    public mutating func add(_ title: StreamTitle, of station: Station) {
        if case .song = title, !station.titlesFollowSongs { self.title = .empty } else { self.title = title }
    }
}

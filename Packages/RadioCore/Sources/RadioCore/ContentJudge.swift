/// What the title in the stream says about the moment.
public enum StreamTitle: Equatable, Sendable {
    case song(Track)
    /// The name of the station and its programme: talk, news or ads.
    case programme
    /// Nothing that helps.
    case empty

    public init(_ text: String, station: Station) {
        if let track = Track(streamTitle: text, station: station) {
            self = .song(track)
        } else {
            self = station.namesProgramme && text.hasPrefix(station.name + " - ") ? .programme : .empty
        }
    }
}

/// Decides between music and talk: by the titles for a station that also names its programmes, with the network as
/// backup. For other stations a title stays there after the song, so the network decides alone.
///
/// Measured on an hour of NPO Radio 2: titles and network agree 97% of the time. Titles come 5 to 10 seconds late, but
/// hold through a whole block of ads, where the network takes jingles for music.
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
        case .programme:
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
        self.title = station.namesProgramme ? title : .empty
    }
}

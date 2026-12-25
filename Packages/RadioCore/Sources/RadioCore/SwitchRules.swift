/// What a person hears.
public enum Loudness: String, Sendable {
    case full
    /// Turned down or silent while the radio talks.
    case quiet
}

/// What happens when there is no music.
public enum TalkAction: String, CaseIterable, Sendable {
    case lower, mute
}

/// Two kinds of talk that can be told apart without understanding a word.
public enum TalkKind: Sendable {
    case adsAndNews, presenter

    /// Around the whole hour, or longer than a presenter talks: ads and news. Measured on NPO Radio 2, where every
    /// block started at 55 or 56 minutes past and took ten to eleven minutes, and other talk at most 75 seconds.
    static func of(lasted: Double, minuteOfHour: Double) -> TalkKind {
        let aroundTheHour = minuteOfHour >= Limits.hourBlockStart || minuteOfHour < Limits.hourBlockEnd
        return aroundTheHour || lasted >= Limits.longestPresenter ? .adsAndNews : .presenter
    }
}

/// Decides when the radio goes quiet and when it comes back.
public struct SwitchRules {
    private var content = Content.unknown
    private var since = 0.0
    private var chosenByPerson = false

    public init() {}

    /// Returns the loudness to change to, or nil to leave it. `time` is in seconds and only moves forward.
    public mutating func advice(
        content: Content, now loudness: Loudness, quietFor kinds: Set<TalkKind>, talkSeconds: Int, time: Double,
        minuteOfHour: Double
    ) -> Loudness? {
        if content != self.content {
            self.content = content
            since = time
            chosenByPerson = false
        }
        guard !chosenByPerson else { return nil }
        let lasted = time - since
        let wanted: Loudness
        switch content {
        case .talk where lasted >= Double(talkSeconds):
            wanted = kinds.contains(.of(lasted: lasted, minuteOfHour: minuteOfHour)) ? .quiet : .full
        case .music where lasted >= Limits.musicBeforeLouder:
            wanted = .full
        default:
            return nil
        }
        return wanted == loudness ? nil : wanted
    }

    /// Call when a person changed the loudness. That stays until the radio goes from talk to music or back.
    public mutating func personChose() {
        chosenByPerson = true
    }
}

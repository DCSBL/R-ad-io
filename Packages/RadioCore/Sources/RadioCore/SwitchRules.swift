/// What a person hears.
public enum Source: String, Sendable {
    case radio
    /// The radio, turned down or silent while it talks.
    case quiet
    case playlist
}

/// What happens when the radio talks.
public enum TalkAction: String, CaseIterable, Sendable {
    case lower, mute, playlist
}

/// Decides when it is time to change what is playing.
public struct SwitchRules {
    public enum Advice: String, Sendable {
        case leaveRadio, returnToRadio
    }

    private var content = Content.unknown
    private var since = 0.0
    private var done = false

    public init() {}

    /// Gives advice once per stretch of talk or music. `time` is in seconds and only moves forward.
    public mutating func advice(content: Content, playing: Source, talkSeconds: Int, time: Double) -> Advice? {
        if content != self.content {
            self.content = content
            since = time
            done = false
        }
        guard !done else { return nil }
        let lasted = time - since
        switch (playing, content) {
        case (.radio, .talk) where lasted >= Double(talkSeconds):
            done = true
            return .leaveRadio
        case (.quiet, .music) where lasted >= Limits.musicBeforeLouder,
             (.playlist, .music) where lasted >= Limits.musicBeforeReturn:
            done = true
            return .returnToRadio
        default:
            return nil
        }
    }

    /// Call when the source changed. What a person chose then stays until the radio goes from talk to music or back.
    public mutating func sourceChanged() {
        done = true
    }
}

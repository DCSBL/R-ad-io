/// What a person hears.
public enum Source: String, Sendable {
    case radio, playlist
}

/// Decides when it is time to change what is playing.
public struct SwitchRules {
    private var content = Content.unknown
    private var since = 0.0
    private var advised = false

    public init() {}

    /// Returns the source to change to, once per stretch of talk or music. `time` is in seconds and only moves forward.
    public mutating func advice(content: Content, playing: Source, talkSeconds: Int, time: Double) -> Source? {
        if content != self.content {
            self.content = content
            since = time
            advised = false
        }
        guard !advised else { return nil }
        let lasted = time - since
        switch (playing, content) {
        case (.radio, .talk) where lasted >= Double(talkSeconds):
            advised = true
            return .playlist
        case (.playlist, .music) where lasted >= Limits.musicBeforeReturn:
            advised = true
            return .radio
        default:
            return nil
        }
    }

    /// Call when a person changes the source, so the current stretch counts from now.
    public mutating func sourceChanged(time: Double) {
        since = time
        advised = false
    }
}

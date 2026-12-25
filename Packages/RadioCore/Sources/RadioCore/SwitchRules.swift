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

/// Decides when the radio goes quiet and when it comes back.
public struct SwitchRules {
    private var content = Content.unknown
    private var since = 0.0
    private var chosenByPerson = false

    public init() {}

    /// Returns the loudness to change to, or nil to leave it. `time` is in seconds and only moves forward.
    public mutating func advice(
        content: Content, now loudness: Loudness, talkSeconds: Int, time: Double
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
            wanted = .quiet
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

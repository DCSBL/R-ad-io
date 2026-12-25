/// Every threshold and cap, in one place so they can be read and changed together.
public enum Limits {
    /// Scores averaged for one judgement: 24 scores of 0.34 s is about 8 seconds.
    public static let scoresPerJudgement = 24
    /// Above this average it counts as talk. Low, because talk over a music bed scores far below plain talk.
    public static let talkAbove: Float = 0.4
    /// Below this average it counts as music again. The gap keeps it from flipping back and forth.
    public static let musicBelow: Float = 0.2
    /// When the network keeps saying something else than the title for this long, the title is wrong or stuck.
    /// Longer than a jingle in a block of ads.
    public static let networkOverrulesTitle: Double = 15
    /// Music has to last this long before the radio comes back, so a jingle in an ad block does not count.
    public static let musicBeforeReturn: Double = 12
    /// Shorter when the radio is only turned down, because coming back too early costs little there.
    public static let musicBeforeLouder: Double = 3
    /// Choices for "Wissel na", in seconds of talk.
    public static let talkChoices = [5, 10, 20, 45]
    public static let defaultTalkSeconds = 10
    public static let stationNameLength = 60
    public static let logLines = 500
}

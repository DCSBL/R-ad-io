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
    /// Music has to last this long before the radio comes back. Short, because coming back too early costs little.
    public static let musicBeforeLouder: Double = 3
    /// Minutes past the hour between which talk counts as ads and news.
    public static let hourBlockStart: Double = 54
    public static let hourBlockEnd: Double = 7
    /// Talk that lasts longer than this many seconds counts as ads and news at any time.
    public static let longestPresenter: Double = 90
    /// Choices for "Na", in seconds of talk.
    public static let talkChoices = [5, 10, 20, 45]
    public static let defaultTalkSeconds = 10
    public static let stationNameLength = 60
    public static let logLines = 500
}

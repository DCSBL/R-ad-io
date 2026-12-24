/// What the radio is sending.
public enum Content: String, Sendable {
    case unknown, music, talk
}

/// Smooths the scores of the network into music or talk.
public struct TalkMeter {
    private var scores: [Float] = []
    public private(set) var content = Content.unknown

    public init() {}

    /// The average chance of talk over the last seconds, 0 to 1.
    public var average: Float {
        scores.isEmpty ? 0 : scores.reduce(0, +) / Float(scores.count)
    }

    /// Adds the chance of talk in one patch. Stays unknown until there are enough scores for a judgement.
    public mutating func add(_ score: Float) {
        scores.append(score)
        if scores.count > Limits.scoresPerJudgement { scores.removeFirst() }
        guard scores.count == Limits.scoresPerJudgement else { return }
        if average > Limits.talkAbove {
            content = .talk
        } else if average < Limits.musicBelow || content == .unknown {
            content = .music
        }
    }
}

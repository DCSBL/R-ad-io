import Foundation
import Observation
import RadioCore

/// The one place that changes what is playing. Screens read it and call its functions.
@MainActor @Observable
final class Mixer {
    /// How loud the radio is, nil when it is stopped.
    private(set) var playing: Loudness?
    private(set) var isConnecting = false
    private(set) var content = Content.unknown
    private(set) var talkAverage: Float = 0
    /// What the station says it plays, nil when it says nothing or only its own name.
    private(set) var track: Track?
    /// A translation key for what went wrong, nil when all is well.
    private(set) var problem: String?
    private(set) var stations: [Station]
    private(set) var station: Station

    var talkAction: TalkAction {
        didSet {
            UserDefaults.standard.set(talkAction.rawValue, forKey: Keys.talkAction)
            if playing == .quiet { radio.quieten(talkAction) }
        }
    }

    var talkSeconds: Int {
        didSet { UserDefaults.standard.set(talkSeconds, forKey: Keys.talkSeconds) }
    }

    let log = DetectionLog()

    @ObservationIgnored private let radio = RadioPlayer()
    @ObservationIgnored private var classifier: TalkClassifier?
    @ObservationIgnored private var contentJudge = ContentJudge()
    @ObservationIgnored private var rules = SwitchRules()
    @ObservationIgnored private var resumeAfterInterruption = false

    private enum Keys {
        static let ownStations = "ownStations"
        static let station = "station"
        static let talkAction = "talkAction"
        static let talkSeconds = "talkSeconds"
    }

    init() {
        let own: [Station] = Self.load(Keys.ownStations) ?? []
        let all = own.filter { mine in !Station.builtIn.contains { $0.url == mine.url } } + Station.builtIn
        let saved: Station? = Self.load(Keys.station)
        stations = all
        station = all.first { $0.url == saved?.url } ?? Station.builtIn[0]
        talkAction = UserDefaults.standard.string(forKey: Keys.talkAction).flatMap { TalkAction(rawValue: $0) } ?? .lower
        let seconds = UserDefaults.standard.integer(forKey: Keys.talkSeconds)
        talkSeconds = Limits.talkChoices.contains(seconds) ? seconds : Limits.defaultTalkSeconds

        radio.onEvent = { [weak self] in self?.handle($0) }
        do {
            let classifier = try TalkClassifier { [weak self] result in
                Task { @MainActor [weak self] in self?.judge(result) }
            }
            self.classifier = classifier
            radio.onAudio = { classifier.analyse($0) }
        } catch {
            problem = "problem.detection"
            log.add("model: \(error.localizedDescription)")
        }
    }

    // MARK: What a person can do

    func choose(_ station: Station) {
        self.station = station
        Self.save(station, Keys.station)
        if playing != nil { play() }
    }

    func add(_ station: Station) {
        guard !stations.contains(where: { $0.url == station.url }) else { return choose(station) }
        stations.insert(station, at: 0)
        saveOwnStations()
        choose(station)
    }

    func canRemove(_ station: Station) -> Bool {
        !Station.builtIn.contains(station)
    }

    func remove(_ station: Station) {
        guard canRemove(station) else { return }
        stations.removeAll { $0 == station }
        saveOwnStations()
        if self.station == station { choose(Station.builtIn[0]) }
    }

    /// Starts the chosen station from the beginning.
    func play() {
        problem = nil
        track = nil
        contentJudge = ContentJudge()
        rules = SwitchRules()
        content = .unknown
        talkAverage = 0
        classifier?.reset()
        do {
            isConnecting = true
            try radio.play(station)
            playing = .full
            log.add("play")
        } catch {
            stop()
            problem = "problem.audio"
            log.add("audio: \(error.localizedDescription)")
        }
    }

    /// Turns the radio down or silent, or back up. What a person chooses goes before the detection.
    func change(to loudness: Loudness) {
        guard playing != nil else { return }
        apply(loudness)
        rules.personChose()
    }

    func stop() {
        radio.stop()
        playing = nil
        isConnecting = false
        content = .unknown
        talkAverage = 0
        track = nil
        log.add("stop")
    }

    // MARK: What the radio tells

    private func handle(_ event: RadioPlayer.Event) {
        switch event {
        case .started:
            isConnecting = false
            problem = nil
            log.add("connected")
        case .title(let title):
            if case .song(let song) = title { track = song } else { track = nil }
            contentJudge.add(title, of: station)
            log.add("track: \(track.map { "\($0.artist) - \($0.title)" } ?? "\(title)")")
        case .lost(let reason):
            guard playing != nil else { return }
            isConnecting = true
            problem = "problem.connection"
            log.add("lost: \(reason)")
        case .interrupted:
            resumeAfterInterruption = playing != nil
            if playing != nil { stop() }
        case .interruptionEnded(let shouldResume):
            if shouldResume, resumeAfterInterruption { play() }
            resumeAfterInterruption = false
        case .outputChanged:
            isConnecting = true
            log.add("other speaker")
        case .outputGone, .stopPressed:
            if playing != nil { stop() }
        case .playPressed:
            if playing == nil { play() }
        }
    }

    private func judge(_ result: Result<Float, any Error>) {
        guard let playing, !isConnecting else { return }
        switch result {
        case .failure(let error):
            log.countFailure(error)
        case .success(let score):
            log.countScore()
            let before = content
            contentJudge.add(score)
            content = contentJudge.content
            talkAverage = contentJudge.average
            if before != content { log.add("\(content.rawValue) \(String(format: "%.2f", talkAverage))") }
            if let advice = rules.advice(content: content, now: playing, talkSeconds: talkSeconds, time: now) {
                apply(advice)
            }
        }
    }

    private func apply(_ loudness: Loudness) {
        if loudness == .quiet { radio.quieten(talkAction) } else { radio.louder() }
        playing = loudness
        log.add(loudness == .quiet ? talkAction.rawValue : "louder")
    }

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    // MARK: Keeping choices

    private func saveOwnStations() {
        Self.save(stations.filter(canRemove), Keys.ownStations)
    }

    private static func save(_ value: some Encodable, _ key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func load<Value: Decodable>(_ key: String) -> Value? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }
}

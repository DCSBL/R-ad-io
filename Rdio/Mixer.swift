import Foundation
import Observation
import RadioCore
import UIKit

/// The one place that changes what is playing. Screens read it and call its functions.
@MainActor @Observable
final class Mixer {
    /// The source a person hears, nil when everything is stopped.
    private(set) var playing: Source?
    private(set) var isConnecting = false
    private(set) var content = Content.unknown
    private(set) var talkAverage: Float = 0
    /// What the station says it plays, nil when it says nothing or only its own name.
    private(set) var track: Track?
    /// A translation key for what went wrong, nil when all is well.
    private(set) var problem: String?
    private(set) var stations: [Station]
    private(set) var station: Station
    private(set) var playlist: ChosenPlaylist?

    var talkAction: TalkAction {
        didSet {
            UserDefaults.standard.set(talkAction.rawValue, forKey: Keys.talkAction)
            if playing == .quiet { playRadio() }
        }
    }

    var talkSeconds: Int {
        didSet { UserDefaults.standard.set(talkSeconds, forKey: Keys.talkSeconds) }
    }

    /// Experiment, off by default. Apple's guideline 4.5.2 wants a person to start Apple Music,
    /// so this has to go before the app is offered to anyone outside the team.
    var switchesByItself: Bool {
        didSet { UserDefaults.standard.set(switchesByItself, forKey: Keys.switchesByItself) }
    }

    /// Experiment for personal use, off by default. Spotify does not allow mixing with another stream (policy III.5).
    var usesSpotify: Bool {
        didSet {
            UserDefaults.standard.set(usesSpotify, forKey: Keys.usesSpotify)
            if !usesSpotify { dropSpotifyPlaylist() }
        }
    }

    let log = DetectionLog()
    let spotify = SpotifyAccount()

    @ObservationIgnored private let radio = RadioPlayer()
    @ObservationIgnored private let appleMusic = AppleMusicPlayer()
    @ObservationIgnored private let spotifyPlayer: SpotifyPlayer
    @ObservationIgnored private let notifier = TalkNotifier()
    @ObservationIgnored private var classifier: TalkClassifier?
    @ObservationIgnored private var contentJudge = ContentJudge()
    @ObservationIgnored private var rules = SwitchRules()
    @ObservationIgnored private var resumeAfterInterruption: Source?
    /// The playlist start that is under way. Gone when a person does something else in the meantime.
    @ObservationIgnored private var start: UUID?

    private enum Keys {
        static let ownStations = "ownStations"
        static let station = "station"
        static let playlist = "playlist"
        static let talkAction = "talkAction"
        static let talkSeconds = "talkSeconds"
        static let switchesByItself = "switchesByItself"
        static let usesSpotify = "usesSpotify"
    }

    init() {
        spotifyPlayer = SpotifyPlayer(account: spotify)
        usesSpotify = UserDefaults.standard.bool(forKey: Keys.usesSpotify)
        let own: [Station] = Self.load(Keys.ownStations) ?? []
        let all = own.filter { mine in !Station.builtIn.contains { $0.url == mine.url } } + Station.builtIn
        let saved: Station? = Self.load(Keys.station)
        stations = all
        station = all.first { $0.url == saved?.url } ?? Station.builtIn[0]
        let chosen: ChosenPlaylist? = Self.load(Keys.playlist)
        playlist = chosen
        // Turning down works without any music service, so that is the start.
        talkAction = UserDefaults.standard.string(forKey: Keys.talkAction).flatMap { TalkAction(rawValue: $0) }
            ?? (chosen == nil ? .lower : .playlist)
        let seconds = UserDefaults.standard.integer(forKey: Keys.talkSeconds)
        talkSeconds = Limits.talkChoices.contains(seconds) ? seconds : Limits.defaultTalkSeconds
        switchesByItself = UserDefaults.standard.bool(forKey: Keys.switchesByItself)

        radio.onEvent = { [weak self] in self?.handle($0) }
        notifier.onAccept = { [weak self] in await self?.playPlaylist() }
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
        if playing != nil { playRadio(reconnect: true) }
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

    func choose(_ playlist: ChosenPlaylist) async {
        leavePlaylist()
        self.playlist = playlist
        Self.save(playlist, Keys.playlist)
        await notifier.askPermission()
    }

    func playRadio(reconnect: Bool = false) {
        problem = nil
        start = nil
        if playing == .playlist { pauseMusic() }
        do {
            if playing == nil || reconnect {
                track = nil
                startJudging()
                isConnecting = true
                try radio.play(station)
            } else if playing == .quiet {
                radio.louder()
            } else {
                try radio.setAudible(true)
            }
            playing = .radio
            notifier.withdraw()
            rules.sourceChanged()
            log.add("radio")
        } catch {
            fail("problem.audio", error)
        }
    }

    /// Turns the radio down or silent until there is music again.
    func quieten() {
        guard playing == .radio, start == nil, talkAction != .playlist else { return }
        radio.quieten(talkAction)
        playing = .quiet
        rules.sourceChanged()
        log.add(talkAction.rawValue)
    }

    func playPlaylist() async {
        guard playing == .radio, start == nil, let playlist else { return }
        let mine = UUID()
        start = mine
        defer { if start == mine { start = nil } }
        problem = nil
        notifier.withdraw()
        do {
            // Quiet and mixable first, otherwise the music app would end our stream and with it the detection.
            try radio.setAudible(false)
            let player = player(for: playlist.service)
            do {
                try await player.play(playlist)
            } catch MusicProblem.spotifyAsleep {
                try await wakeSpotify(for: playlist, mine)
            }
            // Someone may have stopped while the music was starting.
            guard start == mine else { return await player.pause() }
            playing = .playlist
            rules.sourceChanged()
            log.add("playlist")
        } catch {
            guard start == mine else { return }
            try? radio.setAudible(true)
            problem = explanation(error, playlist.service)
            log.add("music: \(error.localizedDescription)")
        }
    }

    func stop() {
        start = nil
        if playing == .playlist { pauseMusic() }
        radio.stop()
        notifier.withdraw()
        playing = nil
        isConnecting = false
        content = .unknown
        talkAverage = 0
        track = nil
        log.add("stop")
    }

    func playlists(of service: MusicService) async throws -> [ChosenPlaylist] {
        try await player(for: service).playlists()
    }

    func disconnectSpotify() {
        dropSpotifyPlaylist()
        spotify.disconnect()
    }

    // MARK: Music

    /// Spotify only takes commands while its app is awake, and iOS lets nothing but opening it wake it. So this opens
    /// Spotify at the playlist and presses play from here as soon as it answers. Not possible from the background.
    private func wakeSpotify(for playlist: ChosenPlaylist, _ mine: UUID) async throws {
        for _ in 0..<10 where UIApplication.shared.applicationState == .inactive {
            try await Task.sleep(for: .milliseconds(200))
        }
        guard UIApplication.shared.applicationState == .active, let url = URL(string: playlist.id),
              await UIApplication.shared.open(url) else { throw MusicProblem.spotifyAsleep }
        log.add("open Spotify")
        for _ in 0..<10 {
            try await Task.sleep(for: .seconds(1.5))
            guard start == mine else { return }
            do {
                return try await spotifyPlayer.play(playlist)
            } catch MusicProblem.spotifyAsleep {
                continue
            }
        }
        throw MusicProblem.spotifyAsleep
    }

    private func player(for service: MusicService) -> any PlaylistPlayer {
        switch service {
        case .appleMusic: appleMusic
        case .spotify: spotifyPlayer
        }
    }

    private func pauseMusic() {
        guard let playlist else { return }
        let player = player(for: playlist.service)
        Task { await player.pause() }
    }

    /// Back to the radio before the playlist changes, otherwise the old one has nobody left to pause it.
    private func leavePlaylist() {
        if playing == .playlist || start != nil { playRadio() }
    }

    private func dropSpotifyPlaylist() {
        guard playlist?.service == .spotify else { return }
        leavePlaylist()
        playlist = nil
        UserDefaults.standard.removeObject(forKey: Keys.playlist)
    }

    private func explanation(_ error: any Error, _ service: MusicService) -> String {
        switch (error as? MusicProblem, service) {
        case (.playlistGone, _): "problem.playlistGone"
        case (.spotifyAsleep, _): "problem.spotifyAsleep"
        case (.spotifyRefuses, _): "problem.spotifyRefuses"
        case (.denied, .spotify): "problem.spotifyDenied"
        case (_, .spotify): "problem.spotify"
        case (_, .appleMusic): "problem.music"
        }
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
            resumeAfterInterruption = playing
            if playing != nil { stop() }
        case .interruptionEnded(let shouldResume):
            // Only back to the radio: the playlist is started by a person.
            if shouldResume, let before = resumeAfterInterruption, before != .playlist { playRadio() }
            resumeAfterInterruption = nil
        case .outputGone, .stopPressed:
            if playing != nil { stop() }
        case .playPressed:
            if playing == nil { playRadio() }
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
            if content == .music { notifier.withdraw() }
            if before != content { log.add("\(content.rawValue) \(String(format: "%.2f", talkAverage))") }
            let advice = rules.advice(content: content, playing: playing, talkSeconds: talkSeconds, time: now)
            if let advice { follow(advice) }
        }
    }

    private func follow(_ advice: SwitchRules.Advice) {
        log.add("advice: \(advice.rawValue)")
        switch advice {
        case .returnToRadio:
            playRadio()
        case .leaveRadio:
            guard talkAction == .playlist else { return quieten() }
            guard let playlist else { return }
            if switchesByItself {
                Task { await playPlaylist() }
            } else {
                notifier.offer(playlist, station: station.name)
            }
        }
    }

    private func startJudging() {
        classifier?.reset()
        contentJudge = ContentJudge()
        rules = SwitchRules()
        content = .unknown
        talkAverage = 0
    }

    private func fail(_ key: String, _ error: any Error) {
        stop()
        problem = key
        log.add("\(key): \(error.localizedDescription)")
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

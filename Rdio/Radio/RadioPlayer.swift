import AudioStreaming
import AVFoundation
import MediaPlayer
import RadioCore

/// Plays one live stream and passes its sound on for judging. Also owns the audio session and the lock screen controls.
@MainActor
final class RadioPlayer {
    enum Event {
        case started
        case title(StreamTitle)
        case lost(String)
        case interrupted
        case interruptionEnded(shouldResume: Bool)
        /// Another speaker, such as AirPlay. The stream starts again by itself.
        case outputChanged
        case outputGone
        case playPressed
        case stopPressed
    }

    var onEvent: (Event) -> Void = { _ in }

    /// Gets every piece of sound, on an audio thread.
    var onAudio: ((AVAudioPCMBuffer) -> Void)? {
        didSet {
            player.frameFiltering.remove(entry: "talk")
            guard let onAudio else { return }
            player.frameFiltering.add(entry: FilterEntry(name: "talk") { buffer, _ in onAudio(buffer) })
        }
    }

    /// About 66 dB down: inaudible, while the detection still gets sound. At 0 it would get silence.
    private static let inaudible: Float = 0.0005

    /// Loud enough to know what it is about, soft enough to talk over.
    private static let soft: Float = 0.12

    private let player = AudioPlayer()
    private let session = AVAudioSession.sharedInstance()
    private var station: Station?
    private var retry: Task<Void, Never>?
    private var fade: Task<Void, Never>?
    private var restart: Task<Void, Never>?
    private var track: Track?

    init() {
        player.delegate = self
        // Long-form audio has its own AirPlay speaker, apart from the sounds of other apps. Set before the first play,
        // so the AirPlay button already chooses for the radio.
        try? session.setCategory(.playback, mode: .default, policy: .longFormAudio)
        observeSession()
        addRemoteCommands()
    }

    func play(_ station: Station) throws {
        self.station = station
        track = nil
        try session.setActive(true)
        fade?.cancel()
        player.volume = 1
        updateNowPlaying()
        connect()
    }

    func stop() {
        station = nil
        retry?.cancel()
        retry = nil
        fade?.cancel()
        restart?.cancel()
        player.stop()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Turns the radio down or silent.
    func quieten(_ action: TalkAction) {
        fade(to: action == .lower ? Self.soft : Self.inaudible)
    }

    func louder() {
        fade(to: 1)
    }

    /// Half a second, because a jump in volume startles.
    private func fade(to volume: Float) {
        fade?.cancel()
        let from = player.volume
        fade = Task { [weak self] in
            for step in 1...10 {
                self?.player.volume = from + (volume - from) * Float(step) / 10
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled else { return }
            }
        }
    }

    private func connect() {
        guard let station else { return }
        retry?.cancel()
        retry = nil
        player.play(url: station.url)
    }

    private func reconnect(_ reason: String) {
        guard station != nil, retry == nil else { return }
        onEvent(.lost(reason))
        retry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.connect()
        }
    }

    /// iOS stops the engine when the speaker changes, and the library does not start it again.
    private func outputChanged(_ engine: AVAudioEngine?) {
        guard station != nil else { return }
        restart?.cancel()
        restart = Task { [weak self] in
            // Changing to AirPlay gives several of these in a row.
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, let self, self.station != nil, engine?.isRunning != true else { return }
            self.onEvent(.outputChanged)
            self.connect()
        }
    }

    private func updateNowPlaying() {
        guard let station else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: station.name,
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
        if let track {
            info[MPMediaItemPropertyTitle] = track.title
            info[MPMediaItemPropertyArtist] = track.artist
            info[MPMediaItemPropertyAlbumTitle] = station.name
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func observeSession() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap { AVAudioSession.InterruptionType(rawValue: $0) }
            let options = AVAudioSession.InterruptionOptions(
                rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            )
            MainActor.assumeIsolated {
                switch type {
                case .began: self?.onEvent(.interrupted)
                case .ended: self?.onEvent(.interruptionEnded(shouldResume: options.contains(.shouldResume)))
                default: break
                }
            }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                .flatMap { AVAudioSession.RouteChangeReason(rawValue: $0) }
            guard reason == .oldDeviceUnavailable else { return }
            MainActor.assumeIsolated { self?.onEvent(.outputGone) }
        }
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] note in
            let engine = note.object as? AVAudioEngine
            MainActor.assumeIsolated { self?.outputChanged(engine) }
        }
    }

    private func addRemoteCommands() {
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.onEvent(.playPressed) }
            return .success
        }
        for command in [commands.pauseCommand, commands.stopCommand] {
            command.addTarget { [weak self] _ in
                Task { @MainActor [weak self] in self?.onEvent(.stopPressed) }
                return .success
            }
        }
    }
}

extension RadioPlayer: AudioPlayerDelegate {
    nonisolated func audioPlayerStateChanged(
        player: AudioPlayer, with newState: AudioPlayerState, previous: AudioPlayerState
    ) {
        guard newState == .playing else { return }
        Task { @MainActor in
            if station != nil { onEvent(.started) }
        }
    }

    nonisolated func audioPlayerDidReadMetadata(player: AudioPlayer, metadata: [String: String]) {
        guard let title = metadata["StreamTitle"] else { return }
        Task { @MainActor in
            guard let station else { return }
            let title = StreamTitle(title, station: station)
            if case .song(let song) = title { track = song } else { track = nil }
            updateNowPlaying()
            onEvent(.title(title))
        }
    }

    nonisolated func audioPlayerUnexpectedError(player: AudioPlayer, error: AudioPlayerError) {
        let reason = error.localizedDescription
        Task { @MainActor in reconnect(reason) }
    }

    nonisolated func audioPlayerDidFinishPlaying(
        player: AudioPlayer, entryId: AudioEntryId, stopReason: AudioPlayerStopReason, progress: Double, duration: Double
    ) {
        // A live stream has no end, so an end is a lost connection.
        guard stopReason == .eof else { return }
        Task { @MainActor in reconnect("end of stream") }
    }

    nonisolated func audioPlayerDidStartPlaying(player: AudioPlayer, with entryId: AudioEntryId) {}
    nonisolated func audioPlayerDidFinishBuffering(player: AudioPlayer, with entryId: AudioEntryId) {}
    nonisolated func audioPlayerDidCancel(player: AudioPlayer, queuedItems: [AudioEntryId]) {}
}

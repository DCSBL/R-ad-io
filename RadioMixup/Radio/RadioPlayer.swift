import AudioStreaming
import AVFoundation
import MediaPlayer
import RadioCore

/// Plays one live stream and passes its sound on for judging. Also owns the audio session and the lock screen controls.
@MainActor
final class RadioPlayer {
    enum Event {
        case started
        case title(String)
        case lost(String)
        case interrupted
        case interruptionEnded(shouldResume: Bool)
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

    /// About 66 dB down: inaudible under music, while the detection still gets sound. At 0 it would get silence.
    private static let inaudible: Float = 0.0005

    private let player = AudioPlayer()
    private let session = AVAudioSession.sharedInstance()
    private var station: Station?
    private var retry: Task<Void, Never>?

    init() {
        player.delegate = self
        observeSession()
        addRemoteCommands()
    }

    func play(_ station: Station) throws {
        self.station = station
        try setAudible(true)
        connect()
    }

    func stop() {
        station = nil
        retry?.cancel()
        retry = nil
        player.stop()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Makes the radio audible, or keeps it running unheard so the detection knows when the music is back.
    func setAudible(_ audible: Bool) throws {
        if audible {
            do {
                try session.setCategory(.playback)
                try session.setActive(true)
            } catch {
                // In the background iOS can refuse to take over from another app. Next to it is still allowed.
                try session.setCategory(.playback, options: .mixWithOthers)
                try session.setActive(true)
            }
        } else {
            try session.setCategory(.playback, options: .mixWithOthers)
            try session.setActive(true)
        }
        player.volume = audible ? 1 : Self.inaudible
        updateNowPlaying(title: nil)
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

    private func updateNowPlaying(title: String?) {
        guard let station else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: station.name,
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
        if let title, !title.isEmpty { info[MPMediaItemPropertyArtist] = title }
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
            updateNowPlaying(title: title)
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

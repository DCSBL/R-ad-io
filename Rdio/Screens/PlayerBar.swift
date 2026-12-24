import RadioCore
import SwiftUI

/// What is playing now, with play or stop and the change to the other source.
struct PlayerBar: View {
    @Environment(Mixer.self) private var mixer
    let choosePlaylist: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: name).font(.headline).lineLimit(1)
                        Text(status).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    playOrStop
                }
                .padding(.leading, 20)
                .padding([.vertical, .trailing], 12)
                .glassEffect(in: .rect(cornerRadius: 28))
                if mixer.playing != nil { change }
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .animation(.default, value: mixer.playing)
        .sensoryFeedback(.selection, trigger: mixer.playing)
    }

    private var playOrStop: some View {
        Button {
            if mixer.playing == nil { mixer.playRadio() } else { mixer.stop() }
        } label: {
            Label(
                mixer.playing == nil ? "radio.play" : "radio.stop",
                systemImage: mixer.playing == nil ? "play.fill" : "stop.fill"
            )
            .labelStyle(.iconOnly)
            .font(.title2)
            .frame(width: 32, height: 32)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.circle)
    }

    private var change: some View {
        Button {
            if mixer.playing != .radio {
                mixer.playRadio()
            } else if mixer.talkAction != .playlist {
                mixer.quieten()
            } else if mixer.playlist == nil {
                choosePlaylist()
            } else {
                Task { await mixer.playPlaylist() }
            }
        } label: {
            Text(changeTitle).lineLimit(1).frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
    }

    private var changeTitle: LocalizedStringKey {
        switch (mixer.playing, mixer.talkAction) {
        case (.playlist, _): return "radio.back \(mixer.station.name)"
        case (.quiet, _): return "radio.louder"
        case (_, .lower): return "radio.lower"
        case (_, .mute): return "radio.mute"
        case (_, .playlist): break
        }
        guard let playlist = mixer.playlist else { return "playlist.choose" }
        return "playlist.play \(playlist.name)"
    }

    private var name: String {
        mixer.playing == .playlist ? mixer.playlist?.name ?? "" : mixer.station.name
    }

    private var status: LocalizedStringKey {
        if let problem = mixer.problem { return LocalizedStringKey(problem) }
        guard let playing = mixer.playing else { return "status.stopped" }
        if mixer.isConnecting { return "status.connecting" }
        switch (playing, mixer.content) {
        case (.playlist, .music): return "status.musicOnRadio"
        case (.playlist, _): return "status.talkOnRadio"
        case (.quiet, _): return mixer.talkAction == .mute ? "status.muted" : "status.lowered"
        case (.radio, .talk): return "status.talk"
        case (.radio, let content):
            if let track = mixer.track { return "status.track \(track.artist) \(track.title)" }
            return content == .music ? "status.music" : "status.listening"
        }
    }
}

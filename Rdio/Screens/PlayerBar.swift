import RadioCore
import SwiftUI

/// What is playing now, with AirPlay, play or stop, and a button to turn it down or back up.
struct PlayerBar: View {
    @Environment(Mixer.self) private var mixer

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: mixer.station.name).font(.headline).lineLimit(1)
                        Text(status).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    AirPlayButton().frame(width: 44, height: 44).accessibilityIdentifier("airplay")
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
            if mixer.playing == nil { mixer.play() } else { mixer.stop() }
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
            mixer.change(to: mixer.playing == .quiet ? .full : .quiet)
        } label: {
            Text(changeTitle).lineLimit(1).frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
    }

    private var changeTitle: LocalizedStringKey {
        if mixer.playing == .quiet { return "radio.louder" }
        return mixer.talkAction == .lower ? "radio.lower" : "radio.mute"
    }

    private var status: LocalizedStringKey {
        if let problem = mixer.problem { return LocalizedStringKey(problem) }
        guard let playing = mixer.playing else { return "status.stopped" }
        if mixer.isConnecting { return "status.connecting" }
        if playing == .quiet { return mixer.talkAction == .mute ? "status.muted" : "status.lowered" }
        if mixer.content == .talk { return "status.talk" }
        if let track = mixer.track { return "status.track \(track.artist) \(track.title)" }
        return mixer.content == .music ? "status.music" : "status.listening"
    }
}

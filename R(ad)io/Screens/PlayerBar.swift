import RadioCore
import SwiftUI

/// The station, with a button to turn it down or back up, AirPlay, and play or stop.
struct PlayerBar: View {
    @Environment(Mixer.self) private var mixer

    var body: some View {
        HStack(spacing: 4) {
            Text(verbatim: mixer.station.name)
                .font(.headline)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if mixer.playing != nil { change }
            AirPlayButton().frame(width: 44, height: 44).accessibilityIdentifier("airplay")
            playOrStop.padding(.leading, 4)
        }
        .padding(.leading, 24)
        .padding([.vertical, .trailing], 8)
        .glassEffect(in: .capsule)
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
            .contentTransition(.symbolEffect(.replace))
            .frame(width: 36, height: 36)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.circle)
    }

    private var change: some View {
        Button {
            mixer.change(to: mixer.playing == .quiet ? .full : .quiet)
        } label: {
            Label(changeTitle, systemImage: changeSymbol)
                .labelStyle(.iconOnly)
                .font(.title3)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .tint(.primary)
    }

    private var changeTitle: LocalizedStringKey {
        if mixer.playing == .quiet { return "radio.louder" }
        return mixer.talkAction == .lower ? "radio.lower" : "radio.mute"
    }

    /// How loud the radio is now, as on the volume controls of iOS.
    private var changeSymbol: String {
        if mixer.playing == .full { return "speaker.wave.3.fill" }
        return mixer.talkAction == .lower ? "speaker.wave.1.fill" : "speaker.slash.fill"
    }
}

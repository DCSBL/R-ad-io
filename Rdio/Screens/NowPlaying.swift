import SwiftUI

/// The song in large type on a plane that is green while there is music. Everything that is not music stands in
/// brackets, as in the name of the app.
struct NowPlaying: View {
    @Environment(Mixer.self) private var mixer
    /// The same height for every text, so the stations below stay where they are. Grows with the text size.
    @ScaledMetric(relativeTo: .largeTitle) private var height = 140

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Spacer(minLength: 0)
            title.font(.largeTitle.weight(.heavy)).lineLimit(3).minimumScaleFactor(0.6)
            detail.font(.title3).lineLimit(2).opacity(0.8)
            if let problem = mixer.problem { Text(LocalizedStringKey(problem)).font(.footnote) }
        }
        .foregroundStyle(isMusic ? .white : .primary)
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .bottomLeading)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .listRowBackground(isMusic ? Color("Music") : Color(.secondarySystemGroupedBackground))
        .animation(.default, value: isMusic)
    }

    private var isMusic: Bool {
        mixer.playing == .full && !mixer.isConnecting && mixer.content != .talk
    }

    private var title: Text {
        if mixer.playing == nil { return Text("now.stopped") }
        if mixer.isConnecting { return Text("now.connecting") }
        if mixer.playing == .quiet { return Text(mixer.talkAction == .mute ? "now.muted" : "now.lowered") }
        if mixer.content == .talk { return Text("now.talk") }
        return Text(verbatim: mixer.track?.title ?? mixer.station.name)
    }

    private var detail: Text {
        if mixer.playing == nil { return Text("status.chooseStation") }
        if mixer.isConnecting { return Text(verbatim: mixer.station.name) }
        if mixer.playing == .quiet { return Text("status.untilMusic") }
        if mixer.content == .talk { return Text("status.talk") }
        if let track = mixer.track { return Text(verbatim: track.artist) }
        return Text(mixer.content == .music ? "status.music" : "status.listening")
    }
}

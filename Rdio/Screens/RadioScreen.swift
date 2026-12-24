import RadioCore
import SwiftUI

/// The whole app: stations, the playlist for talk, and a bar with what is playing.
struct RadioScreen: View {
    @Environment(Mixer.self) private var mixer
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case station, playlist, detection
        var id: Self { self }
    }

    var body: some View {
        @Bindable var mixer = mixer
        NavigationStack {
            List {
                Section {
                    Picker("talk.action", selection: $mixer.talkAction) {
                        Text("talk.action.lower").tag(TalkAction.lower)
                        Text("talk.action.mute").tag(TalkAction.mute)
                        Text("talk.action.playlist").tag(TalkAction.playlist)
                    }
                    if mixer.talkAction == .playlist { playlistRow }
                    Picker("talk.after", selection: $mixer.talkSeconds) {
                        ForEach(Limits.talkChoices, id: \.self) { Text("talk.seconds \($0)").tag($0) }
                    }
                } header: {
                    Text("talk.section")
                } footer: {
                    Text(mixer.talkAction == .playlist ? "talk.footer.playlist" : "talk.footer.quiet")
                }
                Section("stations.title") {
                    ForEach(mixer.stations) { station in
                        StationRow(station: station, isChosen: station == mixer.station) { mixer.choose(station) }
                            .swipeActions {
                                if mixer.canRemove(station) {
                                    Button("station.remove", systemImage: "trash", role: .destructive) {
                                        mixer.remove(station)
                                    }
                                }
                            }
                    }
                }
            }
            .navigationTitle("app.title")
            .toolbar {
                Button("detection.title", systemImage: "waveform") { sheet = .detection }
                Button("station.add", systemImage: "plus") { sheet = .station }
            }
            .safeAreaBar(edge: .bottom) { PlayerBar { sheet = .playlist } }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .station: AddStationScreen()
            case .playlist: PlaylistScreen()
            case .detection: DetectionScreen()
            }
        }
    }

    private var playlistRow: some View {
        Button { sheet = .playlist } label: {
            LabeledContent("playlist.label") {
                if let playlist = mixer.playlist {
                    Text(verbatim: playlist.name)
                } else {
                    Text("playlist.choose")
                }
            }
        }
        .tint(.primary)
    }
}

private struct StationRow: View {
    let station: Station
    let isChosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack {
                Text(verbatim: station.name)
                Spacer()
                if isChosen { Image(systemName: "checkmark").foregroundStyle(.tint) }
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

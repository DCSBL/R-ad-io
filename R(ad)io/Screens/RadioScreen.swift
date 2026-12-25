import RadioCore
import SwiftUI

/// The first screen: what is playing, the stations, and a bar to control it.
struct RadioScreen: View {
    @Environment(Mixer.self) private var mixer
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case station, settings
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            List {
                Section { NowPlaying() }
                Section("stations.title") {
                    ForEach(mixer.stations) { station in
                        StationRow(station: station, isChosen: station == mixer.station) {
                            mixer.choose(station)
                            if mixer.playing == nil { mixer.play() }
                        }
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
                Button("station.add", systemImage: "plus") { sheet = .station }
                Button("settings.title", systemImage: "gearshape") { sheet = .settings }
            }
            .safeAreaBar(edge: .bottom) { PlayerBar() }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .station: AddStationScreen()
            case .settings: SettingsScreen()
            }
        }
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
                if isChosen { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

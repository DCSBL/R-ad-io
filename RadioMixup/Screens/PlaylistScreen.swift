import SwiftUI

/// Picks a playlist from the Apple Music library.
struct PlaylistScreen: View {
    @Environment(Mixer.self) private var mixer
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var state = Loading.busy
    @State private var search = ""

    private enum Loading {
        case busy, denied, failed
        case loaded([ChosenPlaylist])
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("playlist.title")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                    }
                }
        }
        .task { await load() }
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .busy:
            ProgressView()
        case .denied:
            message("playlist.denied", button: "playlist.settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        case .failed:
            message("playlist.failed", button: "playlist.retry") { Task { await load() } }
        case .loaded(let playlists) where playlists.isEmpty:
            message("playlist.empty", button: "playlist.retry") { Task { await load() } }
        case .loaded(let playlists):
            List(playlists.filter { search.isEmpty || $0.name.localizedStandardContains(search) }) { playlist in
                Button {
                    dismiss()
                    Task { await mixer.choose(playlist) }
                } label: {
                    HStack {
                        Text(verbatim: playlist.name)
                        Spacer()
                        if playlist == mixer.playlist { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }
                    .contentShape(.rect)
                }
                .tint(.primary)
                .accessibilityAddTraits(playlist == mixer.playlist ? .isSelected : [])
            }
            .searchable(text: $search)
        }
    }

    private func message(
        _ text: LocalizedStringKey, button: LocalizedStringKey, action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 20) {
            Text(text).multilineTextAlignment(.center)
            Button(button, action: action).buttonStyle(.glassProminent).controlSize(.large)
        }
        .padding(32)
    }

    private func load() async {
        state = .busy
        do {
            state = .loaded(try await mixer.playlists())
        } catch is PlaylistPlayer.Denied {
            state = .denied
        } catch {
            state = .failed
        }
    }
}

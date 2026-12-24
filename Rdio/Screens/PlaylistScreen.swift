import SwiftUI

/// Picks a playlist from Apple Music, or from Spotify when that experiment is on.
struct PlaylistScreen: View {
    @Environment(Mixer.self) private var mixer
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var state = Loading.busy
    @State private var search = ""
    @State private var service = MusicService.appleMusic

    private enum Loading {
        case busy, denied, failed
        case loaded([ChosenPlaylist])
    }

    var body: some View {
        NavigationStack {
            Group {
                if service == .spotify, !mixer.spotify.isConnected { SpotifyConnectForm() } else { content }
            }
            .safeAreaBar(edge: .top) {
                if mixer.usesSpotify { servicePicker }
            }
            .navigationTitle("playlist.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
                if service == .spotify, mixer.spotify.isConnected {
                    ToolbarItem(placement: .primaryAction) {
                        Button("spotify.disconnect") { mixer.disconnectSpotify() }
                    }
                }
            }
        }
        .onAppear {
            if mixer.usesSpotify, let chosen = mixer.playlist { service = chosen.service }
        }
        .task(id: [service == .spotify, mixer.spotify.isConnected]) { await load() }
    }

    private var servicePicker: some View {
        Picker("playlist.service", selection: $service) {
            Text(verbatim: "Apple Music").tag(MusicService.appleMusic)
            Text(verbatim: "Spotify").tag(MusicService.spotify)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal)
        .padding(.bottom, 8)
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
            message(service == .spotify ? "playlist.failed.spotify" : "playlist.failed", button: "playlist.retry") {
                Task { await load() }
            }
        case .loaded(let playlists) where playlists.isEmpty:
            message(service == .spotify ? "playlist.empty.spotify" : "playlist.empty", button: "playlist.retry") {
                Task { await load() }
            }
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
        if service == .spotify, !mixer.spotify.isConnected { return }
        state = .busy
        do {
            state = .loaded(try await mixer.playlists(of: service))
        } catch {
            // Changed to the other service, which loads its own.
            guard !Task.isCancelled else { return }
            state = service == .appleMusic && error as? MusicProblem == .denied ? .denied : .failed
        }
    }
}

import AuthenticationServices
import RadioCore
import SwiftUI

/// Connects Spotify with a developer app of your own, step by step.
struct SpotifyConnectForm: View {
    @Environment(Mixer.self) private var mixer
    @Environment(\.webAuthenticationSession) private var signIn
    @State private var clientID = ""
    @State private var problem: LocalizedStringKey?
    @State private var isBusy = false
    @State private var copied = false

    var body: some View {
        Form {
            Section {
                Text("spotify.step.dashboard")
                Link("spotify.dashboard", destination: URL(string: "https://developer.spotify.com/dashboard")!)
            }
            Section {
                Text("spotify.step.create")
                Text("spotify.step.redirect")
                LabeledContent {
                    Button(copied ? "spotify.copied" : "spotify.copy") {
                        UIPasteboard.general.string = SpotifyLogin.redirect
                        copied = true
                    }
                } label: {
                    Text(verbatim: SpotifyLogin.redirect).font(.footnote.monospaced()).textSelection(.enabled)
                }
                Text("spotify.step.api")
            }
            Section {
                Text("spotify.step.clientID")
                TextField("spotify.clientID", text: $clientID)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.body.monospaced())
                Button("spotify.connect") { Task { await connect() } }.disabled(isBusy)
            } footer: {
                if let problem {
                    Text(problem).foregroundStyle(.red)
                } else {
                    Text("spotify.help")
                }
            }
        }
        .onAppear { clientID = mixer.spotify.clientID }
    }

    private func connect() async {
        problem = nil
        isBusy = true
        defer { isBusy = false }
        do {
            let login = SpotifyLogin(clientID: try SpotifyLogin.cleaned(clientID: clientID))
            let callback = try await signIn.authenticate(using: login.page, callbackURLScheme: SpotifyLogin.scheme)
            try await mixer.spotify.finish(login, callback: callback)
        } catch SpotifyLogin.Problem.notAClientID {
            problem = "spotify.problem.clientID"
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            // Closed by the person, so there is nothing to explain.
        } catch {
            problem = "spotify.problem.connect"
        }
    }
}

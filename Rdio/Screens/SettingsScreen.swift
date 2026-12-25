import RadioCore
import SwiftUI

/// What the radio does when there is no music. The technical side is one level deeper.
struct SettingsScreen: View {
    @Environment(Mixer.self) private var mixer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var mixer = mixer
        NavigationStack {
            List {
                Section {
                    Toggle("talk.ads", isOn: $mixer.quietForAdsAndNews)
                    Toggle("talk.presenter", isOn: $mixer.quietForPresenter)
                    Picker("talk.action", selection: $mixer.talkAction) {
                        Text("talk.action.lower").tag(TalkAction.lower)
                        Text("talk.action.mute").tag(TalkAction.mute)
                    }
                    Picker("talk.after", selection: $mixer.talkSeconds) {
                        ForEach(Limits.talkChoices, id: \.self) { Text("talk.seconds \($0)").tag($0) }
                    }
                } header: {
                    Text("talk.section")
                } footer: {
                    Text("talk.footer")
                }
                Section {
                    NavigationLink("debug.title") { DebugScreen() }
                }
            }
            .navigationTitle("settings.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}

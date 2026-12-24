import SwiftUI

/// The test screen: what the detection thinks and did, also while the phone was locked.
struct DetectionScreen: View {
    @Environment(Mixer.self) private var mixer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var mixer = mixer
        NavigationStack {
            List {
                Section {
                    LabeledContent("detection.talk") {
                        Text(Double(mixer.talkAverage), format: .percent.precision(.fractionLength(0))).monospacedDigit()
                    }
                    LabeledContent("detection.track") { Text(verbatim: mixer.track.map { "\($0.artist) - \($0.title)" } ?? "-") }
                }
                Section {
                    Toggle("detection.byItself", isOn: $mixer.switchesByItself)
                } footer: {
                    Text("detection.byItself.help")
                }
                Section {
                    Toggle("detection.spotify", isOn: $mixer.usesSpotify)
                } footer: {
                    Text("detection.spotify.help")
                }
                Section("detection.log") {
                    if mixer.log.lines.isEmpty { Text("detection.log.empty").foregroundStyle(.secondary) }
                    ForEach(Array(mixer.log.lines.enumerated().reversed()), id: \.offset) { _, line in
                        Text(verbatim: line).font(.footnote.monospaced())
                    }
                }
            }
            .navigationTitle("detection.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(item: mixer.log.text).disabled(mixer.log.lines.isEmpty)
                }
            }
        }
    }
}

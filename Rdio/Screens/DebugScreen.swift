import SwiftUI

/// For testing: what the detection thinks and did, also while the phone was locked.
struct DebugScreen: View {
    @Environment(Mixer.self) private var mixer

    var body: some View {
        List {
            Section {
                LabeledContent("debug.talk") {
                    Text(Double(mixer.talkAverage), format: .percent.precision(.fractionLength(0))).monospacedDigit()
                }
                LabeledContent("debug.track") {
                    Text(verbatim: mixer.track.map { "\($0.artist) - \($0.title)" } ?? "-")
                }
                LabeledContent("debug.address") { Text(verbatim: mixer.station.url.absoluteString) }
            }
            Section("debug.log") {
                if mixer.log.lines.isEmpty { Text("debug.log.empty").foregroundStyle(.secondary) }
                ForEach(Array(mixer.log.lines.enumerated().reversed()), id: \.offset) { _, line in
                    Text(verbatim: line).font(.footnote.monospaced())
                }
            }
        }
        .navigationTitle("debug.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ShareLink(item: mixer.log.text).disabled(mixer.log.lines.isEmpty)
        }
    }
}

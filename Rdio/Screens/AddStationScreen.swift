import RadioCore
import SwiftUI

/// Adds a station by the address of its stream.
struct AddStationScreen: View {
    @Environment(Mixer.self) private var mixer
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var address = ""
    @State private var problem: Station.Problem?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("station.name", text: $name)
                    TextField("station.address", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    if let problem {
                        Text(explanation(problem)).foregroundStyle(.red)
                    } else {
                        Text("station.help")
                    }
                }
            }
            .navigationTitle("station.add")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("station.save", action: save)
                }
            }
        }
    }

    private func save() {
        do {
            try mixer.add(Station.cleaned(name: name, address: address))
            dismiss()
        } catch {
            problem = error as? Station.Problem
        }
    }

    private func explanation(_ problem: Station.Problem) -> LocalizedStringKey {
        switch problem {
        case .noName: "station.problem.noName"
        case .nameTooLong: "station.problem.nameTooLong \(Limits.stationNameLength)"
        case .noAddress: "station.problem.noAddress"
        case .notSecure: "station.problem.notSecure"
        case .playlistFile: "station.problem.playlistFile"
        }
    }
}

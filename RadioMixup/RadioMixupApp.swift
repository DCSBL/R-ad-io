import SwiftUI

@main
struct RadioMixupApp: App {
    @State private var mixer = Mixer()

    var body: some Scene {
        WindowGroup {
            RadioScreen().environment(mixer)
        }
    }
}

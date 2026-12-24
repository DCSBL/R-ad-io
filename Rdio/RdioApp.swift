import SwiftUI

@main
struct RdioApp: App {
    @State private var mixer = Mixer()

    var body: some Scene {
        WindowGroup {
            RadioScreen().environment(mixer)
        }
    }
}

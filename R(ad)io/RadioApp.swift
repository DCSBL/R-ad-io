import SwiftUI

@main
struct RadioApp: App {
    @State private var mixer = Mixer()

    var body: some Scene {
        WindowGroup {
            RadioScreen().environment(mixer).preferredColorScheme(look)
        }
    }

    /// The UI tests ask for light or dark: changing it on the simulator does not reach the app.
    private var look: ColorScheme? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "testLook") {
        case "light": .light
        case "dark": .dark
        default: nil
        }
        #else
        nil
        #endif
    }
}

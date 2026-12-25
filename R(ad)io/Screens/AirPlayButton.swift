import AVKit
import SwiftUI

/// The button of iOS itself to send the radio to an AirPlay speaker.
struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = .label
        picker.activeTintColor = .tintColor
        return picker
    }

    func updateUIView(_ picker: AVRoutePickerView, context: Context) {}
}

import Foundation
import Observation
import RadioCore
import UIKit

/// Keeps what the detection did, on this phone and only until the app closes. Made for testing with a locked phone:
/// when judging stops in the background, the minutes with 0 scores show it.
@MainActor @Observable
final class DetectionLog {
    private(set) var lines: [String] = []
    @ObservationIgnored private var scores = 0
    @ObservationIgnored private var failures = 0
    @ObservationIgnored private var lastFailure = ""
    @ObservationIgnored private var minute = Date.now

    var text: String { lines.joined(separator: "\n") }

    func add(_ line: String) {
        let place = UIApplication.shared.applicationState == .active ? "open" : "background"
        lines.append("\(Date.now.formatted(date: .omitted, time: .standard)) [\(place)] \(line)")
        if lines.count > Limits.logLines { lines.removeFirst(lines.count - Limits.logLines) }
    }

    func countScore() {
        scores += 1
        closeMinute()
    }

    func countFailure(_ error: any Error) {
        failures += 1
        lastFailure = error.localizedDescription
        closeMinute()
    }

    private func closeMinute() {
        let seconds = Date.now.timeIntervalSince(minute)
        guard seconds >= 60 else { return }
        add("\(scores) scores, \(failures) failures in \(Int(seconds)) s \(lastFailure)")
        (scores, failures, lastFailure, minute) = (0, 0, "", .now)
    }
}

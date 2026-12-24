import Foundation
import UserNotifications

/// Offers the playlist in a notification when the radio talks, with a button that works on the lock screen.
@MainActor
final class TalkNotifier: NSObject {
    var onAccept: () async -> Void = {}

    private static let id = "talk"
    /// Opens the app too, because only an open app can wake Spotify.
    private static let openingCategory = "talk-opening"
    private static let playAction = "play"
    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
        let title = String(localized: "talk.play")
        let play = UNNotificationAction(identifier: Self.playAction, title: title)
        let open = UNNotificationAction(identifier: Self.playAction, title: title, options: .foreground)
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.id, actions: [play], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.openingCategory, actions: [open], intentIdentifiers: []),
        ])
    }

    func askPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    func offer(_ playlist: ChosenPlaylist, station: String) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "talk.title \(station)")
        content.body = String(localized: "talk.body \(playlist.name)")
        content.categoryIdentifier = playlist.service == .spotify ? Self.openingCategory : Self.id
        content.sound = .default
        center.add(UNNotificationRequest(identifier: Self.id, content: content, trigger: nil))
    }

    func withdraw() {
        center.removeDeliveredNotifications(withIdentifiers: [Self.id])
    }
}

extension TalkNotifier: UNUserNotificationCenterDelegate {
    /// With the app open the button is already on the screen.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // iOS keeps the app awake until the handler is called, so that waits for the music. It wants the main thread.
        Task { @MainActor in
            await onAccept()
            completionHandler()
        }
    }
}

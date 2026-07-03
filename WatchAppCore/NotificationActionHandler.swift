import Foundation
import UserNotifications

/// Handles actionable notification responses (Log 250 mL / Snooze 30 min / Not now)
/// for hydration reminder notifications. Set as the UNUserNotificationCenter delegate
/// early in the app lifecycle.
@MainActor
final class NotificationActionHandler: NSObject, UNUserNotificationCenterDelegate {

    static let shared = NotificationActionHandler()

    private override init() {
        super.init()
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// Called when the user interacts with a notification action button or dismisses it.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let actionIdentifier = response.actionIdentifier

        Task { @MainActor in
            switch actionIdentifier {
            case NotificationScheduler.actionLog250:
                // Use the shared instance (not a fresh HydrationStore()) so this mutation is
                // visible to the live SwiftUI UI immediately if the app happens to be open,
                // rather than a separate instance silently writing the same UserDefaults keys.
                HydrationStore.shared.logIntake(250)

            case NotificationScheduler.actionSnooze30:
                await NotificationScheduler.shared.scheduleSnoozeReminder()

            default:
                // "NOT_NOW", UNNotificationDefaultActionIdentifier (tap body),
                // UNNotificationDismissActionIdentifier — all no-ops.
                break
            }

            completionHandler()
        }
    }

    /// Present notifications as banners even when the app is in the foreground.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}

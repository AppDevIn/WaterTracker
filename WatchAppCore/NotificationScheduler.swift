import Foundation
import UserNotifications

/// Schedules local hydration reminder notifications at fixed daily slots.
/// Reminders are rebuilt on each foreground event and after every logged intake.
final class NotificationScheduler {

    static let shared = NotificationScheduler()

    private let center = UNUserNotificationCenter.current()

    private let identifierPrefix = "hydration_reminder_"

    private init() {}

    // MARK: - Authorization

    /// Requests notification permission for alerts and sounds.
    /// Returns `true` if granted, `false` otherwise.
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound])
            return granted
        } catch {
            return false
        }
    }

    // MARK: - Scheduling

    /// Removes stale reminders and reschedules for remaining future slots today,
    /// unless the daily goal has already been met.
    func refreshForCurrentProgress(currentML: Double, goal: Double) async {
        // 1. Remove all pending hydration reminder requests
        let pendingRequests = await center.pendingNotificationRequests()
        let idsToRemove = pendingRequests
            .map(\.identifier)
            .filter { $0.hasPrefix(identifierPrefix) }

        if !idsToRemove.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: idsToRemove)
        }

        // 2. If goal met, no reminders needed
        guard ReminderScheduling.shouldSchedule(currentML: currentML, goal: goal) else { return }

        // 3. Schedule for each slot still in the future today
        let now = Date()
        let calendar = Calendar.current

        for slot in ReminderScheduling.remainingSlotsToday(now: now, calendar: calendar) {
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.hour = slot.hour
            components.minute = slot.minute
            components.second = 0

            guard let slotDate = calendar.date(from: components) else { continue }

            let content = UNMutableNotificationContent()
            content.title = "Stay hydrated"
            content.body = "You're behind on your water goal — dial in some water?"
            content.sound = .default

            let triggerComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: slotDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: false)

            let identifier = ReminderScheduling.identifier(for: slot, prefix: identifierPrefix)
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

            try? await center.add(request)
        }
    }

    // MARK: - Debug

    #if DEBUG
    /// Schedules a test notification in 10 seconds for validating delivery in the Simulator.
    static func scheduleDebugTestNotification() {
        let center = UNUserNotificationCenter.current()

        let content = UNMutableNotificationContent()
        content.title = "Stay hydrated"
        content.body = "[DEBUG] Test reminder — delivery confirmed!"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        let request = UNNotificationRequest(
            identifier: "hydration_reminder_debug_test",
            content: content,
            trigger: trigger
        )

        center.add(request) { error in
            if let error {
                print("[NotificationScheduler] Debug test scheduling failed: \(error)")
            } else {
                print("[NotificationScheduler] Debug test notification scheduled for ~10s from now.")
            }
        }
    }
    #endif
}

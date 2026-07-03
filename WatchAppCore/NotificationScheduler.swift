import Foundation
import UserNotifications

/// Schedules local hydration reminder notifications using pace-aware timing.
/// Pre-schedules a bounded sequence of reminders for the rest of today's waking window
/// (via `ReminderScheduling.upcomingReminderDelays`) rather than just the next occurrence -
/// a notification firing cannot re-trigger app code to schedule the next one, so scheduling
/// only one at a time would silently break the reminder chain if the app is never reopened
/// between them. Still re-invoked on every foreground/log to stay current with progress.
final class NotificationScheduler {

    static let shared = NotificationScheduler()

    private let center = UNUserNotificationCenter.current()

    private let identifierPrefix = "hydration_reminder_"

    /// Prefix for the pre-scheduled pace-aware reminder sequence's identifiers.
    private let paceReminderIDPrefix = "hydration_reminder_pace_"

    private init() {}

    // MARK: - Category & Actions

    /// Notification category identifier for hydration reminders.
    static let categoryIdentifier = "HYDRATION_REMINDER"

    /// Action identifiers for the actionable notification buttons.
    static let actionLog250 = "LOG_250"
    static let actionSnooze30 = "SNOOZE_30"
    static let actionNotNow = "NOT_NOW"

    // MARK: - Authorization

    /// Requests notification permission for alerts and sounds, and registers the
    /// actionable notification category with Log / Snooze / Not now buttons.
    /// Returns `true` if granted, `false` otherwise.
    func requestAuthorization() async -> Bool {
        // Register the actionable category (idempotent — safe to call every launch)
        let logAction = UNNotificationAction(
            identifier: Self.actionLog250,
            title: "Log 250 mL",
            options: []
        )
        let snoozeAction = UNNotificationAction(
            identifier: Self.actionSnooze30,
            title: "Snooze 30 min",
            options: []
        )
        let notNowAction = UNNotificationAction(
            identifier: Self.actionNotNow,
            title: "Not now",
            options: [.destructive]
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [logAction, snoozeAction, notNowAction],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])

        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound])
            return granted
        } catch {
            return false
        }
    }

    // MARK: - Scheduling

    /// Removes stale reminders and pre-schedules a pace-aware reminder sequence covering
    /// the rest of today's waking window. If the goal is met or it's outside the waking
    /// window, all pending reminders are cleared and nothing new is scheduled.
    ///
    /// - Parameters:
    ///   - currentML: Today's total water intake so far.
    ///   - goal: The daily hydration goal in mL.
    ///   - lastLogDate: Timestamp of the most recent log today (nil if no log yet today).
    func refreshForCurrentProgress(currentML: Double, goal: Double, lastLogDate: Date?) async {
        // 1. Remove all pending hydration reminder requests
        let pendingRequests = await center.pendingNotificationRequests()
        let idsToRemove = pendingRequests
            .map(\.identifier)
            .filter { $0.hasPrefix(identifierPrefix) }

        if !idsToRemove.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: idsToRemove)
        }

        // 2. Compute the upcoming reminder sequence using pure scheduling logic
        let now = Date()
        let delays = ReminderScheduling.upcomingReminderDelays(
            currentML: currentML,
            goalML: goal,
            lastLogDate: lastLogDate,
            now: now
        )
        guard !delays.isEmpty else {
            // Goal met or outside waking window — nothing to schedule
            return
        }

        // 3. Schedule one time-interval notification per delay in the sequence
        let behindPace = ReminderScheduling.isBehindPace(currentML: currentML, now: now, goalML: goal)

        let content = UNMutableNotificationContent()
        content.title = "Stay hydrated"
        content.body = behindPace
            ? "You're behind on your water goal — dial in some water?"
            : "Time for a quick water check-in?"
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier

        for (index, delay) in delays.enumerated() {
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            let identifier = "\(paceReminderIDPrefix)\(index)"
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    // MARK: - Snooze

    /// Schedules a single one-off snooze reminder 30 minutes from now.
    /// Called by `NotificationActionHandler` when the user taps "Snooze 30 min".
    func scheduleSnoozeReminder() async {
        let content = UNMutableNotificationContent()
        content.title = "Stay hydrated"
        content.body = "Your snoozed reminder — time to drink some water?"
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1800, repeats: false)
        let request = UNNotificationRequest(
            identifier: "\(identifierPrefix)snooze",
            content: content,
            trigger: trigger
        )
        try? await center.add(request)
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

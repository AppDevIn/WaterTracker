import Foundation
import UserNotifications

/// Schedules local hydration reminder notifications using pace-aware timing.
/// Instead of pre-scheduling a fixed set of daily slots, this schedules exactly ONE
/// dynamically-timed reminder. Since `refreshForCurrentProgress` is re-invoked on every
/// foreground event and after every logged intake, only ever needing "the next one" is
/// correct and simpler than pre-scheduling a whole day.
final class NotificationScheduler {

    static let shared = NotificationScheduler()

    private let center = UNUserNotificationCenter.current()

    private let identifierPrefix = "hydration_reminder_"

    /// The single dynamically-scheduled reminder identifier.
    private let paceReminderID = "hydration_reminder_pace"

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

    /// Removes stale reminders and schedules a single pace-aware reminder based on
    /// current progress and time of day. If the goal is met or it's outside the waking
    /// window, all pending reminders are cleared and nothing new is scheduled.
    ///
    /// - Parameters:
    ///   - currentML: Today's total water intake so far.
    ///   - goal: The daily hydration goal in mL.
    ///   - lastLogDate: Timestamp of the most recent log today (nil if no log yet today).
    ///
    /// NOTE: Call sites in MainTrackingView.swift and WaterTrackerApp.swift need to be
    /// updated to pass `lastLogDate: store.lastLogDate`. See TODO comments below.
    func refreshForCurrentProgress(currentML: Double, goal: Double, lastLogDate: Date?) async {
        // 1. Remove all pending hydration reminder requests
        let pendingRequests = await center.pendingNotificationRequests()
        let idsToRemove = pendingRequests
            .map(\.identifier)
            .filter { $0.hasPrefix(identifierPrefix) }

        if !idsToRemove.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: idsToRemove)
        }

        // 2. Compute next reminder delay using pure scheduling logic
        let now = Date()
        guard let delay = ReminderScheduling.nextReminderDelay(
            currentML: currentML,
            goalML: goal,
            lastLogDate: lastLogDate,
            now: now
        ) else {
            // Goal met or outside waking window — nothing to schedule
            return
        }

        // 3. Schedule a single time-interval notification
        let behindPace = ReminderScheduling.isBehindPace(currentML: currentML, now: now, goalML: goal)

        let content = UNMutableNotificationContent()
        content.title = "Stay hydrated"
        content.body = behindPace
            ? "You're behind on your water goal — dial in some water?"
            : "Time for a quick water check-in?"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        let request = UNNotificationRequest(identifier: paceReminderID, content: content, trigger: trigger)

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

import Foundation

/// A fixed time-of-day reminder slot.
struct ReminderSlot: Equatable {
    let hour: Int
    let minute: Int
}

/// Pure scheduling logic for hydration reminders, framework-free (no UserNotifications)
/// so it can be unit tested directly. `NotificationScheduler` is the thin UNUserNotificationCenter
/// wrapper that uses this.
enum ReminderScheduling {

    /// The fixed daily reminder slots (24-hour format).
    static let dailySlots: [ReminderSlot] = [
        ReminderSlot(hour: 8, minute: 0),
        ReminderSlot(hour: 10, minute: 0),
        ReminderSlot(hour: 12, minute: 0),
        ReminderSlot(hour: 14, minute: 0),
        ReminderSlot(hour: 16, minute: 0),
        ReminderSlot(hour: 18, minute: 0),
        ReminderSlot(hour: 20, minute: 0),
    ]

    /// Whether any reminders should be scheduled at all, given current progress.
    /// No reminders are needed once the goal has been met.
    static func shouldSchedule(currentML: Double, goal: Double) -> Bool {
        currentML < goal
    }

    /// Filters `slots` down to those whose time today is still in the future relative to `now`.
    /// Slots whose date components don't resolve (should not happen for valid hour/minute) are dropped.
    static func remainingSlotsToday(
        from slots: [ReminderSlot] = dailySlots,
        now: Date,
        calendar: Calendar = .current
    ) -> [ReminderSlot] {
        slots.filter { slot in
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.hour = slot.hour
            components.minute = slot.minute
            components.second = 0
            guard let slotDate = calendar.date(from: components) else { return false }
            return slotDate > now
        }
    }

    /// The notification request identifier for a given slot, e.g. "hydration_reminder_08:00".
    static func identifier(for slot: ReminderSlot, prefix: String) -> String {
        "\(prefix)\(String(format: "%02d:%02d", slot.hour, slot.minute))"
    }
}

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

    // MARK: - Pace-Aware Scheduling

    /// Computes the "on pace" intake amount at the given time, assuming the goal should
    /// be consumed evenly across the waking window (wakeHour to sleepHour).
    /// Before wakeHour → 0. At/after sleepHour → full goalML. Between → linear interpolation.
    static func expectedIntake(
        now: Date,
        goalML: Double,
        wakeHour: Int = 8,
        sleepHour: Int = 22,
        calendar: Calendar = .current
    ) -> Double {
        guard goalML > 0 else { return 0 }
        guard wakeHour < sleepHour else { return 0 }

        let components = calendar.dateComponents([.hour, .minute], from: now)
        let currentMinutes = Double(components.hour ?? 0) * 60 + Double(components.minute ?? 0)
        let wakeMinutes = Double(wakeHour) * 60
        let sleepMinutes = Double(sleepHour) * 60

        if currentMinutes < wakeMinutes {
            return 0
        }
        if currentMinutes >= sleepMinutes {
            return goalML
        }

        let elapsed = currentMinutes - wakeMinutes
        let totalWakingMinutes = sleepMinutes - wakeMinutes
        return goalML * (elapsed / totalWakingMinutes)
    }

    /// Returns true if the user is more than `graceML` below their expected on-pace intake.
    static func isBehindPace(
        currentML: Double,
        now: Date,
        goalML: Double,
        graceML: Double = 200,
        wakeHour: Int = 8,
        sleepHour: Int = 22,
        calendar: Calendar = .current
    ) -> Bool {
        let expected = expectedIntake(now: now, goalML: goalML, wakeHour: wakeHour, sleepHour: sleepHour, calendar: calendar)
        return currentML < (expected - graceML)
    }

    /// Computes the delay (in seconds) until the next reminder should fire.
    /// Returns nil if no reminder is needed (goal met, or outside the waking window).
    /// Returns 2700 (45 min) when behind pace, 7200 (120 min) when on pace but not yet at goal.
    ///
    /// NOTE: this computes only the FIRST upcoming delay. `NotificationScheduler` uses
    /// `upcomingReminderDelays` below (which pre-schedules a bounded sequence for the rest
    /// of the day) rather than this function directly, since a notification firing cannot
    /// re-trigger app code to schedule the next one - scheduling only one at a time meant
    /// the reminder chain silently died if the app was never reopened between them. Kept
    /// here as a small, independently tested building block.
    static func nextReminderDelay(
        currentML: Double,
        goalML: Double,
        lastLogDate: Date?,
        now: Date,
        wakeHour: Int = 8,
        sleepHour: Int = 22,
        calendar: Calendar = .current
    ) -> TimeInterval? {
        // No reminder if goal already met
        guard currentML < goalML else { return nil }

        // No reminder outside the waking window
        let components = calendar.dateComponents([.hour, .minute], from: now)
        let currentMinutes = Double(components.hour ?? 0) * 60 + Double(components.minute ?? 0)
        let wakeMinutes = Double(wakeHour) * 60
        let sleepMinutes = Double(sleepHour) * 60

        guard wakeHour < sleepHour else { return nil }
        guard currentMinutes >= wakeMinutes && currentMinutes < sleepMinutes else { return nil }

        // Behind pace → shorter delay (45 min), on pace → longer delay (120 min)
        if isBehindPace(currentML: currentML, now: now, goalML: goalML, wakeHour: wakeHour, sleepHour: sleepHour, calendar: calendar) {
            return 2700 // 45 minutes
        } else {
            return 7200 // 120 minutes
        }
    }

    // MARK: - Pace Status Description

    /// Returns a human-readable pace status string for display on the Home page.
    /// - Returns `nil` when the goal is already met (celebration handles that state).
    /// - Returns `"X mL behind pace"` when behind pace.
    /// - Returns `"On track"` when on pace but below goal.
    static func paceStatusDescription(
        currentML: Double,
        goalML: Double,
        now: Date,
        wakeHour: Int = 8,
        sleepHour: Int = 22,
        calendar: Calendar = .current
    ) -> String? {
        guard goalML > 0, currentML < goalML else { return nil }

        if isBehindPace(currentML: currentML, now: now, goalML: goalML, wakeHour: wakeHour, sleepHour: sleepHour, calendar: calendar) {
            let expected = expectedIntake(now: now, goalML: goalML, wakeHour: wakeHour, sleepHour: sleepHour, calendar: calendar)
            let deficit = max(0, expected - currentML)
            return "\(MLFormatter.safeInt(deficit)) mL behind pace"
        } else {
            return "On track"
        }
    }

    /// Computes a bounded sequence of upcoming reminder delays (seconds from `now`) covering
    /// the rest of today's waking window, so reminders keep firing even if the app is never
    /// reopened between them - a single notification firing cannot re-trigger app code to
    /// schedule the next one, so pre-scheduling a full sequence (like the original fixed-slot
    /// design did) is required for guaranteed daily coverage.
    ///
    /// Spacing (45 min behind pace, 120 min on pace) is evaluated once at `now`, not
    /// re-evaluated per future occurrence - future logging behavior is unknowable, so this
    /// mirrors the same "assume no further logging" assumption the original fixed-slot
    /// design implicitly made. Every returned delay keeps `now + delay` strictly before
    /// `sleepHour`, so reminders never fire outside the waking window.
    ///
    /// If `lastLogDate` is within one spacing interval of `now`, the first delay is pushed
    /// out so it lands `spacing` after the log itself rather than `spacing` after `now` -
    /// avoiding a reminder that lands suspiciously soon after the user just logged (this is
    /// what actually makes use of `lastLogDate`).
    static func upcomingReminderDelays(
        currentML: Double,
        goalML: Double,
        lastLogDate: Date?,
        now: Date,
        wakeHour: Int = 8,
        sleepHour: Int = 22,
        calendar: Calendar = .current,
        maxCount: Int = 6
    ) -> [TimeInterval] {
        guard currentML < goalML else { return [] }
        guard wakeHour < sleepHour else { return [] }

        let components = calendar.dateComponents([.hour, .minute], from: now)
        let currentMinutes = Double(components.hour ?? 0) * 60 + Double(components.minute ?? 0)
        let wakeMinutes = Double(wakeHour) * 60
        let sleepMinutes = Double(sleepHour) * 60
        guard currentMinutes >= wakeMinutes && currentMinutes < sleepMinutes else { return [] }

        let spacing: TimeInterval = isBehindPace(
            currentML: currentML, now: now, goalML: goalML, wakeHour: wakeHour, sleepHour: sleepHour, calendar: calendar
        ) ? 2700 : 7200

        var firstStep = spacing
        if let lastLogDate {
            let sinceLastLog = now.timeIntervalSince(lastLogDate)
            if sinceLastLog >= 0 && sinceLastLog < spacing {
                firstStep = spacing - sinceLastLog
            }
        }

        var delays: [TimeInterval] = []
        var cumulativeMinutes = currentMinutes
        var cumulativeDelay: TimeInterval = 0
        var isFirst = true

        while delays.count < maxCount {
            let step = isFirst ? firstStep : spacing
            cumulativeDelay += step
            cumulativeMinutes += step / 60
            guard cumulativeMinutes < sleepMinutes else { break }
            delays.append(cumulativeDelay)
            isFirst = false
        }

        return delays
    }
}

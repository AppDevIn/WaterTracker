import Foundation

/// Pure logic for computing today's displayed hydration progress from raw stored values.
/// Framework-free (no WidgetKit/HealthKit) so it can be unit tested directly and shared
/// between the main app and the complication's TimelineProvider.
enum HydrationProgressCalculator {

    /// Fallback complication timeline reload interval, used when the app hasn't triggered
    /// an explicit `WidgetCenter.reloadAllTimelines()` recently.
    static let complicationReloadIntervalSeconds: TimeInterval = 75 * 60

    private static let dayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = .autoupdatingCurrent
        return df
    }()

    /// The calendar date string (yyyy-MM-dd) for a given date, in the current time zone.
    static func dayString(for date: Date) -> String {
        dayFormatter.string(from: date)
    }

    /// Computes the millilitres to display given the last persisted total, the day it was
    /// last reset on, and "now". Returns 0 if the calendar day has rolled over since the
    /// last reset - this is a read-only/defensive check, callers are responsible for
    /// persisting an actual reset separately if they own the store.
    static func displayedIntake(storedML: Double, lastResetDay: String, now: Date = Date()) -> Double {
        lastResetDay == dayString(for: now) ? storedML : 0
    }

    /// Progress fraction (0...1) of current intake against goal, guarding against a
    /// zero/negative goal producing NaN or infinity.
    static func progressFraction(currentML: Double, goalML: Double) -> Double {
        guard goalML > 0 else { return 0 }
        return min(max(currentML / goalML, 0), 1)
    }

    /// Returns true only on the exact transition from below-goal to at-or-above-goal.
    /// Used to trigger a one-shot celebration when the user's latest log crosses the daily goal.
    ///
    /// - Parameters:
    ///   - previousML: Total intake before the latest log (must have been below goal).
    ///   - currentML: Total intake after the latest log (must be at or above goal).
    ///   - goalML: Daily goal in mL. Must be positive; returns false for zero/negative goals.
    /// - Returns: `true` if this specific intake caused the goal to be reached for the first time.
    static func justReachedGoal(previousML: Double, currentML: Double, goalML: Double) -> Bool {
        guard goalML > 0 else { return false }
        return previousML < goalML && currentML >= goalML
    }
}

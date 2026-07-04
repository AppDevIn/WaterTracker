import Foundation

/// Shared constants for the App Group used by the watch app and complication.
enum AppGroupConstants {
    /// The App Group suite name shared between the watch app and widget extension.
    static let suiteName = "group.com.studises.WaterTracker"

    /// UserDefaults keys for the shared store.
    enum Keys {
        /// Today's total water intake in millilitres (Double).
        static let todayTotalML = "todayTotalML"
        /// The calendar date (yyyy-MM-dd) of the last midnight reset (String).
        static let lastResetDate = "lastResetDate"
        /// The cached daily hydration goal in millilitres (Double).
        static let cachedGoalML = "cachedGoalML"
        /// JSON-encoded `[HydrationLogEntry]` as Data — today's individual log entries.
        static let todayLogEntries = "todayLogEntries"
        /// Whether the user has manually set a daily goal (Bool, defaults to false).
        static let isGoalManuallySet = "isGoalManuallySet"
        /// Timestamp (timeIntervalSince1970 as Double) of the most recent intake log today.
        /// Absent/0 means no log yet today.
        static let lastLogDate = "lastLogDate"
        /// Whether the current `cachedGoalML` was derived from a real HealthKit query (Bool).
        /// False when the goal is a fallback value or manually set.
        static let isGoalFromHealthKit = "isGoalFromHealthKit"
    }

    /// Convenience accessor for the shared UserDefaults suite.
    /// Force-unwrapped intentionally: a `nil` here means the App Group entitlement is
    /// missing/misconfigured, in which case the watch app and complication would silently
    /// write to separate stores and never share data - fail loudly instead.
    static var sharedDefaults: UserDefaults {
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            fatalError("App Group '\(suiteName)' is not configured - check entitlements.")
        }
        return defaults
    }
}

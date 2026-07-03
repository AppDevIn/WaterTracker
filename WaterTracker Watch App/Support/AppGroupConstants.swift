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
    }

    /// Convenience accessor for the shared UserDefaults suite.
    static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }
}

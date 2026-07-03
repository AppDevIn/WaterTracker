import Foundation

/// Pure goal-calculation logic shared by HealthKit-backed goal fetching and tests.
enum HydrationGoalMath {
    /// Computes a daily goal from non-empty daily hydration totals.
    ///
    /// The goal is the average daily total rounded to the nearest 250 mL and accepted
    /// only if it falls within the app's sane daily range. Empty or out-of-range inputs
    /// return the fallback goal.
    static func rollingAverageGoal(dailyTotalsML: [Double], fallback: Double = 2000) -> Double {
        guard !dailyTotalsML.isEmpty else {
            return fallback
        }

        let averageML = dailyTotalsML.reduce(0, +) / Double(dailyTotalsML.count)
        let rounded = (averageML / 250.0).rounded() * 250.0

        guard rounded >= 500, rounded <= 5000 else {
            return fallback
        }

        return rounded
    }
}

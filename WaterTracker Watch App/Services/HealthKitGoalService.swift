import HealthKit
import Foundation

/// Reads the user's hydration data from HealthKit to approximate a daily goal.
/// Never writes to HealthKit in production — read-only access only.
///
/// NOTE: The `#if DEBUG` seeding helper does write sample data for Simulator testing.
/// This is excluded from release builds. We intentionally omit NSHealthUpdateUsageDescription
/// from Info.plist since the write path is DEBUG-only and stripped from App Store builds.
/// If Apple's review tooling ever flags this, add the key — but for now, keeping it out
/// avoids confusing users with an unnecessary "write" permission prompt in production.
final class HealthKitGoalService {

    // MARK: - Shared Instance

    static let shared = HealthKitGoalService()

    // MARK: - Properties

    private let healthStore: HKHealthStore
    private let fallbackGoal: Double = 2000.0

    // MARK: - Initialiser

    private init() {
        self.healthStore = HKHealthStore()
    }

    // MARK: - Authorization

    /// Requests read-only HealthKit authorization for dietary water.
    /// Returns `true` if the authorization request completed without a system-level error.
    /// HealthKit intentionally never reveals whether the user actually granted or denied
    /// access (privacy by design), so `true` does NOT mean access was granted - `fetchGoal()`
    /// always falls back gracefully regardless of the real authorization outcome.
    func requestAuthorization() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else {
            return false
        }

        guard let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else {
            return false
        }

        do {
            try await healthStore.requestAuthorization(toShare: [], read: [waterType])
            return true
        } catch {
            return false
        }
    }

    // MARK: - Goal Fetching

    /// Queries the trailing 14 days of dietary water data, computes a daily average,
    /// rounds to the nearest 250 mL, and caches the result in shared UserDefaults.
    ///
    /// Returns the fallback (2000 mL) if HealthKit is unavailable, authorization was
    /// denied, or there is no data. This function never throws or crashes the caller.
    func fetchGoal() async -> Double {
        guard HKHealthStore.isHealthDataAvailable() else {
            cacheGoal(fallbackGoal)
            return fallbackGoal
        }

        guard let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else {
            cacheGoal(fallbackGoal)
            return fallbackGoal
        }

        do {
            let goal = try await queryRollingAverage(for: waterType)
            cacheGoal(goal)
            return goal
        } catch {
            cacheGoal(fallbackGoal)
            return fallbackGoal
        }
    }

    // MARK: - Private Helpers

    /// Runs an HKStatisticsCollectionQuery over the past 14 days with 1-day intervals,
    /// computes the average daily total across days that have data, and rounds to 250 mL.
    private func queryRollingAverage(for waterType: HKQuantityType) async throws -> Double {
        let calendar = Calendar.current
        let now = Date()

        guard let startDate = calendar.date(byAdding: .day, value: -14, to: calendar.startOfDay(for: now)) else {
            return fallbackGoal
        }

        let anchorDate = calendar.startOfDay(for: now)
        let interval = DateComponents(day: 1)

        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: now,
            options: .strictStartDate
        )

        // Use completion-handler-based HKStatisticsCollectionQuery wrapped in
        // withCheckedContinuation for broad watchOS 9 compatibility.
        let dailyTotals: [Double] = try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: waterType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: anchorDate,
                intervalComponents: interval
            )

            query.initialResultsHandler = { _, results, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                guard let statsCollection = results else {
                    continuation.resume(returning: [])
                    return
                }

                var totals: [Double] = []
                statsCollection.enumerateStatistics(from: startDate, to: now) { statistics, _ in
                    if let sum = statistics.sumQuantity() {
                        let ml = sum.doubleValue(for: .literUnit(with: .milli))
                        if ml > 0 {
                            totals.append(ml)
                        }
                    }
                }

                continuation.resume(returning: totals)
            }

            healthStore.execute(query)
        }

        // Need at least 1 day with data to compute an average
        guard !dailyTotals.isEmpty else {
            return fallbackGoal
        }

        let averageML = dailyTotals.reduce(0, +) / Double(dailyTotals.count)

        // Round to the nearest 250 mL
        let rounded = (averageML / 250.0).rounded() * 250.0

        // Sanity clamp: if result is unreasonable, fall back
        if rounded < 500 || rounded > 5000 {
            return fallbackGoal
        }

        return rounded
    }

    /// Writes the computed goal into the shared App Group UserDefaults so the
    /// widget extension can read it without querying HealthKit itself.
    private func cacheGoal(_ goal: Double) {
        AppGroupConstants.sharedDefaults.set(goal, forKey: AppGroupConstants.Keys.cachedGoalML)
    }

    // MARK: - DEBUG Sample Data Seeding

    #if DEBUG
    /// Seeds sample dietaryWater entries into HealthKit for Simulator testing.
    /// Only runs once (tracked via UserDefaults flag). Call early in app launch during development.
    ///
    /// This writes to HealthKit, which normally requires NSHealthUpdateUsageDescription.
    /// Since this code is compiled only in DEBUG builds and excluded from release/App Store
    /// submissions, we accept this tradeoff to enable meaningful Simulator testing of the
    /// rolling-average goal calculation without a companion iPhone Health app.
    static func seedSampleDataIfNeeded() async {
        let seedKey = "com.studises.WaterTracker.debug.didSeedHealthKit"
        guard !UserDefaults.standard.bool(forKey: seedKey) else { return }

        guard HKHealthStore.isHealthDataAvailable() else { return }

        let store = HKHealthStore()
        guard let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else { return }

        // Request write access for seeding (DEBUG only)
        do {
            try await store.requestAuthorization(toShare: [waterType], read: [waterType])
        } catch {
            return
        }

        let calendar = Calendar.current
        let now = Date()

        // Create 6 sample entries spread across the past 7 days
        var samples: [HKQuantitySample] = []
        let dailyAmounts: [Double] = [1800, 2200, 1500, 2000, 2400, 1750]

        for (index, amount) in dailyAmounts.enumerated() {
            guard let date = calendar.date(byAdding: .day, value: -(index + 1), to: calendar.startOfDay(for: now)) else {
                continue
            }
            // Place the sample at 12:00 noon on that day
            guard let sampleDate = calendar.date(byAdding: .hour, value: 12, to: date) else {
                continue
            }

            let quantity = HKQuantity(unit: .literUnit(with: .milli), doubleValue: amount)
            let sample = HKQuantitySample(
                type: waterType,
                quantity: quantity,
                start: sampleDate,
                end: sampleDate
            )
            samples.append(sample)
        }

        do {
            try await store.save(samples)
            UserDefaults.standard.set(true, forKey: seedKey)
        } catch {
            // Seeding failed — not critical, just log and move on
            print("[DEBUG] HealthKit sample seeding failed: \(error.localizedDescription)")
        }
    }
    #endif
}

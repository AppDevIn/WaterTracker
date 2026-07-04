import HealthKit
import Foundation

/// The result of a goal fetch, distinguishing real HealthKit-derived values from fallbacks.
struct GoalFetchResult {
    /// The daily goal in millilitres (always > 0).
    let goalML: Double
    /// Whether `goalML` was derived from actual HealthKit dietary water data.
    /// `false` for every fallback path (unavailable, denied, no data, error).
    let isFromHealthKit: Bool
}

/// Errors that prevent a successful HealthKit goal computation.
enum HealthKitGoalError: Error {
    /// Calendar arithmetic failed (e.g. could not compute a start date 14 days ago).
    case calendarCalculationFailed
    /// No days with dietaryWater data in the trailing 14-day window (fresh device/install,
    /// or a real absence of logged water in HealthKit) - not a successful HealthKit result.
    case noData
}

/// Reads the user's hydration data from HealthKit to approximate a daily goal.
/// Never writes to HealthKit in production — read-only access only.
///
/// NOTE: The `#if DEBUG` seeding helper does write sample data for Simulator testing.
/// This is excluded from release builds, but `NSHealthUpdateUsageDescription` still must be
/// present in Info.plist for Debug builds to run at all — HealthKit throws an uncaught
/// NSInvalidArgumentException and crashes at launch if a write-authorization request is made
/// without it, regardless of build configuration. (Learned the hard way: omitting the key
/// crashed every Debug/Simulator launch immediately.)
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
    /// Returns a `GoalFetchResult` indicating both the goal value and whether it was
    /// derived from real HealthKit data or is a fallback. The fallback (2000 mL) is used
    /// if HealthKit is unavailable, authorization was denied, or there is no data.
    /// This function never throws or crashes the caller.
    func fetchGoal() async -> GoalFetchResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            cacheGoal(fallbackGoal)
            return GoalFetchResult(goalML: fallbackGoal, isFromHealthKit: false)
        }

        guard let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else {
            cacheGoal(fallbackGoal)
            return GoalFetchResult(goalML: fallbackGoal, isFromHealthKit: false)
        }

        do {
            let goal = try await queryRollingAverage(for: waterType)
            cacheGoal(goal)
            return GoalFetchResult(goalML: goal, isFromHealthKit: true)
        } catch {
            cacheGoal(fallbackGoal)
            return GoalFetchResult(goalML: fallbackGoal, isFromHealthKit: false)
        }
    }

    // MARK: - Private Helpers

    /// Runs an HKStatisticsCollectionQuery over the past 14 days with 1-day intervals,
    /// computes the average daily total across days that have data, and rounds to 250 mL.
    private func queryRollingAverage(for waterType: HKQuantityType) async throws -> Double {
        let calendar = Calendar.current
        let now = Date()

        guard let startDate = calendar.date(byAdding: .day, value: -14, to: calendar.startOfDay(for: now)) else {
            throw HealthKitGoalError.calendarCalculationFailed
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

        // No days with data (e.g. a fresh install/device with no dietaryWater samples yet -
        // exactly the state a clean demo device is likely to be in) is NOT a successful
        // HealthKit-derived result, even though rollingAverageGoal itself returns the
        // fallback number without throwing. Throw explicitly here so fetchGoal()'s single
        // catch block is the only path that ever marks a result as `isFromHealthKit: false` -
        // otherwise this case would silently look identical to a real, successful query.
        guard !dailyTotals.isEmpty else {
            throw HealthKitGoalError.noData
        }

        return HydrationGoalMath.rollingAverageGoal(dailyTotalsML: dailyTotals, fallback: fallbackGoal)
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
    /// This writes to HealthKit and requires NSHealthUpdateUsageDescription to be present
    /// in Info.plist (see the class-level note) - enables meaningful Simulator testing of
    /// the rolling-average goal calculation without a companion iPhone Health app.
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

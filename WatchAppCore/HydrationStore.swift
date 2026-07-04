import Foundation
import Combine
import WidgetKit

/// Observable persistence layer for daily hydration tracking.
/// Stores data in the shared App Group UserDefaults so the complication can also read it.
@MainActor
final class HydrationStore: ObservableObject {

    /// The single instance production code should use, so the live SwiftUI view hierarchy
    /// and the notification-action delegate (WatchAppCore/NotificationActionHandler.swift)
    /// observe and mutate the exact same object rather than two instances that both write
    /// the same UserDefaults keys but never see each other's in-memory changes - which was
    /// a real data-loss bug (a later crown-dial log from a stale instance would silently
    /// overwrite a notification-action log). `init()` stays public/unrestricted so tests and
    /// SwiftUI previews can still construct isolated throwaway instances as before.
    static let shared = HydrationStore()

    // MARK: - Published Properties

    /// Today's total water intake in millilitres.
    @Published var todayTotalML: Double {
        didSet { defaults.set(todayTotalML, forKey: AppGroupConstants.Keys.todayTotalML) }
    }

    /// The cached daily hydration goal in millilitres.
    @Published var cachedGoalML: Double {
        didSet { defaults.set(cachedGoalML, forKey: AppGroupConstants.Keys.cachedGoalML) }
    }

    /// Whether the user has explicitly set a manual goal (persisted).
    /// When true, HealthKit auto-fetch should not overwrite `cachedGoalML`.
    @Published var isGoalManuallySet: Bool {
        didSet { defaults.set(isGoalManuallySet, forKey: AppGroupConstants.Keys.isGoalManuallySet) }
    }

    /// Whether the current `cachedGoalML` was derived from a real HealthKit query (persisted).
    /// Only set to `true` by a successful HealthKit fetch; set to `false` on manual goal
    /// override or when the value is a fallback. Enables the Settings UI to show meaningful
    /// context about the goal's origin.
    @Published var isGoalFromHealthKit: Bool {
        didSet { defaults.set(isGoalFromHealthKit, forKey: AppGroupConstants.Keys.isGoalFromHealthKit) }
    }

    /// Transient (non-persisted) flag indicating the user just crossed the daily goal
    /// with the most recent log. The UI reads this to trigger a one-shot celebration
    /// effect, then calls `acknowledgeCelebration()` to clear it.
    @Published var justReachedGoalToday: Bool = false

    /// Today's individual log entries (append-only, cleared on midnight reset).
    @Published var todayLogEntries: [HydrationLogEntry] {
        didSet {
            let data = try? JSONEncoder().encode(todayLogEntries)
            defaults.set(data, forKey: AppGroupConstants.Keys.todayLogEntries)
        }
    }

    /// Timestamp of the most recent water intake log today.
    /// Nil means no log has been recorded yet today (cleared on midnight reset).
    @Published var lastLogDate: Date? {
        didSet {
            if let date = lastLogDate {
                defaults.set(date.timeIntervalSince1970, forKey: AppGroupConstants.Keys.lastLogDate)
            } else {
                defaults.removeObject(forKey: AppGroupConstants.Keys.lastLogDate)
            }
        }
    }

    // MARK: - Private

    private let defaults: UserDefaults

    /// The calendar date string (yyyy-MM-dd) of the last midnight reset.
    private var lastResetDate: String {
        get { defaults.string(forKey: AppGroupConstants.Keys.lastResetDate) ?? "" }
        set { defaults.set(newValue, forKey: AppGroupConstants.Keys.lastResetDate) }
    }

    // MARK: - Initialiser

    init() {
        let defaults = AppGroupConstants.sharedDefaults
        self.defaults = defaults

        // Read persisted values
        self.todayTotalML = defaults.double(forKey: AppGroupConstants.Keys.todayTotalML)
        self.cachedGoalML = defaults.double(forKey: AppGroupConstants.Keys.cachedGoalML)
        self.isGoalManuallySet = defaults.bool(forKey: AppGroupConstants.Keys.isGoalManuallySet)
        self.isGoalFromHealthKit = defaults.bool(forKey: AppGroupConstants.Keys.isGoalFromHealthKit)

        // Decode today's log entries. Uses try? intentionally: unlike AppGroupConstants.sharedDefaults's
        // force-unwrap (which guards a configuration invariant), this protects transient day-scoped data
        // where silently falling back to [] on a hypothetical schema change is a minor self-healing annoyance.
        if let data = defaults.data(forKey: AppGroupConstants.Keys.todayLogEntries),
           let entries = try? JSONDecoder().decode([HydrationLogEntry].self, from: data) {
            self.todayLogEntries = entries
        } else {
            self.todayLogEntries = []
        }

        // Restore last log date (0 means absent/never logged today)
        let storedTimestamp = defaults.double(forKey: AppGroupConstants.Keys.lastLogDate)
        self.lastLogDate = storedTimestamp > 0 ? Date(timeIntervalSince1970: storedTimestamp) : nil

        // Default goal fallback if nothing cached yet
        if cachedGoalML == 0 {
            cachedGoalML = 2000
        }

        // Check for midnight rollover
        resetIfNewDay()
    }

    // MARK: - Public Methods

    /// Logs a water intake amount, adding it to today's total and persisting.
    /// Non-positive amounts are ignored and trigger no side effects.
    func logIntake(_ ml: Double, drinkType: DrinkType = .water) {
        guard addIntake(ml, drinkType: drinkType) else { return }

        WidgetCenter.shared.reloadAllTimelines()

        // Reschedule/clear notifications based on new progress and pace
        let logDate = lastLogDate
        Task {
            await NotificationScheduler.shared.refreshForCurrentProgress(currentML: todayTotalML, goal: cachedGoalML, lastLogDate: logDate)
        }
    }

    /// Pure accumulation with no side effects (no WidgetKit/notification calls) - safe to
    /// call directly from tests. Ignores non-positive amounts. Returns whether it applied.
    ///
    /// `date` is test-only: every production call site (`logIntake`) relies on the default
    /// `Date()`. Only tests should ever pass an explicit value, to assert exact timestamps
    /// deterministically - never backdate a real user log from application code.
    ///
    /// The raw amount is stored in the log entry (for accurate History display); the
    /// effective amount (`rawML * drinkType.hydrationMultiplier`) is what increments
    /// `todayTotalML`, reflecting net hydration contribution.
    @discardableResult
    func addIntake(_ ml: Double, drinkType: DrinkType = .water, at date: Date = Date()) -> Bool {
        guard ml > 0 else { return false }
        let previousML = todayTotalML
        let effectiveML = ml * drinkType.hydrationMultiplier
        todayTotalML += effectiveML
        todayLogEntries.append(HydrationLogEntry(date: date, amountML: ml, drinkType: drinkType))
        lastLogDate = date
        // Check if this specific intake crossed the goal for the first time today
        if HydrationProgressCalculator.justReachedGoal(previousML: previousML, currentML: todayTotalML, goalML: cachedGoalML) {
            justReachedGoalToday = true
        }
        return true
    }

    /// Clears the celebration flag after the UI has shown the celebration effect.
    func acknowledgeCelebration() {
        justReachedGoalToday = false
    }

    /// Sets a user-chosen manual daily goal. While `isGoalManuallySet` is true, the
    /// HealthKit auto-fetch in WaterTrackerApp will not overwrite `cachedGoalML`.
    /// Non-positive values are ignored (the Settings crown UI already constrains input
    /// to a sane range, but this keeps the API defensively consistent with `addIntake`).
    @discardableResult
    func setManualGoal(_ ml: Double) -> Bool {
        guard ml > 0 else { return false }
        cachedGoalML = ml
        isGoalManuallySet = true
        isGoalFromHealthKit = false
        return true
    }

    /// Reverts to automatic (HealthKit-derived) goal mode. Leaves `cachedGoalML` as-is
    /// until the next HealthKit fetch overwrites it on the next app foreground.
    /// Does NOT set `isGoalFromHealthKit` to true — that only happens when a real
    /// HealthKit fetch actually succeeds with data.
    func resetToAutoGoal() {
        isGoalManuallySet = false
    }

    /// Applies a goal fetched from HealthKit, updating both the cached value and
    /// the source-tracking flag so the Settings UI can show appropriate context.
    func applyFetchedGoal(_ result: GoalFetchResult) {
        cachedGoalML = result.goalML
        isGoalFromHealthKit = result.isFromHealthKit
    }

    // MARK: - Edit / Delete (pure, side-effect-free - safe for tests)

    /// Removes a log entry by id, subtracting its effective (multiplier-applied) amount
    /// from `todayTotalML`. Returns `true` if the entry was found and removed, `false`
    /// if no matching id existed (no-op).
    @discardableResult
    func deleteEntry(_ entry: HydrationLogEntry) -> Bool {
        guard let index = todayLogEntries.firstIndex(where: { $0.id == entry.id }) else {
            return false
        }
        let existing = todayLogEntries[index]
        let effectiveML = existing.amountML * existing.drinkType.hydrationMultiplier
        todayTotalML = max(0, todayTotalML - effectiveML)
        todayLogEntries.remove(at: index)
        return true
    }

    /// Updates an existing log entry's amount and/or drink type in place (preserving its
    /// original id and timestamp), adjusting `todayTotalML` by the delta between the old
    /// and new effective amounts. Returns `true` if the entry was found and updated,
    /// `false` if `newAmountML` is non-positive or no matching id existed (no-op).
    @discardableResult
    func updateEntry(_ entry: HydrationLogEntry, newAmountML: Double, newDrinkType: DrinkType) -> Bool {
        guard newAmountML > 0 else { return false }
        guard let index = todayLogEntries.firstIndex(where: { $0.id == entry.id }) else {
            return false
        }
        let existing = todayLogEntries[index]
        let oldEffective = existing.amountML * existing.drinkType.hydrationMultiplier
        let newEffective = newAmountML * newDrinkType.hydrationMultiplier
        todayTotalML = max(0, todayTotalML - oldEffective + newEffective)
        todayLogEntries[index] = HydrationLogEntry(
            id: existing.id,
            date: existing.date,
            amountML: newAmountML,
            drinkType: newDrinkType
        )
        return true
    }

    // MARK: - Edit / Delete (side-effecting wrappers)

    /// Deletes an entry and triggers complication + notification refresh.
    /// No-op if the entry id is not found.
    func deleteLoggedEntry(_ entry: HydrationLogEntry) {
        guard deleteEntry(entry) else { return }

        WidgetCenter.shared.reloadAllTimelines()
        let logDate = lastLogDate
        Task {
            await NotificationScheduler.shared.refreshForCurrentProgress(currentML: todayTotalML, goal: cachedGoalML, lastLogDate: logDate)
        }
    }

    /// Updates an entry and triggers complication + notification refresh.
    /// No-op if validation fails or the entry id is not found.
    func updateLoggedEntry(_ entry: HydrationLogEntry, newAmountML: Double, newDrinkType: DrinkType) {
        guard updateEntry(entry, newAmountML: newAmountML, newDrinkType: newDrinkType) else { return }

        WidgetCenter.shared.reloadAllTimelines()
        let logDate = lastLogDate
        Task {
            await NotificationScheduler.shared.refreshForCurrentProgress(currentML: todayTotalML, goal: cachedGoalML, lastLogDate: logDate)
        }
    }

    /// Resets today's total to zero if the calendar day has changed since the last reset.
    /// Evaluated lazily on app foreground / complication timeline generation.
    func resetIfNewDay() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        if lastResetDate != today {
            todayTotalML = 0
            todayLogEntries = []
            lastLogDate = nil
            lastResetDate = today
        }
    }
}

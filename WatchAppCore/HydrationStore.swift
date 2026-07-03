import Foundation
import Combine
import WidgetKit

/// Observable persistence layer for daily hydration tracking.
/// Stores data in the shared App Group UserDefaults so the complication can also read it.
@MainActor
final class HydrationStore: ObservableObject {

    // MARK: - Published Properties

    /// Today's total water intake in millilitres.
    @Published var todayTotalML: Double {
        didSet { defaults.set(todayTotalML, forKey: AppGroupConstants.Keys.todayTotalML) }
    }

    /// The cached daily hydration goal in millilitres.
    @Published var cachedGoalML: Double {
        didSet { defaults.set(cachedGoalML, forKey: AppGroupConstants.Keys.cachedGoalML) }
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
    func logIntake(_ ml: Double) {
        guard addIntake(ml) else { return }

        WidgetCenter.shared.reloadAllTimelines()

        // Reschedule/clear notifications based on new progress
        Task {
            await NotificationScheduler.shared.refreshForCurrentProgress(currentML: todayTotalML, goal: cachedGoalML)
        }
    }

    /// Pure accumulation with no side effects (no WidgetKit/notification calls) - safe to
    /// call directly from tests. Ignores non-positive amounts. Returns whether it applied.
    @discardableResult
    func addIntake(_ ml: Double) -> Bool {
        guard ml > 0 else { return false }
        todayTotalML += ml
        return true
    }

    /// Resets today's total to zero if the calendar day has changed since the last reset.
    /// Evaluated lazily on app foreground / complication timeline generation.
    func resetIfNewDay() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        if lastResetDate != today {
            todayTotalML = 0
            lastResetDate = today
        }
    }
}

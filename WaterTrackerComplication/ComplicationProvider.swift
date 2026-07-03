import WidgetKit
import Foundation

/// Timeline entry representing a snapshot of today's hydration progress.
struct ComplicationEntry: TimelineEntry {
    let date: Date
    let currentML: Double
    let goalML: Double
}

/// Provides timeline entries to the WaterTracker complication by reading shared UserDefaults.
/// Midnight-reset and progress math live in `HydrationProgressCalculator` (framework-free,
/// unit tested) so this type only handles WidgetKit plumbing.
struct ComplicationProvider: TimelineProvider {

    // MARK: - TimelineProvider

    func placeholder(in context: Context) -> ComplicationEntry {
        ComplicationEntry(date: Date(), currentML: 750, goalML: 2000)
    }

    func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
        completion(ComplicationEntry(date: Date(), currentML: 750, goalML: 2000))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let defaults = AppGroupConstants.sharedDefaults

        // Read stored values
        let storedML = defaults.double(forKey: AppGroupConstants.Keys.todayTotalML)
        let storedGoal = defaults.double(forKey: AppGroupConstants.Keys.cachedGoalML)
        let lastResetDate = defaults.string(forKey: AppGroupConstants.Keys.lastResetDate) ?? ""

        // Defensive midnight-reset check: if the stored date doesn't match today,
        // treat currentML as 0 (but do NOT write back to UserDefaults from the widget).
        let currentML = HydrationProgressCalculator.displayedIntake(storedML: storedML, lastResetDay: lastResetDate)

        // Use cached goal, fall back to 2000 mL if not set
        let goalML = storedGoal > 0 ? storedGoal : 2000

        let entry = ComplicationEntry(date: Date(), currentML: currentML, goalML: goalML)
        let reloadDate = Date().addingTimeInterval(HydrationProgressCalculator.complicationReloadIntervalSeconds)
        let timeline = Timeline(entries: [entry], policy: .after(reloadDate))
        completion(timeline)
    }
}

import SwiftUI
import UserNotifications

@main
struct WaterTrackerApp: App {

    @StateObject private var store = HydrationStore.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Set the notification action delegate as early as possible so it's
        // ready before any notification response could be delivered.
        UNUserNotificationCenter.current().delegate = NotificationActionHandler.shared
    }

    var body: some Scene {
        WindowGroup {
            MainTrackingView()
                .environmentObject(store)
                .onOpenURL { _ in
                    // No-op: the app is a single screen, so opening via URL
                    // simply foregrounds the app. No routing needed.
                }
                .task {
                    #if DEBUG
                    await HealthKitGoalService.seedSampleDataIfNeeded()
                    #endif
                    // Request notification permission (fire-and-forget result)
                    _ = await NotificationScheduler.shared.requestAuthorization()
                    await refreshGoalFromHealthKitIfNeeded()
                }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                store.resetIfNewDay()
                // Also re-fetch on every foreground (not just cold launch) so tapping
                // "Use HealthKit Goal" in Settings actually syncs on the next time the
                // user opens the app, not only on a full process relaunch.
                Task {
                    await refreshGoalFromHealthKitIfNeeded()
                }
            }
        }
    }

    private func refreshGoalFromHealthKitIfNeeded() async {
        guard await HealthKitGoalService.shared.requestAuthorization() else { return }
        // Only overwrite the goal with HealthKit's derived value if the user hasn't
        // explicitly set a manual goal via Settings.
        if !store.isGoalManuallySet {
            let result = await HealthKitGoalService.shared.fetchGoal()
            store.applyFetchedGoal(result)
        }
    }
}

import SwiftUI

@main
struct WaterTrackerApp: App {

    @StateObject private var store = HydrationStore()
    @Environment(\.scenePhase) private var scenePhase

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

                    guard await HealthKitGoalService.shared.requestAuthorization() else { return }
                    // Only overwrite the goal with HealthKit's derived value if the user
                    // hasn't explicitly set a manual goal via Settings.
                    if !store.isGoalManuallySet {
                        store.cachedGoalML = await HealthKitGoalService.shared.fetchGoal()
                    }
                }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                store.resetIfNewDay()
            }
        }
    }
}

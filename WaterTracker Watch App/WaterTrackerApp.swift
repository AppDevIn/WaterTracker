import SwiftUI

@main
struct WaterTrackerApp: App {

    @StateObject private var store = HydrationStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MainTrackingView()
                .environmentObject(store)
                .task {
                    #if DEBUG
                    await HealthKitGoalService.seedSampleDataIfNeeded()
                    #endif
                    guard await HealthKitGoalService.shared.requestAuthorization() else { return }
                    store.cachedGoalML = await HealthKitGoalService.shared.fetchGoal()
                }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                store.resetIfNewDay()
            }
        }
    }
}

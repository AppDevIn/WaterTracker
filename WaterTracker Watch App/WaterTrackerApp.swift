import SwiftUI

@main
struct WaterTrackerApp: App {

    @StateObject private var store = HydrationStore()

    var body: some Scene {
        WindowGroup {
            MainTrackingView()
                .environmentObject(store)
        }
    }
}

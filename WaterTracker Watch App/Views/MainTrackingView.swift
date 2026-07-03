import SwiftUI

/// Three-page swipeable layout: Home (water wave), Log (crown dial), History (today's entries).
struct MainTrackingView: View {

    @EnvironmentObject var store: HydrationStore

    @State private var selectedPage = 0

    var body: some View {
        TabView(selection: $selectedPage) {
            // Page 0: Home – glanceable animated water visualization
            WaterWaveView(
                progress: HydrationProgressCalculator.progressFraction(
                    currentML: store.todayTotalML,
                    goalML: store.cachedGoalML
                ),
                currentML: store.todayTotalML,
                goalML: store.cachedGoalML
            )
            .tag(0)

            // Page 1: Log – Digital Crown dial entry
            LogEntryView(store: store) {
                selectedPage = 0
            }
            .tag(1)

            // Page 2: History – today's log entries
            HistoryView(store: store)
                .tag(2)
        }
        .tabViewStyle(.page)
        .task {
            store.resetIfNewDay()
            await NotificationScheduler.shared.refreshForCurrentProgress(
                currentML: store.todayTotalML,
                goal: store.cachedGoalML
            )
        }
    }
}

#if DEBUG
struct MainTrackingView_Previews: PreviewProvider {
    static var previews: some View {
        MainTrackingView()
            .environmentObject(HydrationStore())
    }
}
#endif

import SwiftUI

/// Two-page swipeable layout: Home (water wave visualization) and Log (preset buttons).
struct MainTrackingView: View {

    @EnvironmentObject var store: HydrationStore

    @State private var selectedPage = 0

    var body: some View {
        TabView(selection: $selectedPage) {
            // Page 1: Home – glanceable animated water visualization
            WaterWaveView(
                progress: HydrationProgressCalculator.progressFraction(
                    currentML: store.todayTotalML,
                    goalML: store.cachedGoalML
                ),
                currentML: store.todayTotalML,
                goalML: store.cachedGoalML
            )
            .tag(0)

            // Page 2: Log – preset amount buttons
            LogPageView(store: store)
                .tag(1)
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

/// Logging page with preset serving-size buttons.
private struct LogPageView: View {

    @ObservedObject var store: HydrationStore

    private let presets: [(label: String, amount: Double)] = [
        ("100 mL", 100),
        ("250 mL", 250),
        ("500 mL", 500)
    ]

    var body: some View {
        VStack(spacing: 8) {
            Text("Log Water")
                .font(.headline)
                .foregroundColor(.blue)

            ForEach(presets, id: \.amount) { preset in
                Button {
                    store.logIntake(preset.amount)
                } label: {
                    Text(preset.label)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }
        }
        .padding(.horizontal, 8)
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

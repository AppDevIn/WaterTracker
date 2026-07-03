import SwiftUI

/// The single main screen of WaterTracker: Digital Crown dial + confirm + progress ring.
struct MainTrackingView: View {

    @EnvironmentObject var store: HydrationStore

    @State private var pendingAmountML: Double = 0
    @FocusState private var crownFocused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HydrationRingView(
                progress: HydrationProgressCalculator.progressFraction(currentML: store.todayTotalML, goalML: store.cachedGoalML),
                currentML: store.todayTotalML,
                goalML: store.cachedGoalML
            )

            Text("Add \(MLFormatter.formatted(max(0, pendingAmountML)))")
                .font(.body)
                .foregroundColor(pendingAmountML > 0 ? .primary : .secondary)

            Button {
                guard pendingAmountML > 0 else { return }
                store.logIntake(pendingAmountML)
                pendingAmountML = 0
            } label: {
                Text("Log")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(pendingAmountML == 0)
        }
        .focusable(true)
        .focused($crownFocused)
        .digitalCrownRotation(
            $pendingAmountML,
            from: 0,
            through: 1000,
            by: 25,
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onAppear {
            crownFocused = true
            store.resetIfNewDay()
        }
        .task {
            await NotificationScheduler.shared.refreshForCurrentProgress(currentML: store.todayTotalML, goal: store.cachedGoalML)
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

import SwiftUI

/// Page 3 (Settings): lets the user manually set a daily hydration goal via
/// Digital Crown dial, or revert to the HealthKit-derived automatic goal.
struct SettingsView: View {

    @ObservedObject var store: HydrationStore

    @State private var goalAmountML: Double = 2000
    @FocusState private var crownFocused: Bool

    var body: some View {
        VStack(spacing: 10) {
            Text("Daily Goal")
                .font(.headline)
                .foregroundColor(.blue)

            Text(MLFormatter.formatted(goalAmountML))
                .font(.title2)
                .fontWeight(.semibold)

            Button {
                store.setManualGoal(goalAmountML)
            } label: {
                Text("Save")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)

            if store.isGoalManuallySet {
                Button {
                    store.resetToAutoGoal()
                } label: {
                    Text("Use HealthKit Goal")
                        .font(.footnote)
                }
                .buttonStyle(.plain)
                .foregroundColor(.blue)

                Text("Goal will sync from Health next\ntime you open the app")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            } else if store.isGoalFromHealthKit {
                Text("From your 14-day average (Health)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("Default goal - Health data unavailable")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 8)
        .focusable(true)
        .focused($crownFocused)
        .digitalCrownRotation(
            $goalAmountML,
            from: 500,
            through: 5000,
            by: 250,
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .accessibilityLabel("Daily goal")
        .accessibilityValue(MLFormatter.formatted(goalAmountML))
        .onAppear {
            goalAmountML = store.cachedGoalML
            crownFocused = true
        }
        .onDisappear { crownFocused = false }
    }
}

#if DEBUG
struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView(store: HydrationStore())
    }
}
#endif

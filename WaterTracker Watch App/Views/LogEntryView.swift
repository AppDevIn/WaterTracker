import SwiftUI

/// Digital Crown dial-based logging page. The user rotates the crown to select an amount
/// (0–1000 mL in 25 mL steps), then taps "Log" to record it.
struct LogEntryView: View {

    @ObservedObject var store: HydrationStore

    /// Called after a successful log so the parent can navigate back to Home.
    let onLogged: () -> Void

    @State private var pendingAmountML: Double = 0
    @State private var selectedDrinkType: DrinkType = .water
    @FocusState private var crownFocused: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text("Log Water")
                .font(.headline)
                .foregroundColor(.blue)
                #if DEBUG
                // Local testing only - never compiled into release builds. Long-press to
                // fire a notification in ~10s and visually confirm delivery without waiting
                // for a real scheduled reminder slot.
                .onLongPressGesture {
                    NotificationScheduler.scheduleDebugTestNotification()
                }
                #endif

            Text(MLFormatter.formatted(pendingAmountML))
                .font(.title2)
                .fontWeight(.semibold)

            // Compact beverage-type picker
            Picker("Beverage", selection: $selectedDrinkType) {
                ForEach(DrinkType.allCases, id: \.self) { type in
                    Image(systemName: type.systemImageName)
                        .tag(type)
                        .accessibilityLabel(type.displayName)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 32)

            if selectedDrinkType == .alcohol {
                Text("Only \(MLFormatter.formatted(pendingAmountML * DrinkType.alcohol.hydrationMultiplier)) will count toward your goal (rough estimate, varies with ABV & pace)")
                    .font(.caption2)
                    .foregroundColor(.orange)
                    .multilineTextAlignment(.center)
            }

            Button {
                let amount = pendingAmountML
                let drinkType = selectedDrinkType
                guard amount > 0 else { return }
                // Zero immediately (not after logIntake) so a second tap queued before
                // SwiftUI applies .disabled() can't re-enter and log a duplicate entry.
                pendingAmountML = 0
                selectedDrinkType = .water
                store.logIntake(amount, drinkType: drinkType)
                onLogged()
            } label: {
                Text("Log")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(pendingAmountML <= 0)
        }
        .padding(.horizontal, 8)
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
        .accessibilityLabel("\(selectedDrinkType.displayName) amount")
        .accessibilityValue(MLFormatter.formatted(pendingAmountML))
        .onAppear { crownFocused = true }
        .onDisappear { crownFocused = false }
    }
}

#if DEBUG
struct LogEntryView_Previews: PreviewProvider {
    static var previews: some View {
        LogEntryView(store: HydrationStore()) { }
    }
}
#endif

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
        VStack(spacing: 6) {
            Text(MLFormatter.formatted(pendingAmountML))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                #if DEBUG
                // Local testing only - never compiled into release builds. Long-press to
                // fire a notification in ~10s and visually confirm delivery without waiting
                // for a real scheduled reminder slot.
                .onLongPressGesture {
                    NotificationScheduler.scheduleDebugTestNotification()
                }
                #endif

            // Tappable beverage-type row - deliberately NOT a wheel Picker, which would
            // compete with the Digital Crown already bound to the amount below and only be
            // reachable via a fiddly scroll gesture on a sliver of screen. Direct taps work
            // regardless of crown focus, and every option is visible and labeled at once.
            HStack(spacing: 6) {
                ForEach(DrinkType.allCases, id: \.self) { type in
                    Button {
                        selectedDrinkType = type
                    } label: {
                        Image(systemName: type.systemImageName)
                            .font(.system(size: 14))
                            .frame(width: 30, height: 30)
                            .background(
                                Circle().fill(selectedDrinkType == type ? Color.blue : Color.white.opacity(0.15))
                            )
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(type.displayName)
                    .accessibilityAddTraits(selectedDrinkType == type ? [.isSelected] : [])
                }
            }

            Text(selectedDrinkType.displayName)
                .font(.caption2)
                .foregroundColor(.secondary)

            if selectedDrinkType == .alcohol {
                Text("Only \(MLFormatter.formatted(pendingAmountML * DrinkType.alcohol.hydrationMultiplier)) counts toward your goal")
                    .font(.caption2)
                    .foregroundColor(.orange)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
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

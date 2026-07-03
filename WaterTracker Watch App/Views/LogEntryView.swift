import SwiftUI

/// Digital Crown dial-based logging page. The user rotates the crown to select an amount
/// (0–1000 mL in 25 mL steps), then taps "Log" to record it.
struct LogEntryView: View {

    @ObservedObject var store: HydrationStore

    /// Called after a successful log so the parent can navigate back to Home.
    let onLogged: () -> Void

    @State private var pendingAmountML: Double = 0
    @FocusState private var crownFocused: Bool

    var body: some View {
        VStack(spacing: 12) {
            Text("Log Water")
                .font(.headline)
                .foregroundColor(.blue)

            Text(MLFormatter.formatted(pendingAmountML))
                .font(.title2)
                .fontWeight(.semibold)

            Button {
                guard pendingAmountML > 0 else { return }
                store.logIntake(pendingAmountML)
                pendingAmountML = 0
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

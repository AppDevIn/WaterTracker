import SwiftUI

/// Edit sheet for a history entry. Reuses the same Digital Crown dial + tappable
/// beverage-icon-row pattern from LogEntryView. Pre-populated with the entry's
/// current amount and drink type.
struct EditHistoryEntryView: View {

    @ObservedObject var store: HydrationStore
    let entry: HydrationLogEntry
    @Binding var isPresented: Bool

    @State private var editAmountML: Double
    @State private var editDrinkType: DrinkType
    @FocusState private var crownFocused: Bool

    init(store: HydrationStore, entry: HydrationLogEntry, isPresented: Binding<Bool>) {
        self.store = store
        self.entry = entry
        self._isPresented = isPresented
        self._editAmountML = State(initialValue: entry.amountML)
        self._editDrinkType = State(initialValue: entry.drinkType)
    }

    var body: some View {
        VStack(spacing: 6) {
            Text(MLFormatter.formatted(editAmountML))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            // Tappable beverage-type row (same pattern as LogEntryView)
            HStack(spacing: 6) {
                ForEach(DrinkType.allCases, id: \.self) { type in
                    Button {
                        editDrinkType = type
                    } label: {
                        Image(systemName: type.systemImageName)
                            .font(.system(size: 14))
                            .frame(width: 30, height: 30)
                            .background(
                                Circle().fill(editDrinkType == type ? Color.blue : Color.white.opacity(0.15))
                            )
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(type.displayName)
                    .accessibilityAddTraits(editDrinkType == type ? [.isSelected] : [])
                }
            }

            Text(editDrinkType.displayName)
                .font(.caption2)
                .foregroundColor(.secondary)

            if editDrinkType == .alcohol {
                Text("Only \(MLFormatter.formatted(editAmountML * DrinkType.alcohol.hydrationMultiplier)) counts toward your goal")
                    .font(.caption2)
                    .foregroundColor(.orange)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }

            HStack(spacing: 8) {
                Button {
                    store.updateLoggedEntry(entry, newAmountML: editAmountML, newDrinkType: editDrinkType)
                    isPresented = false
                } label: {
                    Text("Save")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .disabled(editAmountML <= 0)

                Button(role: .destructive) {
                    store.deleteLoggedEntry(entry)
                    isPresented = false
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
        .padding(.horizontal, 8)
        .focusable(true)
        .focused($crownFocused)
        .digitalCrownRotation(
            $editAmountML,
            from: 0,
            through: 1000,
            by: 25,
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .accessibilityLabel("Edit amount")
        .accessibilityValue(MLFormatter.formatted(editAmountML))
        .onAppear { crownFocused = true }
        .onDisappear { crownFocused = false }
    }
}

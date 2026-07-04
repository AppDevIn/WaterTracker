import AppIntents

/// Siri / Shortcuts intent that reports today's hydration progress — current intake,
/// daily goal, and remaining amount — as a spoken/displayed dialog.
@available(watchOS 9.0, *)
struct CheckHydrationProgressIntent: AppIntent {

    static var title: LocalizedStringResource = "Check Hydration Progress"
    static var description = IntentDescription("Check how much water you've had today and how much is left.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let (current, goal, remaining) = await MainActor.run {
            let store = HydrationStore.shared
            let c = Int(store.todayTotalML)
            let g = Int(store.cachedGoalML)
            let r = max(0, g - c)
            return (c, g, r)
        }

        if current >= goal {
            return .result(dialog: "You've reached your \(goal) mL goal today! Great job. 🎉")
        } else {
            return .result(dialog: "You've had \(current) mL of your \(goal) mL goal today. \(remaining) mL left.")
        }
    }
}

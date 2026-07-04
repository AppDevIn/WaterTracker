import AppIntents

/// Siri / Shortcuts intent that logs a specified amount of water (mL) via voice,
/// reusing the exact same `HydrationStore.shared.logIntake(_:)` path as manual
/// crown-dial logging — persistence, complication reload, celebration-flag evaluation,
/// and notification rescheduling all fire identically.
@available(watchOS 9.0, *)
struct LogWaterIntent: AppIntent {

    static var title: LocalizedStringResource = "Log Water"
    static var description = IntentDescription("Log a specified amount of water intake in millilitres.")

    @Parameter(
        title: "Amount (mL)",
        requestValueDialog: IntentDialog("How many millilitres of water would you like to log?")
    )
    var amount: Int

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount > 0 else {
            return .result(dialog: "Please specify a positive amount in mL.")
        }

        let (remainingInt, goalMet) = await MainActor.run {
            let store = HydrationStore.shared
            store.logIntake(Double(amount))
            let remaining = max(0, store.cachedGoalML - store.todayTotalML)
            // MLFormatter.safeInt rounds (matches on-screen mL text) rather than truncating.
            return (MLFormatter.safeInt(remaining), remaining <= 0)
        }

        if goalMet {
            return .result(dialog: "Logged \(amount) mL. You've reached your daily goal! 🎉")
        } else {
            return .result(dialog: "Logged \(amount) mL. You have \(remainingInt) mL left today.")
        }
    }
}

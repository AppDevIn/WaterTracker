import AppIntents

/// Registers both water-tracking intents with natural-language trigger phrases
/// so they appear in Siri suggestions and the Shortcuts app without manual user setup.
@available(watchOS 9.0, *)
struct WaterTrackerShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogWaterIntent(),
            phrases: [
                "Log water in \(.applicationName)"
            ],
            shortTitle: "Log Water",
            systemImageName: "drop.fill"
        )
        AppShortcut(
            intent: CheckHydrationProgressIntent(),
            phrases: [
                "How much water do I have left in \(.applicationName)",
                "Check hydration progress in \(.applicationName)"
            ],
            shortTitle: "Hydration Progress",
            systemImageName: "drop.fill"
        )
    }
}

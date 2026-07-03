# WaterTracker – Tech Stack

## Platform

- **watchOS 9.0+** (watch-only, no iPhone companion)
- `WKWatchOnly = YES`
- SwiftUI App lifecycle (`@main` App struct, no WKExtensionDelegate)

## Languages & Frameworks

| Layer | Technology |
|-------|-----------|
| UI | SwiftUI (watchOS) |
| App lifecycle | SwiftUI App protocol |
| Complication | WidgetKit (TimelineProvider) |
| Health data | HealthKit (read-only, `HKQuantityType(.dietaryWater)`) |
| Notifications | UserNotifications (`UNUserNotificationCenter`) |
| Persistence | `UserDefaults(suiteName:)` via App Group |

## Project Tooling

- **XcodeGen** – Xcode project defined as a text-based `project.yml`; run `xcodegen generate` to produce `.xcodeproj`. Keeps git diffs clean and enables agent-driven edits without touching binary plist XML.
- **Xcode 15+** – required for building/running on watchOS Simulator (Apple Watch Series 9 target).
- No CocoaPods, SPM dependencies, or third-party packages.

## Persistence Strategy

- **UserDefaults** with App Group suite `group.com.studises.WaterTracker` shared between the watch app target and the WidgetKit complication extension.
- Three stored scalars: `todayTotalML` (Double), `lastResetDate` (String, ISO date), `cachedGoalML` (Double).
- No Core Data, SwiftData, or SQLite — the data shape is too simple to justify an ORM.

## What This Project Does NOT Have

- No backend / server / cloud sync.
- No iPhone companion app or WatchConnectivity usage.
- No third-party dependencies.
- No SwiftData or Core Data.
- No remote push notifications (local only).
- No unit conversion (mL only, hardcoded).

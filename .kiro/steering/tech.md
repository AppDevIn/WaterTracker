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
| Voice / Shortcuts | AppIntents (LogWaterIntent, CheckHydrationProgressIntent, AppShortcutsProvider) |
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

## Motion & Gesture Sensing

- All motion/gesture-sensing logic uses native CoreMotion types (`CMDeviceMotion`, `CMMotionManager`) — never introduce third-party motion/ML frameworks.
- Gesture classification logic must be extracted into pure, framework-free, unit-testable types in `Shared/` (following the established pattern: `HydrationGoalMath.swift`, `ReminderScheduling.swift`, `HydrationProgressCalculator.swift`) rather than inlined into `CMMotionManager` closure handlers. This ensures multi-phase state machines and rejection heuristics can be tested with synthetic sample sequences without needing real hardware.
- The `CMMotionManager` plumbing layer (`SipDetectionService`) feeds raw sensor values (pitch, rotation-rate magnitude, timestamps) into the pure classifier. UX-level concerns (cooldowns, user prompts, opt-in persistence) stay in the plumbing layer; gesture validation logic stays in the pure type.
- No Core ML models, no third-party ML/motion frameworks, no backend/server component for motion classification. The accuracy ceiling of wrist-based drink detection (~0.59–0.79 F1 in non-lab conditions) makes mandatory user confirmation the correct engineering safeguard, not a more complex model.

# WaterTracker - Technical Design

## 1. Xcode Project Setup (XcodeGen)

The project is defined in `project.yml` at the repo root and generated via `xcodegen generate`.

Key `project.yml` settings:
- `name: WaterTracker`
- Deployment target: watchOS 9.0
- Two targets:
  - **WaterTracker Watch App** - watchOS application, SwiftUI lifecycle, `WKWatchOnly = YES`, bundle ID `com.studises.WaterTracker`.
  - **WaterTrackerComplication** - Widget Extension, bundle ID `com.studises.WaterTracker.WaterTrackerComplication`, embedded in the watch app.
- Both targets share the App Group entitlement `group.com.studises.WaterTracker`.
- The watch app target declares HealthKit capability (`com.apple.developer.healthkit`).
- No external SPM dependencies.

The generated `.xcodeproj` is git-ignored; `project.yml` is the source of truth.

## 2. Data Model & Persistence

### Storage Mechanism

`UserDefaults(suiteName: "group.com.studises.WaterTracker")` - shared between the watch app and the complication extension via an App Group container.

### Stored Keys

| Key | Type | Purpose |
|-----|------|---------|
| `todayTotalML` | Double | Millilitres consumed today |
| `lastResetDate` | String (yyyy-MM-dd) | Calendar date of last midnight reset |
| `cachedGoalML` | Double | Most recently computed/fetched daily goal |
| `todayLogEntries` | Data (JSON-encoded `[HydrationLogEntry]`) | Individual timestamped log entries for today |
| `isGoalManuallySet` | Bool | Whether the user has explicitly set a manual goal (suppresses HealthKit auto-fetch overwrite) |

### HydrationLogEntry

```swift
struct HydrationLogEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let amountML: Double
}
```

A lightweight value type representing a single intake event. Persisted as a JSON-encoded array alongside `todayTotalML` and cleared by the same midnight reset. On decode failure the store silently falls back to `[]` - unlike the force-unwrap on `sharedDefaults` (which guards a configuration invariant that must fail loudly), this protects transient day-scoped data where silent recovery is acceptable.

### History Persistence & Sort-on-Read

Entries are appended in chronological order to keep `HydrationStore` simple (append-only writes). The `HistoryView` sorts entries descending by date at read time (`sorted { $0.date > $1.date }`), avoiding any coupling between the persistence order and the display order. This is efficient for a day-bounded array (typically <20 entries).

### Midnight Reset Logic

Evaluated lazily - not via a background task. Two trigger points:
1. **App foreground** (`scenePhase == .active` or `.onAppear` of `MainTrackingView`).
2. **Complication timeline generation** (top of `TimelineProvider.getTimeline`).

Logic (in `HydrationStore`):
```
let today = formatted(Date())       // "yyyy-MM-dd"
if lastResetDate != today {
    todayTotalML = 0
    todayLogEntries = []
    lastResetDate = today
}
```

### Why Not SwiftData/Core Data

Three scalar values plus a small day-bounded array with no relationships, no cross-day queries, and no migration path - UserDefaults with JSON encoding is the simplest correct choice. The log entries array is bounded by a single day's intake events (typically <20 items), well within UserDefaults performance characteristics.

## 3. HealthKit Goal Approximation

### The Problem

There is no public HealthKit API to read the user's configured water intake goal. `HKActivitySummary` exposes exercise/stand/move goals but not hydration.

### Workaround

`HealthKitGoalService` uses a read-only `HKStatisticsCollectionQuery` over the trailing 14 calendar days of `HKQuantityType(.dietaryWater)` samples:

1. Request authorization with `toShare: []` (empty - never write).
2. Query daily sum statistics for the past 14 days.
3. Compute the average of non-zero days.
4. Round to the nearest 250 mL.
5. If the result is below 500 mL or above 5000 mL, clamp or discard and fall back.
6. **Fallback**: 2000 mL if auth denied, no data, or fewer than 1 day of samples.

The computed goal is cached in `cachedGoalML` (UserDefaults) so the complication can read it without HealthKit access.

### Interface

```swift
final class HealthKitGoalService {
    func fetchGoal() async -> Double   // Returns mL, guaranteed non-zero
}
```

### Free/Personal Team Note

If the HealthKit entitlement cannot be provisioned under a free Apple Developer team, the feature degrades gracefully - the 2000 mL fallback keeps the entire app functional.

## 4. Main Screen SwiftUI Structure

### View Hierarchy

```
MainTrackingView (TabView, .page style)
├── Page 0: WaterWaveView (Home - glanceable visualization)
│   └── TimelineView(.animation) → Canvas
│       ├── Wave layer 1 (cyan→blue gradient, sine-wave surface)
│       ├── Wave layer 2 (lighter, offset phase for organic look)
│       └── Overlay: drop.fill icon + "current / goal mL" text + optional pace status caption
│           └── Pace status: computed via ReminderScheduling.paceStatusDescription (nil when goal met, "X mL behind pace" or "On track")
├── Page 1: LogEntryView (Log - Digital Crown dial entry)
│   ├── Text("Log Water") header
│   ├── Text showing pending amount via MLFormatter
│   ├── Button "Log" → store.logIntake(pendingAmountML), then onLogged()
│   ├── .digitalCrownRotation (0-1000 mL, 25 mL steps, medium sensitivity)
│   ├── .onAppear { crownFocused = true }
│   └── .onDisappear { crownFocused = false }
├── Page 2: HistoryView (History - today's sorted entries)
│   ├── List of entries: time (short) + amount (mL)
│   └── Empty state: "No logs yet"
└── Page 3: SettingsView (Settings - manual goal adjustment)
    ├── Text("Daily Goal") header
    ├── Text showing current dial value via MLFormatter
    ├── Button "Save" → store.setManualGoal(goalAmountML)
    ├── Conditional: if store.isGoalManuallySet:
    │   ├── Button "Use HealthKit Goal" → store.resetToAutoGoal()
    │   └── Caption: "Goal will sync from Health next time you open the app"
    ├── .digitalCrownRotation (500-5000 mL, 250 mL steps, medium sensitivity)
    ├── .onAppear { goalAmountML = store.cachedGoalML; crownFocused = true }
    └── .onDisappear { crownFocused = false }
```

### LogEntryView - Digital Crown Dial

Uses `.digitalCrownRotation` bound to a `@State pendingAmountML` (range 0-1000, step 25, medium sensitivity, haptic feedback enabled). A `@FocusState` boolean ensures the crown is focused immediately on appear (`.onAppear { crownFocused = true }`) so no prior tap is required. On disappear, focus is released to prevent stale crown bindings from interfering with sibling pages in the TabView.

The `onLogged` closure allows the parent (`MainTrackingView`) to navigate back to the Home page (setting `selectedPage = 0`) without the child view needing to know about page indices.

### HistoryView - Today's Log Entries

A simple `List` over `store.todayLogEntries.sorted { $0.date > $1.date }` showing each entry's time (via a private static `DateFormatter`) and amount. Displays "No logs yet" when empty. No NavigationStack chrome - matches the inline-text-header convention used throughout the app.

### WaterWaveView - Animated Liquid Fill

Uses `TimelineView(.animation)` driving a `Canvas` that draws two overlapping sine-wave-based liquid surfaces. The wave phase is derived from `timeline.date.timeIntervalSinceReferenceDate`, eliminating the need for `@State` timers. Water level height equals the progress fraction of the container height. A `RoundedRectangle` clip shape fits the watch screen, and a centred text overlay shows current/goal mL via `MLFormatter`.

An optional `showCelebration: Bool` parameter (default `false`) enables a sparkle overlay - a handful of `Image(systemName: "sparkle")` particles animated with scale, rotation, and opacity using `.animation(.easeInOut.repeatCount(3, autoreverses: true))`. The overlay is controlled by the parent via `store.justReachedGoalToday`.

### Progressive Water Color & Hydration Character

The wave gradient color shifts progressively from light sky-blue (at 0% intake) to deep rich blue (at 100%/goal) using `HydrationColorInterpolation.waterColorComponents(forProgress:)` - a pure, framework-free function in `Shared/` that linearly interpolates RGB channels and clamps progress to [0, 1]. Both wave layers derive their fill from this interpolated color (one slightly lighter for depth).

The SF Symbol `drop.fill` icon is replaced by `HydrationCharacterView` - a custom Bezier teardrop shape filled from the bottom proportional to progress (using the same interpolated color), with an expressive face whose mood reflects hydration state: `.happy` (on track), `.worried` (behind pace, from `isBehindPace: Bool`), or `.celebrating` (goal just reached). A subtle periodic blink animation runs when Reduce Motion is off. Both the progressive color and character face read from the same `progress` and pace-status data already used elsewhere - no new data sources.

### Goal-Reached Celebration State

`HydrationStore.justReachedGoalToday` is a transient (non-persisted, in-memory only) `@Published` flag. `addIntake(_:)` sets it to `true` when `HydrationProgressCalculator.justReachedGoal(previousML:currentML:goalML:)` detects the exact below→at/above transition. `MainTrackingView` uses `.task(id: store.justReachedGoalToday)` to play `WKInterfaceDevice.current().play(.success)` once, wait 2.5 seconds, then call `store.acknowledgeCelebration()` to clear the flag - ensuring the sparkle overlay renders exactly once per goal crossing per day.

`HydrationProgressCalculator.justReachedGoal(previousML:currentML:goalML:)` is the pure-logic helper in `Shared/` that guards: goalML > 0, previousML < goalML, currentML >= goalML. It lives alongside `progressFraction` as framework-free testable logic shared between targets.

### Navigation

A `TabView` with `.page` tab view style provides the standard watchOS swipe-between-pages pattern. Home (index 0) is shown by default. Swiping left reveals the Log page (index 1). Swiping further left reveals the History page (index 2). Swiping once more reveals the Settings page (index 3). After logging, the app auto-returns to Home.

### State Flow

- `HydrationStore` is an `ObservableObject` injected via `.environmentObject`.
- On crown dial + tap Log: `store.logIntake(amount)` → persists total + entry → `WidgetCenter.shared.reloadAllTimelines()` → `NotificationScheduler.shared.refreshForCurrentProgress(...)` → `onLogged()` returns to Home.
- `store.resetIfNewDay()` is triggered in the TabView's `.task` modifier.
- `isGoalManuallySet` (persisted Bool): when `true`, the `.task` block in `WaterTrackerApp` skips overwriting `cachedGoalML` with HealthKit's derived value. `SettingsView.setManualGoal(_:)` sets it; `resetToAutoGoal()` clears it so the next foreground fetch restores automatic behaviour.

## 5. WidgetKit Complication

### Supported Families

`.accessoryCircular`, `.accessoryRectangular`, `.accessoryInline`, `.accessoryCorner`

### TimelineProvider

```swift
struct ComplicationProvider: TimelineProvider {
    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        // 1. Read from shared UserDefaults (App Group)
        // 2. Perform midnight reset check (same logic as app)
        // 3. Create single entry with current progress
        // 4. Set reload policy: .after(Date().addingTimeInterval(60*75)) // ~75 min
        // Primary refresh: app calls reloadAllTimelines() on each log
    }
}
```

### Visual Design per Family

| Family | Content |
|--------|---------|
| `.accessoryCircular` | `Gauge(..., in: 0...goal) { }.gaugeStyle(.accessoryCircularCapacity)` |
| `.accessoryRectangular` | Progress bar + "750 / 2000 mL" text |
| `.accessoryInline` | "💧 750/2000 mL" |
| `.accessoryCorner` | Gauge arc with mL label |

### Data Access

The complication reads **only** from UserDefaults (App Group). It does NOT import HealthKit - the app pre-caches `cachedGoalML` into the shared store.

## 6. Notification Scheduling

### Cadence

Seven fixed slots per day: 08:00, 10:00, 12:00, 14:00, 16:00, 18:00, 20:00.

### Implementation (`NotificationScheduler`)

```swift
final class NotificationScheduler {
    static let shared = NotificationScheduler()

    func requestAuthorization() { ... }   // Called once at app launch

    func refreshForCurrentProgress(_ currentML: Double, goal: Double) {
        // 1. Remove all pending requests with IDs matching "hydration_reminder_*"
        // 2. If currentML >= goal → done (goal met, no more reminders today)
        // 3. For each slot still in the future today:
        //      schedule UNCalendarNotificationTrigger(dateMatching:, repeats: false)
        //      with ID "hydration_reminder_HH:mm"
    }
}
```

### Trigger Type

`UNCalendarNotificationTrigger` with `repeats: false` - rebuilt daily from the app's foreground events and after each log. This avoids stale repeating triggers from previous days.

### Known v1 Limitation

If the app is never opened on a given day, no reminders fire (scheduling is foreground-triggered, not a guaranteed background task). Documented and accepted for v1.

### Actionable Notification Buttons

Every hydration reminder uses the `HYDRATION_REMINDER` notification category registered at launch via `NotificationScheduler.requestAuthorization()`. Three actions are attached:

| Action ID | Title | Behaviour |
|-----------|-------|-----------|
| `LOG_250` | Log 250 mL | Instantiates `HydrationStore`, calls `logIntake(250)` (full persist + complication + reschedule path) |
| `SNOOZE_30` | Snooze 30 min | Calls `NotificationScheduler.shared.scheduleSnoozeReminder()` - a single 1800s one-off trigger with the same category |
| `NOT_NOW` | Not now | No-op (destructive style, just dismisses) |

`NotificationActionHandler` (`WatchAppCore/NotificationActionHandler.swift`) is a `@MainActor` singleton conforming to `UNUserNotificationCenterDelegate`. It is set as the delegate in `WaterTrackerApp.init()` before any notification can arrive. It also implements `willPresent` to show banners when the app is in the foreground.

## 7. Sip Gesture Classification (3-Phase State Machine)

### Architecture

Gesture classification logic is fully extracted from `CMMotionManager` plumbing into a pure, framework-free type (`Shared/SipGestureClassifier.swift`) that operates on plain `Double`/`TimeInterval`/`Date` inputs - following the same pattern as `HydrationGoalMath.swift` and `ReminderScheduling.swift`. This makes multi-phase state machines and rejection heuristics fully unit-testable with synthetic sample sequences, without needing real hardware or CoreMotion imports.

`WatchAppCore/SipDetectionService.swift` owns an instance of `SipGestureClassifier` and feeds it real `CMDeviceMotion` values (pitch from `motion.attitude.pitch`, rotation-rate magnitude from `sqrt(rotationRate.x² + y² + z²)`) inside its `processMotion` handler. The 30-second UX cooldown remains in `SipDetectionService` (it's a prompt-throttle, not gesture-validation logic).

### State Machine

The implementation has just two real phases - `idle` and `dwelling` - not a separate instantaneous "raising" phase. An earlier draft used a single-sample raising phase as a transitional step, but an independent code review pass found this made the gesture fragile against realistic ~6-7Hz sensor noise (a single sample straddling the threshold could sever a real sip), and - more seriously - that a naive "stillness = low rotation-rate right now" check would reject nearly every genuine sip, because lifting the wrist to drink itself produces rotation-rate well above the stillness threshold at the exact moment pitch crosses it (rotation leads position in a real lift). Both are fixed below.

```
┌───────┐   pitch > threshold, stillness OK, no oscillation   ┌──────────┐
│ Idle  │ ───────────────────────────────────────────────────→ │ Dwelling │
└───────┘                                                       └──────────┘
    ↑                                                                │  │
    │                                                                │  │ pitch < threshold, sustained
    │                                                                │  │ past debounce (0.3s)
    │             reject: too long (>4.0s) or high dwell gyro        │  └──────→ dwell 0.8s-4.0s? → CONFIRM (true)
    └────────────────────────────────────────────────────────────────┘         dwell <0.8s? → reject, reset to idle
```

Phases:
1. **Idle** - waiting for a valid raise. A raise (pitch > 0.8 rad) is only accepted if (a) stillness was satisfied *recently* (within a 2.0s grace window ending at or before this sample - not necessarily this exact sample, since the raise's own motion elevates rotation-rate) and (b) fewer than 2 dwell attempts have started in the preceding 5s (oscillation guard).
2. **Dwelling** - pitch sustained above threshold, starting from the very first above-threshold sample. Rejects immediately if duration exceeds 4.0s or rotation-rate exceeds 2.0 rad/s during the hold. A drop below threshold isn't treated as a real return until it has persisted for 0.3s (`returnDebounceDuration`) - tolerating a single noisy dip without severing a genuine sip. Once a genuine return is confirmed, duration is checked against the 0.8s-4.0s bound and the classifier returns `true` exactly once.

### Two correctness fixes from an independent code review pass

- **Stillness grace window, not instant check**: "stillness" is tracked as *the most recent moment a continuous low-rotation-rate period reached 0.5s*, and a raise is valid if that moment was within the last 2.0s - not if rotation happens to be low on the exact sample pitch crosses the threshold (it almost never is, for a real lift).
- **Pitch-aware stillness**: stillness also requires pitch to already be at rest (`pitch <= threshold`), not just low rotation-rate. Without this, a dwell rejected for exceeding the 4.0s max (wrist held up, rotation settled) would look "still" the instant it's rejected and immediately restart a fresh dwell attempt from the tail end of what was really one continuous over-long hold.

### Rejection Criteria

| Criterion | Check point | Rejects |
|-----------|------------|---------|
| Duration too short (< 0.8s) | Genuine return (past debounce) during dwell | Reflex motions, nose scratching |
| Duration too long (> 4.0s) | While still above threshold during dwell | Resting arm up, phone at ear |
| Oscillation guard | Before entering a new dwell | ≥ 2 dwell attempts already started in preceding 5s → waving/typing |
| Pre-raise stillness | Before entering a new dwell | No confirmed stillness period within the last 2.0s → walking/arm swing |
| Dwell rotation-rate | During dwell phase | High rotation-rate magnitude during dwell → brushing teeth, eating |

### Interface

```swift
struct SipGestureClassifier {
    mutating func processSample(pitch: Double, rotationRateMagnitude: Double, timestamp: Date) -> Bool
    mutating func reset()
}
```

### Integration with SipDetectionService

```swift
// Inside SipDetectionService.processMotion(_:):
let pitch = motion.attitude.pitch
let rotMag = sqrt(pow(motion.rotationRate.x, 2) + pow(motion.rotationRate.y, 2) + pow(motion.rotationRate.z, 2))
let now = Date()

if classifier.processSample(pitch: pitch, rotationRateMagnitude: rotMag, timestamp: now) {
    // Full gesture confirmed - apply cooldown then surface prompt
    lastDetectionTime = now
    possibleSipDetected = true
}
```

The public API of `SipDetectionService` (`startMonitoring`, `stopMonitoring`, `possibleSipDetected`, `acknowledgeDetection`, `isEnabled`) remains unchanged - `SipDetectionView.swift` and existing `SipDetectionServiceTests.swift` require no modifications.

## 8. Siri / App Intents Voice Logging

### Overview

The app exposes two `AppIntent` types via Apple's native AppIntents framework (available watchOS 9+, no additional entitlements or capabilities required). Both intents operate on the `HydrationStore.shared` singleton - never a fresh instance - so voice-logged intake is immediately consistent with the in-app UI and complication.

### Intent Types

| Intent | Class | Parameters | Result |
|--------|-------|-----------|--------|
| Log Water | `LogWaterIntent` | `amount: Int` (mL, required) | Dialog confirming logged amount + remaining intake |
| Check Progress | `CheckHydrationProgressIntent` | None | Dialog stating current intake, goal, and remaining (or goal-met acknowledgement) |

### LogWaterIntent

```swift
@MainActor
struct LogWaterIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Water"

    @Parameter(title: "Amount (mL)")
    var amount: Int

    func perform() async throws -> some IntentResult & ProvidesDialog {
        // Validates amount > 0, calls HydrationStore.shared.logIntake(Double(amount)),
        // returns dialog with logged amount and remaining mL.
    }
}
```

### CheckHydrationProgressIntent

```swift
@MainActor
struct CheckHydrationProgressIntent: AppIntent {
    static var title: LocalizedStringResource = "Check Hydration Progress"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        // Reads HydrationStore.shared.todayTotalML and cachedGoalML,
        // returns dialog with current/goal/remaining or goal-met message.
    }
}
```

### AppShortcutsProvider

`WaterTrackerShortcutsProvider` registers both intents with natural-language trigger phrases so they appear in Siri suggestions and the Shortcuts app without manual user setup:

- "Log water in WaterTracker"
- "How much water do I have left in WaterTracker"
- "Check hydration progress in WaterTracker"

Note: parameterized phrases (e.g. "Log \(\.$amount) milliliters") are not supported for raw `Int` parameters - only `AppEntity` and `AppEnum` types can be interpolated into phrases. Siri will prompt for the amount conversationally after the trigger phrase matches.

### Actor Isolation

Both intent types are plain (non-isolated) structs. Their `perform()` methods use `await MainActor.run { ... }` to access `HydrationStore.shared` (which is `@MainActor`). This avoids the `@MainActor`-on-struct approach which conflicts with `AppShortcutsProvider`'s non-isolated static `appShortcuts` property needing to call the intent initializers synchronously.

### File Location

All AppIntents code lives in `WaterTracker Watch App/Intents/` - app-only UI-adjacent code, not shared with the widget extension or tests. No project.yml edits needed (existing natural-directory source globbing picks up new subdirectories automatically).

## 9. Beverage Type Model & Effective Hydration

### DrinkType Enum

```swift
enum DrinkType: String, Codable, CaseIterable {
    case water, coffee, tea, sportsDrink, alcohol

    var displayName: String { ... }          // "Water", "Coffee", "Tea", "Sports Drink", "Alcohol"
    var systemImageName: String { ... }      // SF Symbols per type
    var hydrationMultiplier: Double { ... }  // 1.0 for most, 0.5 for alcohol
}
```

Lives in `Shared/DrinkType.swift` - a pure, framework-free value type with no dependencies, consistent with how `HydrationGoalMath`, `ReminderScheduling`, and `SipGestureClassifier` are placed.

### Effective vs. Raw Amount Split

- **Raw amount** (`HydrationLogEntry.amountML`): what the user reported drinking - stored as-is for History display ("250 mL Coffee").
- **Effective amount** (`rawAmountML * drinkType.hydrationMultiplier`): the net hydration contribution added to `todayTotalML`.

This split means `todayTotalML` accurately reflects net hydration (e.g. 250 mL of alcohol contributes only 125 mL to the daily total), while History shows what the user actually consumed.

### HydrationLogEntry Extension

A `drinkType: DrinkType` field is added to `HydrationLogEntry`. Custom `init(from:)` uses `decodeIfPresent` and defaults to `.water` for backward compatibility with data persisted before this feature.

### HydrationStore Changes

`addIntake(_:drinkType:at:)` gains a `drinkType: DrinkType = .water` parameter. The raw amount is stored in the log entry; `todayTotalML` is incremented by `rawML * drinkType.hydrationMultiplier`. `logIntake(_:drinkType:)` threads through the drink type to `addIntake`.

### LogEntryView Picker

A compact horizontal Picker (segmented or inline wheel) lets the user select a beverage type. Defaults to `.water`. Resets to `.water` after each log. When `.alcohol` is selected, a brief caveat caption is displayed.

### HistoryView

Each row shows the drink type's SF Symbol icon alongside the existing time and raw amount text.

## 10. Accessibility Support

### VoiceOver Strategy

WaterWaveView uses `Canvas`-based rendering which has no inherent accessibility semantics. The entire view is wrapped with `.accessibilityElement(children: .ignore)` and a single combined `.accessibilityLabel` that announces progress as one coherent sentence (e.g. "750 of 2000 millilitres, 38 percent of daily goal, On track"). The label is built from the same `currentML`, `goalML`, and `paceStatusText` values already passed to the view.

Digital Crown dials on the Log and Settings pages use `.accessibilityLabel` on the focusable container and `.accessibilityValue` reflecting the current dialed amount via `MLFormatter`, so VoiceOver announces purpose and value without visual inspection.

History rows use a combined `.accessibilityLabel` per row (e.g. "250 millilitres of Coffee, logged at 3:45 PM") to avoid disconnected fragment reading.

The beverage-type picker items use `.accessibilityLabel(type.displayName)` on each `Image` so VoiceOver reads "Water", "Coffee", etc. instead of the raw SF Symbol name.

### Reduce Motion

`WaterWaveView` reads `@Environment(\.accessibilityReduceMotion)`. When true, the `TimelineView` schedule switches from `.animation` to `.everyMinute` and the phase passed to the wave path is fixed at `0`, producing a static liquid level with no continuous undulation.

`CelebrationSparkleOverlay` reads the same environment value. When reduce motion is on, sparkle particles render at full opacity and default scale with no animation (a static sparkle field rather than pulsing particles).

### Dynamic Type

All user-facing text uses SwiftUI semantic styles (`.headline`, `.title2`, `.caption2`, `.body`, `.footnote`). The one hardcoded `.font(.system(size: 10))` is a decorative sparkle icon glyph in the celebration overlay, intentionally fixed-size.

## 11. Always-On Display Support

### Approach: Extending the Reduce Motion Pattern

Rather than introducing a separate code path, AOD support reuses the existing Reduce Motion static-rendering branch. Both `WaterWaveView` and `HydrationCharacterView` read `@Environment(\.isLuminanceReduced)` and combine it with `accessibilityReduceMotion` into a single `animationsDisabled` derived boolean. All existing `if reduceMotion { ... }` branches are replaced with `if animationsDisabled { ... }`, meaning AOD inherits the same freeze behavior (static wave phase, no blink timer, static celebration particles) for free.

### AOD-Specific Additions (beyond shared animation freeze)

1. **Dimmed flat fill**: When `isLuminanceReduced` is true, the wave canvas renders a single flat color (the progress-interpolated color with RGB components scaled down to ~65% brightness) instead of the two-layer gradient treatment. This produces strong contrast on a dimmed OLED panel without wasting power on subtle gradient rendering.

2. **Celebration overlay suppressed**: The sparkle overlay is hidden entirely when `isLuminanceReduced` is true (not just frozen static like in Reduce Motion) - fine decorative particles don't render meaningfully on a dim display. The character's celebrating mood still conveys goal-reached state via facial expression alone.

3. **Character blink timer suppressed**: `HydrationCharacterView` gates `startBlinkTimer()` on `!(reduceMotion || isLuminanceReduced)` - the blink timer does not start in AOD, same as in Reduce Motion.

### What Remains Visible in AOD

- Current/goal mL text (unchanged, legible)
- Pace status caption (unchanged)
- Hydration character with appropriate mood face (static, no blink)
- Water fill level at correct height (static, flat dimmed color)

## 12. Goal Source Transparency

### Problem

`HealthKitGoalService.fetchGoal()` previously returned a plain `Double` with no way to distinguish a real HealthKit-derived 14-day rolling average from the 2000 mL fallback (used when HealthKit is unavailable, denied, has no data, or encounters an error). The Settings page showed just a number with zero context.

### Solution: GoalFetchResult

```swift
struct GoalFetchResult {
    let goalML: Double
    let isFromHealthKit: Bool
}
```

`fetchGoal()` now returns `GoalFetchResult`. `isFromHealthKit` is `true` only when `queryRollingAverage` succeeds with real computed data - every fallback path (including a new `HealthKitGoalError.calendarCalculationFailed` throw for the previously-silent inline fallback) returns `false`.

### HealthKitGoalError

```swift
enum HealthKitGoalError: Error {
    case calendarCalculationFailed
}
```

The `guard let startDate = ...` inside `queryRollingAverage` now `throw`s this error instead of silently returning `fallbackGoal` - making `fetchGoal()`'s `catch` block the single centralized fallback path, and the `isFromHealthKit` determination always accurate.

### HydrationStore Integration

`isGoalFromHealthKit: Bool` is persisted via the App Group key `isGoalFromHealthKit` and follows these state transitions:

- `applyFetchedGoal(_:)` - sets both `cachedGoalML` and `isGoalFromHealthKit` from the `GoalFetchResult`.
- `setManualGoal(_:)` - sets `isGoalFromHealthKit = false` (manual override is never HealthKit-derived).
- `resetToAutoGoal()` - does NOT set `isGoalFromHealthKit = true`; only clears `isGoalManuallySet`. The next real HealthKit fetch determines the flag.

### Settings UI Captions

| Condition | Caption |
|-----------|---------|
| `isGoalManuallySet` | "Use HealthKit Goal" button + "Goal will sync from Health next time you open the app" (unchanged) |
| `!isGoalManuallySet && isGoalFromHealthKit` | "From your 14-day average (Health)" |
| `!isGoalManuallySet && !isGoalFromHealthKit` | "Default goal - Health data unavailable" |

## 13. Edit and Delete History Entries

### Overview

History entries are editable (tap) and deletable (swipe-to-delete or explicit button in the edit sheet). Both operations adjust `todayTotalML` by the entry's effective (multiplier-applied) amount, never the raw amount - ensuring net hydration accounting stays consistent.

### HydrationStore Methods

Two pure (testable, no side effects) methods mirror the existing `addIntake` pattern:

```swift
func deleteEntry(_ entry: HydrationLogEntry) -> Bool
func updateEntry(_ entry: HydrationLogEntry, newAmountML: Double, newDrinkType: DrinkType) -> Bool
```

Two side-effecting wrappers mirror `logIntake`:

```swift
func deleteLoggedEntry(_ entry: HydrationLogEntry)
func updateLoggedEntry(_ entry: HydrationLogEntry, newAmountML: Double, newDrinkType: DrinkType)
```

Wrappers call WidgetCenter.reloadAllTimelines() and NotificationScheduler.refreshForCurrentProgress(...) only when the pure method returns true.

Neither method modifies `justReachedGoalToday` - edits/deletes are correction flows, not logging flows.

### todayTotalML Adjustment

- Delete: `todayTotalML = max(0, todayTotalML - entry.amountML * entry.drinkType.hydrationMultiplier)`
- Update: `todayTotalML = max(0, todayTotalML - oldEffective + newEffective)` where effective = rawML * multiplier

### Edit UI (EditHistoryEntryView)

A sheet presented on row tap, reusing the same Digital Crown dial + tappable beverage-icon-row pattern from `LogEntryView`. Pre-populated with the entry's current amount and drink type. Contains "Save" and "Delete" buttons. Crown focuses on appear, defocuses on disappear (same pattern as Log/Settings pages).

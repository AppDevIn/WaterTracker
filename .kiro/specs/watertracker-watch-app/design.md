# WaterTracker – Technical Design

## 1. Xcode Project Setup (XcodeGen)

The project is defined in `project.yml` at the repo root and generated via `xcodegen generate`.

Key `project.yml` settings:
- `name: WaterTracker`
- Deployment target: watchOS 9.0
- Two targets:
  - **WaterTracker Watch App** – watchOS application, SwiftUI lifecycle, `WKWatchOnly = YES`, bundle ID `com.studises.WaterTracker`.
  - **WaterTrackerComplication** – Widget Extension, bundle ID `com.studises.WaterTracker.WaterTrackerComplication`, embedded in the watch app.
- Both targets share the App Group entitlement `group.com.studises.WaterTracker`.
- The watch app target declares HealthKit capability (`com.apple.developer.healthkit`).
- No external SPM dependencies.

The generated `.xcodeproj` is git-ignored; `project.yml` is the source of truth.

## 2. Data Model & Persistence

### Storage Mechanism

`UserDefaults(suiteName: "group.com.studises.WaterTracker")` — shared between the watch app and the complication extension via an App Group container.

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

A lightweight value type representing a single intake event. Persisted as a JSON-encoded array alongside `todayTotalML` and cleared by the same midnight reset. On decode failure the store silently falls back to `[]` — unlike the force-unwrap on `sharedDefaults` (which guards a configuration invariant that must fail loudly), this protects transient day-scoped data where silent recovery is acceptable.

### History Persistence & Sort-on-Read

Entries are appended in chronological order to keep `HydrationStore` simple (append-only writes). The `HistoryView` sorts entries descending by date at read time (`sorted { $0.date > $1.date }`), avoiding any coupling between the persistence order and the display order. This is efficient for a day-bounded array (typically <20 entries).

### Midnight Reset Logic

Evaluated lazily — not via a background task. Two trigger points:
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

Three scalar values plus a small day-bounded array with no relationships, no cross-day queries, and no migration path — UserDefaults with JSON encoding is the simplest correct choice. The log entries array is bounded by a single day's intake events (typically <20 items), well within UserDefaults performance characteristics.

## 3. HealthKit Goal Approximation

### The Problem

There is no public HealthKit API to read the user's configured water intake goal. `HKActivitySummary` exposes exercise/stand/move goals but not hydration.

### Workaround

`HealthKitGoalService` uses a read-only `HKStatisticsCollectionQuery` over the trailing 14 calendar days of `HKQuantityType(.dietaryWater)` samples:

1. Request authorization with `toShare: []` (empty — never write).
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

If the HealthKit entitlement cannot be provisioned under a free Apple Developer team, the feature degrades gracefully — the 2000 mL fallback keeps the entire app functional.

## 4. Main Screen SwiftUI Structure

### View Hierarchy

```
MainTrackingView (TabView, .page style)
├── Page 0: WaterWaveView (Home – glanceable visualization)
│   └── TimelineView(.animation) → Canvas
│       ├── Wave layer 1 (cyan→blue gradient, sine-wave surface)
│       ├── Wave layer 2 (lighter, offset phase for organic look)
│       └── Overlay: drop.fill icon + "current / goal mL" text + optional pace status caption
│           └── Pace status: computed via ReminderScheduling.paceStatusDescription (nil when goal met, "X mL behind pace" or "On track")
├── Page 1: LogEntryView (Log – Digital Crown dial entry)
│   ├── Text("Log Water") header
│   ├── Text showing pending amount via MLFormatter
│   ├── Button "Log" → store.logIntake(pendingAmountML), then onLogged()
│   ├── .digitalCrownRotation (0–1000 mL, 25 mL steps, medium sensitivity)
│   ├── .onAppear { crownFocused = true }
│   └── .onDisappear { crownFocused = false }
├── Page 2: HistoryView (History – today's sorted entries)
│   ├── List of entries: time (short) + amount (mL)
│   └── Empty state: "No logs yet"
└── Page 3: SettingsView (Settings – manual goal adjustment)
    ├── Text("Daily Goal") header
    ├── Text showing current dial value via MLFormatter
    ├── Button "Save" → store.setManualGoal(goalAmountML)
    ├── Conditional: if store.isGoalManuallySet:
    │   ├── Button "Use HealthKit Goal" → store.resetToAutoGoal()
    │   └── Caption: "Goal will sync from Health next time you open the app"
    ├── .digitalCrownRotation (500–5000 mL, 250 mL steps, medium sensitivity)
    ├── .onAppear { goalAmountML = store.cachedGoalML; crownFocused = true }
    └── .onDisappear { crownFocused = false }
```

### LogEntryView – Digital Crown Dial

Uses `.digitalCrownRotation` bound to a `@State pendingAmountML` (range 0–1000, step 25, medium sensitivity, haptic feedback enabled). A `@FocusState` boolean ensures the crown is focused immediately on appear (`.onAppear { crownFocused = true }`) so no prior tap is required. On disappear, focus is released to prevent stale crown bindings from interfering with sibling pages in the TabView.

The `onLogged` closure allows the parent (`MainTrackingView`) to navigate back to the Home page (setting `selectedPage = 0`) without the child view needing to know about page indices.

### HistoryView – Today's Log Entries

A simple `List` over `store.todayLogEntries.sorted { $0.date > $1.date }` showing each entry's time (via a private static `DateFormatter`) and amount. Displays "No logs yet" when empty. No NavigationStack chrome — matches the inline-text-header convention used throughout the app.

### WaterWaveView – Animated Liquid Fill

Uses `TimelineView(.animation)` driving a `Canvas` that draws two overlapping sine-wave-based liquid surfaces. The wave phase is derived from `timeline.date.timeIntervalSinceReferenceDate`, eliminating the need for `@State` timers. Water level height equals the progress fraction of the container height. A `RoundedRectangle` clip shape fits the watch screen, and a centred text overlay shows current/goal mL via `MLFormatter`.

An optional `showCelebration: Bool` parameter (default `false`) enables a sparkle overlay — a handful of `Image(systemName: "sparkle")` particles animated with scale, rotation, and opacity using `.animation(.easeInOut.repeatCount(3, autoreverses: true))`. The overlay is controlled by the parent via `store.justReachedGoalToday`.

### Goal-Reached Celebration State

`HydrationStore.justReachedGoalToday` is a transient (non-persisted, in-memory only) `@Published` flag. `addIntake(_:)` sets it to `true` when `HydrationProgressCalculator.justReachedGoal(previousML:currentML:goalML:)` detects the exact below→at/above transition. `MainTrackingView` uses `.task(id: store.justReachedGoalToday)` to play `WKInterfaceDevice.current().play(.success)` once, wait 2.5 seconds, then call `store.acknowledgeCelebration()` to clear the flag — ensuring the sparkle overlay renders exactly once per goal crossing per day.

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

The complication reads **only** from UserDefaults (App Group). It does NOT import HealthKit — the app pre-caches `cachedGoalML` into the shared store.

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

`UNCalendarNotificationTrigger` with `repeats: false` — rebuilt daily from the app's foreground events and after each log. This avoids stale repeating triggers from previous days.

### Known v1 Limitation

If the app is never opened on a given day, no reminders fire (scheduling is foreground-triggered, not a guaranteed background task). Documented and accepted for v1.

### Actionable Notification Buttons

Every hydration reminder uses the `HYDRATION_REMINDER` notification category registered at launch via `NotificationScheduler.requestAuthorization()`. Three actions are attached:

| Action ID | Title | Behaviour |
|-----------|-------|-----------|
| `LOG_250` | Log 250 mL | Instantiates `HydrationStore`, calls `logIntake(250)` (full persist + complication + reschedule path) |
| `SNOOZE_30` | Snooze 30 min | Calls `NotificationScheduler.shared.scheduleSnoozeReminder()` — a single 1800s one-off trigger with the same category |
| `NOT_NOW` | Not now | No-op (destructive style, just dismisses) |

`NotificationActionHandler` (`WatchAppCore/NotificationActionHandler.swift`) is a `@MainActor` singleton conforming to `UNUserNotificationCenterDelegate`. It is set as the delegate in `WaterTrackerApp.init()` before any notification can arrive. It also implements `willPresent` to show banners when the app is in the foreground.

## 7. Sip Gesture Classification (3-Phase State Machine)

### Architecture

Gesture classification logic is fully extracted from `CMMotionManager` plumbing into a pure, framework-free type (`Shared/SipGestureClassifier.swift`) that operates on plain `Double`/`TimeInterval`/`Date` inputs — following the same pattern as `HydrationGoalMath.swift` and `ReminderScheduling.swift`. This makes multi-phase state machines and rejection heuristics fully unit-testable with synthetic sample sequences, without needing real hardware or CoreMotion imports.

`WatchAppCore/SipDetectionService.swift` owns an instance of `SipGestureClassifier` and feeds it real `CMDeviceMotion` values (pitch from `motion.attitude.pitch`, rotation-rate magnitude from `sqrt(rotationRate.x² + y² + z²)`) inside its `processMotion` handler. The 30-second UX cooldown remains in `SipDetectionService` (it's a prompt-throttle, not gesture-validation logic).

### State Machine

```
┌───────┐  pitch > threshold   ┌─────────┐   pitch > threshold   ┌──────────┐   pitch < threshold   ┌───────────┐
│ Idle  │ ──────────────────→  │ Raising │  ────────────────────→ │ Dwelling │ ────────────────────→ │ Returning │
│(rest) │                      │         │   (enters dwell)       │          │   (return detected)   │ → CONFIRM │
└───────┘                      └─────────┘                        └──────────┘                       └───────────┘
    ↑                              │ ↑                                │                                    │
    │         pitch < threshold    │ │  reject (oscillation,          │  reject (too short,                │
    │         (too soon, no dwell) │ │   no stillness)                │   too long, high gyro)             │
    └──────────────────────────────┘ └────────────────────────────────┘                                    │
    ↑                                                                                                      │
    └──────────────────────────────────────────── reset to idle ───────────────────────────────────────────┘
```

Phases:
1. **Idle** — waiting for a valid raise. Requires low rotation-rate magnitude for ≥ 0.5s immediately before any raise is considered valid (stillness window).
2. **Raising** — pitch has climbed past the threshold (~0.8 rad). Transition is immediate on the sample that crosses the threshold; prior samples are used to validate the stillness requirement.
3. **Dwelling** — pitch sustained above threshold. Duration bounds: 0.8s–4.0s. If dwell exceeds 4.0s the candidate is rejected (non-sip hold). Excessive rotation-rate magnitude during dwell also rejects (e.g. brushing teeth has high oscillation while arm is raised).
4. **Returning** — pitch drops back below threshold. If the dwell was within bounds, all rejection criteria passed, the classifier returns `true` exactly once (confirmed sip).

### Rejection Criteria (checked at phase transitions)

| Criterion | Check point | Rejects |
|-----------|------------|---------|
| Duration too short (< 0.8s) | Pitch drops below threshold during dwell | Reflex motions, nose scratching |
| Duration too long (> 4.0s) | Pitch stays above threshold beyond max | Resting arm up, phone at ear |
| Oscillation guard | Before entering raise phase | > 2 raise/lower transitions in preceding 5s → waving/typing |
| Pre-raise stillness | Before entering raise phase | < 0.5s of low rotation-rate magnitude → walking/arm swing |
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
    // Full gesture confirmed — apply cooldown then surface prompt
    lastDetectionTime = now
    possibleSipDetected = true
}
```

The public API of `SipDetectionService` (`startMonitoring`, `stopMonitoring`, `possibleSipDetected`, `acknowledgeDetection`, `isEnabled`) remains unchanged — `SipDetectionView.swift` and existing `SipDetectionServiceTests.swift` require no modifications.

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

### Midnight Reset Logic

Evaluated lazily — not via a background task. Two trigger points:
1. **App foreground** (`scenePhase == .active` or `.onAppear` of `MainTrackingView`).
2. **Complication timeline generation** (top of `TimelineProvider.getTimeline`).

Logic (in `HydrationStore`):
```
let today = formatted(Date())       // "yyyy-MM-dd"
if lastResetDate != today {
    todayTotalML = 0
    lastResetDate = today
}
```

### Why Not SwiftData/Core Data

Three scalar values with no relationships, no queries, and no migration path — UserDefaults is the simplest correct choice.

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
│       └── Overlay: drop.fill icon + "current / goal mL" text
└── Page 1: LogPageView (Log – preset intake buttons)
    ├── Text("Log Water") header
    ├── Button "100 mL" → store.logIntake(100)
    ├── Button "250 mL" → store.logIntake(250)
    └── Button "500 mL" → store.logIntake(500)
```

### WaterWaveView – Animated Liquid Fill

Uses `TimelineView(.animation)` driving a `Canvas` that draws two overlapping sine-wave-based liquid surfaces. The wave phase is derived from `timeline.date.timeIntervalSinceReferenceDate`, eliminating the need for `@State` timers. Water level height equals the progress fraction of the container height. A `RoundedRectangle` clip shape fits the watch screen, and a centred text overlay shows current/goal mL via `MLFormatter`.

### Navigation

A `TabView` with `.page` tab view style provides the standard watchOS swipe-between-pages pattern. Home (index 0) is shown by default. Swiping left reveals the Log page (index 1).

### State Flow

- `HydrationStore` is an `ObservableObject` injected via `.environmentObject`.
- On preset button tap: `store.logIntake(amount)` → persists → `WidgetCenter.shared.reloadAllTimelines()` → `NotificationScheduler.shared.refreshForCurrentProgress(...)`.
- `store.resetIfNewDay()` is triggered in the TabView's `.task` modifier.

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

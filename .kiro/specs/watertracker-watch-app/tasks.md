# WaterTracker – Implementation Tasks

Each task is a discrete unit of work an engineer or AI agent can execute in order. Check off tasks as they are completed. Requirements references use IDs from `requirements.md`.

---

## Task 1: XcodeGen Project Scaffold

**Satisfies**: All requirements (project foundation)

- [x] Create `project.yml` at repo root defining:
  - Project name `WaterTracker`, watchOS 9.0 deployment target.
  - Target `WaterTracker Watch App`: watchOS application, SwiftUI lifecycle, `WKWatchOnly = YES`, bundle ID `com.studises.WaterTracker`, HealthKit + App Group entitlements.
  - Target `WaterTrackerComplication`: Widget Extension, bundle ID `com.studises.WaterTracker.WaterTrackerComplication`, App Group entitlement, embedded in the watch app.
  - App Group: `group.com.studises.WaterTracker` for both targets.
- [x] Create entitlements files for both targets (`WaterTracker Watch App.entitlements`, `WaterTrackerComplication.entitlements`).
- [x] Create minimal `Info.plist` for the watch app target with `WKWatchOnly = YES`.
- [x] Create stub `WaterTrackerApp.swift` (`@main` App struct with empty `WindowGroup`).
- [x] Create stub `WaterTrackerComplicationBundle.swift` (`@main` WidgetBundle).
- [x] Add `.gitignore` entry for `*.xcodeproj` and standard Xcode ignores.
- [x] Run `xcodegen generate` and verify `.xcodeproj` is produced without errors.

---

## Task 2: Data Layer (HydrationStore + AppGroupConstants)

**Satisfies**: REQ-3 (local persistence, midnight reset)

- [x] Create `Support/AppGroupConstants.swift` with the suite name (`group.com.studises.WaterTracker`) and UserDefaults key constants (`todayTotalML`, `lastResetDate`, `cachedGoalML`).
- [x] Create `Support/MLFormatter.swift` with a helper that formats a Double as `"<int> mL"` (e.g. `750 mL`).
- [x] Create `Models/HydrationStore.swift`:
  - `@Observable` class (or `ObservableObject` if targeting older toolchain).
  - Properties: `todayTotalML`, `lastResetDate`, `cachedGoalML` (backed by shared UserDefaults).
  - `func logIntake(_ ml: Double)` — adds to `todayTotalML`, persists, calls `WidgetCenter.shared.reloadAllTimelines()`.
  - `func resetIfNewDay()` — compares `lastResetDate` to today; resets `todayTotalML` to 0 if different.
  - Initialiser reads current values from UserDefaults and calls `resetIfNewDay()`.

---

## Task 3: Main View (Two-Page Swipeable UI with Water Wave Visualization)

**Satisfies**: REQ-1 (preset-button logging), REQ-6 (mL-only), REQ-7 (two-page swipeable scope)

- [x] Create `Views/WaterWaveView.swift`:
  - Accepts `progress: Double` (0.0–1.0) and `currentML: Double`, `goalML: Double`.
  - Uses `TimelineView(.animation)` driving a `Canvas` to draw two overlapping sine-wave-based liquid surfaces with continuous horizontal animation.
  - Blue gradient fill (cyan to blue), water level height equals progress fraction of container height.
  - `RoundedRectangle` clip shape, centred overlay showing `drop.fill` icon + "current / goal mL" text via `MLFormatter`.
- [x] Create `Views/MainTrackingView.swift`:
  - Reads `HydrationStore` from environment.
  - Uses `TabView` with `.page` tab view style for two-page swipeable layout.
  - Page 0 (Home): `WaterWaveView` filling the screen as a glanceable visualization.
  - Page 1 (Log): `LogPageView` with preset serving-size buttons (100 mL, 250 mL, 500 mL) that call `store.logIntake(amount)` on tap.
  - Calls `store.resetIfNewDay()` and notification refresh in `.task` on the TabView.
- [x] Update `WaterTrackerApp.swift` to inject `HydrationStore` into the environment and present `MainTrackingView`.

---

## Task 4: HealthKit Goal Service

**Satisfies**: REQ-2 (HealthKit goal read, never write)

- [x] Create `Services/HealthKitGoalService.swift`:
  - `func requestAuthorization() async` — requests read-only access for `HKQuantityType(.dietaryWater)`, `toShare: []`.
  - `func fetchGoal() async -> Double` — queries 14-day rolling average of daily dietary water totals, rounds to nearest 250 mL, returns result. Falls back to 2000 mL if denied/no data/error.
  - Caches result into `cachedGoalML` in shared UserDefaults.
- [x] Integrate into app startup: call `requestAuthorization()` then `fetchGoal()` on first launch / foreground, update `HydrationStore.cachedGoalML`.
- [x] Add `#if DEBUG` seeding helper that writes sample `dietaryWater` quantities to HealthKit for Simulator testing.

---

## Task 5: Complication Target (WidgetKit)

**Satisfies**: REQ-4 (WidgetKit complication display)

- [x] Create `WaterTrackerComplication/ComplicationProvider.swift`:
  - Conforms to `TimelineProvider`.
  - `getTimeline`: reads `todayTotalML` and `cachedGoalML` from shared UserDefaults, performs midnight reset check, creates a single `ComplicationEntry`, sets `.after(...)` policy (~75 min).
  - `getSnapshot`: returns a sample entry for preview.
  - `placeholder`: returns a static placeholder entry.
- [x] Create `WaterTrackerComplication/ComplicationEntryView.swift`:
  - Switches on widget family to render appropriate UI:
    - `.accessoryCircular`: `Gauge` with `.accessoryCircularCapacity` style.
    - `.accessoryRectangular`: progress bar + text.
    - `.accessoryInline`: "💧 750/2000 mL" text.
    - `.accessoryCorner`: gauge arc with label.
- [x] Create `WaterTrackerComplication/WaterTrackerComplication.swift`:
  - `Widget` definition with `supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])`.
- [x] Ensure `WaterTrackerComplicationBundle.swift` includes the widget.
- [x] Verify complication reads only from UserDefaults (no HealthKit import in this target).

---

## Task 6: Notification Scheduling

**Satisfies**: REQ-5 (local notification reminders)

- [x] Create `Services/NotificationScheduler.swift`:
  - `static let shared` singleton.
  - `func requestAuthorization()` — requests alert + sound permission.
  - `func refreshForCurrentProgress(_ currentML: Double, goal: Double)`:
    - Removes all pending `hydration_reminder_*` requests.
    - If `currentML >= goal` → returns (goal met, no reminders needed).
    - Schedules `UNCalendarNotificationTrigger(repeats: false)` for each remaining future slot today (08, 10, 12, 14, 16, 18, 20).
    - Request IDs: `"hydration_reminder_08:00"`, etc.
- [x] Call `requestAuthorization()` from `WaterTrackerApp.swift` on first appear.
- [x] Call `refreshForCurrentProgress(...)` from `HydrationStore.logIntake(_:)` and from `MainTrackingView.onAppear`.
- [x] Add `#if DEBUG` helper that swaps in `UNTimeIntervalNotificationTrigger` (short interval) for testing delivery in Simulator.

---

## Task 7: Manual Integration Test Pass

**Satisfies**: All requirements (end-to-end validation)

- [ ] Build `WaterTracker Watch App` scheme on watchOS Simulator (Apple Watch Series 9).
- [ ] Verify: HealthKit auth prompt appears on first launch; denying still shows 2000 mL goal.
- [ ] Verify: Digital Crown dials in 25 mL steps immediately on appear (no prior tap needed).
- [ ] Verify: Tapping "Log" increments ring, persists across app relaunch.
- [ ] Verify: Complication on watch face reflects logged progress and updates after each log.
- [ ] Verify: Tapping complication opens the app.
- [ ] Verify: Advancing Simulator date past midnight resets the ring to zero.
- [ ] Verify: Logging past goal cancels remaining notification requests (inspect via `getPendingNotificationRequests()`).
- [ ] Verify: HealthKit denied → app fully functional on 2000 mL fallback.
- [ ] Fix any issues found during this pass and re-verify.

---

## Task 8: Crown-Dial Logging + Auto-Return-Home + Same-Day History

**Satisfies**: REQ-1, REQ-7, REQ-8

- [x] Create `WatchAppCore/HydrationLogEntry.swift` — Codable/Identifiable/Equatable struct with id, date, amountML.
- [x] Add `todayLogEntries` key to `Shared/AppGroupConstants.swift`.
- [x] Update `WatchAppCore/HydrationStore.swift`:
  - Add `@Published var todayLogEntries: [HydrationLogEntry]` with JSON encode/decode persistence.
  - Add defaulted `date` parameter to `addIntake(_:at:)`, append entry on success.
  - Clear `todayLogEntries` in `resetIfNewDay()` alongside `todayTotalML`.
- [x] Create `WaterTracker Watch App/Views/LogEntryView.swift` — Digital Crown dial (0–1000 mL, 25 mL steps), auto-focus on appear, defocus on disappear, Log button calls `onLogged()` to return home.
- [x] Create `WaterTracker Watch App/Views/HistoryView.swift` — sorted List of today's entries (most recent first), empty state, static DateFormatter, no NavigationStack.
- [x] Update `WaterTracker Watch App/Views/MainTrackingView.swift` — three-page TabView (Home, LogEntry, History), delete old LogPageView.
- [x] Create `WaterTrackerTests/HydrationLogEntryTests.swift` — Codable round-trip test.
- [x] Update `WaterTrackerTests/HydrationStoreTests.swift` — clear todayLogEntries in setUp, test entry append on success, no append on zero/negative, call-order preservation, persistence across instances, resetIfNewDay clears/preserves entries.
- [ ] Manual verification: crown works immediately when swiping to Log with no prior tap; tapping Log returns to Home; History shows new entry at top with correct time; no stale crown focus/value when swiping between Log and History; midnight reset clears both total and history.

---

## Task 9: Goal-Reached Celebration

**Satisfies**: REQ-1 (goal-reached celebration visual + haptic)

- [x] Add `static func justReachedGoal(previousML:currentML:goalML:) -> Bool` to `Shared/HydrationProgressCalculator.swift` — pure-logic helper, returns true only on below→at/above transition, false if goal ≤ 0.
- [x] Add `@Published var justReachedGoalToday: Bool` (transient, non-persisted) to `WatchAppCore/HydrationStore.swift`.
- [x] Update `addIntake(_:at:)` to set `justReachedGoalToday = true` when `justReachedGoal(...)` detects the crossing.
- [x] Add `acknowledgeCelebration()` method to clear the flag.
- [x] Add `showCelebration: Bool` parameter to `WaterWaveView` with `CelebrationSparkleOverlay` (SF Symbol `sparkle` particles, animated scale/rotation/opacity).
- [x] Wire in `MainTrackingView`: pass `store.justReachedGoalToday` to `WaterWaveView`, use `.task(id:)` to play `WKInterfaceDevice.current().play(.success)` haptic and auto-dismiss after 2.5s.
- [x] Add `justReachedGoal` unit tests to `WaterTrackerTests/HydrationProgressCalculatorTests.swift`.
- [x] Add celebration flag tests to `WaterTrackerTests/HydrationStoreTests.swift` (via `addIntake`, no WidgetKit/notification side effects).
- [ ] Manual verification: log enough to cross the goal, confirm sparkle + haptic fire once; log again while already at/above goal, confirm no re-trigger; advance past midnight and log to a fresh goal-crossing, confirm it fires again for the new day.

---

## Task 10: Manual Goal Override via Settings Page

**Satisfies**: REQ-9 (manual goal override), REQ-7 (four-page swipeable scope)

- [x] Add `isGoalManuallySet` key to `Shared/AppGroupConstants.swift`.
- [x] Add `@Published var isGoalManuallySet: Bool` (persisted) to `WatchAppCore/HydrationStore.swift`.
- [x] Add `func setManualGoal(_ ml: Double)` — sets `cachedGoalML` and `isGoalManuallySet = true`.
- [x] Add `func resetToAutoGoal()` — clears `isGoalManuallySet`, leaves `cachedGoalML` as-is.
- [x] Update `WaterTrackerApp.swift` `.task` block — guard HealthKit goal overwrite with `!store.isGoalManuallySet`.
- [x] Create `WaterTracker Watch App/Views/SettingsView.swift` — Digital Crown dial (500–5000 mL, 250 mL steps), "Save" button, conditional "Use HealthKit Goal" button + caption.
- [x] Update `MainTrackingView.swift` — add `SettingsView` as page 3 (tag 3) in TabView.
- [x] Add unit tests in `WaterTrackerTests/HydrationStoreTests.swift` — setManualGoal persists, resetToAutoGoal clears flag but preserves cachedGoalML, persistence survives new instance.
- [x] Update `requirements.md` (REQ-7 → four-page, add REQ-9), `design.md` (view hierarchy, stored keys, navigation, state flow), `tasks.md` (this task), `product.md` (four-page scope).
- [ ] Manual verification: crown dials immediately on Settings appear; Save persists goal; subsequent app launch doesn't overwrite manual goal; "Use HealthKit Goal" clears flag; no stale crown focus when swiping between pages.

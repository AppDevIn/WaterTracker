# WaterTracker - Implementation Tasks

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
  - `func logIntake(_ ml: Double)` - adds to `todayTotalML`, persists, calls `WidgetCenter.shared.reloadAllTimelines()`.
  - `func resetIfNewDay()` - compares `lastResetDate` to today; resets `todayTotalML` to 0 if different.
  - Initialiser reads current values from UserDefaults and calls `resetIfNewDay()`.

---

## Task 3: Main View (Two-Page Swipeable UI with Water Wave Visualization)

**Satisfies**: REQ-1 (preset-button logging), REQ-6 (mL-only), REQ-7 (two-page swipeable scope)

- [x] Create `Views/WaterWaveView.swift`:
  - Accepts `progress: Double` (0.0-1.0) and `currentML: Double`, `goalML: Double`.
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
  - `func requestAuthorization() async` - requests read-only access for `HKQuantityType(.dietaryWater)`, `toShare: []`.
  - `func fetchGoal() async -> Double` - queries 14-day rolling average of daily dietary water totals, rounds to nearest 250 mL, returns result. Falls back to 2000 mL if denied/no data/error.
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
  - `func requestAuthorization()` - requests alert + sound permission.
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

- [x] Create `WatchAppCore/HydrationLogEntry.swift` - Codable/Identifiable/Equatable struct with id, date, amountML.
- [x] Add `todayLogEntries` key to `Shared/AppGroupConstants.swift`.
- [x] Update `WatchAppCore/HydrationStore.swift`:
  - Add `@Published var todayLogEntries: [HydrationLogEntry]` with JSON encode/decode persistence.
  - Add defaulted `date` parameter to `addIntake(_:at:)`, append entry on success.
  - Clear `todayLogEntries` in `resetIfNewDay()` alongside `todayTotalML`.
- [x] Create `WaterTracker Watch App/Views/LogEntryView.swift` - Digital Crown dial (0-1000 mL, 25 mL steps), auto-focus on appear, defocus on disappear, Log button calls `onLogged()` to return home.
- [x] Create `WaterTracker Watch App/Views/HistoryView.swift` - sorted List of today's entries (most recent first), empty state, static DateFormatter, no NavigationStack.
- [x] Update `WaterTracker Watch App/Views/MainTrackingView.swift` - three-page TabView (Home, LogEntry, History), delete old LogPageView.
- [x] Create `WaterTrackerTests/HydrationLogEntryTests.swift` - Codable round-trip test.
- [x] Update `WaterTrackerTests/HydrationStoreTests.swift` - clear todayLogEntries in setUp, test entry append on success, no append on zero/negative, call-order preservation, persistence across instances, resetIfNewDay clears/preserves entries.
- [ ] Manual verification: crown works immediately when swiping to Log with no prior tap; tapping Log returns to Home; History shows new entry at top with correct time; no stale crown focus/value when swiping between Log and History; midnight reset clears both total and history.

---

## Task 9: Goal-Reached Celebration

**Satisfies**: REQ-1 (goal-reached celebration visual + haptic)

- [x] Add `static func justReachedGoal(previousML:currentML:goalML:) -> Bool` to `Shared/HydrationProgressCalculator.swift` - pure-logic helper, returns true only on below→at/above transition, false if goal ≤ 0.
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
- [x] Add `func setManualGoal(_ ml: Double)` - sets `cachedGoalML` and `isGoalManuallySet = true`.
- [x] Add `func resetToAutoGoal()` - clears `isGoalManuallySet`, leaves `cachedGoalML` as-is.
- [x] Update `WaterTrackerApp.swift` `.task` block - guard HealthKit goal overwrite with `!store.isGoalManuallySet`.
- [x] Create `WaterTracker Watch App/Views/SettingsView.swift` - Digital Crown dial (500-5000 mL, 250 mL steps), "Save" button, conditional "Use HealthKit Goal" button + caption.
- [x] Update `MainTrackingView.swift` - add `SettingsView` as page 3 (tag 3) in TabView.
- [x] Add unit tests in `WaterTrackerTests/HydrationStoreTests.swift` - setManualGoal persists, resetToAutoGoal clears flag but preserves cachedGoalML, persistence survives new instance.
- [x] Update `requirements.md` (REQ-7 → four-page, add REQ-9), `design.md` (view hierarchy, stored keys, navigation, state flow), `tasks.md` (this task), `product.md` (four-page scope).
- [ ] Manual verification: crown dials immediately on Settings appear; Save persists goal; subsequent app launch doesn't overwrite manual goal; "Use HealthKit Goal" clears flag; no stale crown focus when swiping between pages.

---

## Task 11: Pace-Aware Smart Reminder Timing

**Satisfies**: REQ-5 (pace-aware reminders)

Built via a `kiro-cli` agent running concurrently with Task 12, with disjoint file ownership (this task owned `Shared/ReminderScheduling.swift`, `WatchAppCore/NotificationScheduler.swift`, `WatchAppCore/HydrationStore.swift`, `Shared/AppGroupConstants.swift`) to avoid concurrent-edit collisions on shared files.

- [x] Add `lastLogDate` key to `Shared/AppGroupConstants.swift`.
- [x] Add `@Published var lastLogDate: Date?` (persisted) to `WatchAppCore/HydrationStore.swift`; set on every successful `addIntake`; cleared on midnight reset.
- [x] Add `HydrationProgressCalculator`-style pure functions to `Shared/ReminderScheduling.swift`: `expectedIntake`, `isBehindPace`, `nextReminderDelay`.
- [x] Replace `NotificationScheduler`'s fixed 7-slot schedule with a single dynamically-timed `UNTimeIntervalNotificationTrigger`, recomputed via `nextReminderDelay` on every foreground/log.
- [x] Add unit tests to `WaterTrackerTests/ReminderSchedulingTests.swift` covering pace math edge cases (wake/sleep boundaries, zero/negative goal, degenerate wake>=sleep).
- [x] Integration: fixed the `refreshForCurrentProgress` call site in `MainTrackingView.swift` to pass the new `lastLogDate` parameter (done post-merge, by design, since the concurrent sip-detection agent could not safely touch this file).
- [x] Update `requirements.md` (REQ-5 rewritten for pace-aware timing), this task file.

---

## Task 12: Experimental Opt-In Sip Detection

**Satisfies**: REQ-10 (experimental sip detection), REQ-7 (five-page swipeable scope)

Built via a `kiro-cli` agent running concurrently with Task 11. Scoped to entirely new files plus one additive `Info.plist` key, specifically to avoid any file collision with the concurrent reminders work.

- [x] Create `WatchAppCore/SipDetectionService.swift` - `CMMotionManager`-based wrist-tilt heuristic (threshold + sustained-duration + cooldown, not ML), opt-in via a device-local `UserDefaults.standard` preference (not the App Group, since it's a UI preference, not hydration data).
- [x] Create `WaterTracker Watch App/Views/SipDetectionView.swift` - toggle, explanatory caption, and an `.alert` confirmation prompt that calls the existing `store.logIntake(_:)` on confirm (never auto-logs).
- [x] Add `NSMotionUsageDescription` to `WaterTracker Watch App/Info.plist`.
- [x] Add unit tests to `WaterTrackerTests/SipDetectionServiceTests.swift` covering the safely-testable parts (toggle persistence, `acknowledgeDetection` reset) - the CMMotionManager heuristic itself is not unit-testable without real hardware.
- [x] Integration: wired `SipDetectionView` into `MainTrackingView.swift` as page 4 (done post-merge, per the file-ownership plan).
- [x] Update `requirements.md` (REQ-7 → five-page, add REQ-10), this task file.
- [ ] Manual verification (requires physical hardware - CMMotionManager returns no data in Simulator): enabling the toggle starts monitoring; a real drinking motion triggers the confirmation prompt within a reasonable window; confirming logs exactly 250 mL via the normal `logIntake` path; disabling stops monitoring; leaving the page stops monitoring regardless of toggle state.

---

## Task 13: 3-Phase Sip Gesture Classifier (Pure-Logic Extraction)

**Satisfies**: REQ-10 (multi-phase gesture classification with rejection criteria)

- [x] Update `.kiro/specs/watertracker-watch-app/requirements.md` REQ-10 - add EARS-format bullets for 3-phase state machine, rejection criteria (duration bounds, oscillation guard, pre-raise stillness, dwell rotation-rate), document ML classifier rejection rationale.
- [x] Update `.kiro/specs/watertracker-watch-app/design.md` - add section 7 describing `SipGestureClassifier` architecture, state machine, rejection table, interface, and integration with `SipDetectionService`.
- [x] Update `.kiro/steering/tech.md` - add motion/gesture-sensing architectural constraints section.
- [x] Create `Shared/SipGestureClassifier.swift` - pure, framework-free struct implementing the 3-phase state machine (idle → raising → dwelling → returning → confirmed), with configurable thresholds for pitch, dwell duration bounds, pre-raise stillness window, oscillation guard, and dwell rotation-rate rejection.
- [x] Update `WatchAppCore/SipDetectionService.swift` - replace inline pitch-threshold logic with a `SipGestureClassifier` instance, feed it `(pitch, rotationRateMagnitude, timestamp)` from `CMDeviceMotion`, keep same public API unchanged.
- [x] Create `WaterTrackerTests/SipGestureClassifierTests.swift` - synthetic sample sequences testing: valid sip (confirm), too-short dwell (reject), too-long dwell (reject), oscillation/waving (reject), no pre-raise stillness (reject), pitch stays up forever (reject), multiple valid sips in sequence (confirm each independently).
- [x] Verify build passes (`xcodegen generate` + `xcodebuild build`).
- [x] Verify all tests pass (`xcodebuild test`).
- [ ] Manual verification (requires physical hardware): confirm the classifier doesn't regress existing sip detection behavior - valid drinking motion still triggers the prompt; common false-positive scenarios (scratching face, waving, walking) no longer trigger.

---

## Task 14: Siri / App Intents Voice Logging

**Satisfies**: REQ-11 (voice logging and progress query via Siri/Shortcuts)

- [x] Update `.kiro/specs/watertracker-watch-app/requirements.md` - add REQ-11 in EARS format covering LogWaterIntent, CheckHydrationProgressIntent, shared singleton requirement, and AppShortcutsProvider.
- [x] Update `.kiro/specs/watertracker-watch-app/design.md` - add section 8 describing AppIntents architecture, intent types, actor isolation, and file location.
- [x] Update `.kiro/steering/tech.md` - add AppIntents to the Languages & Frameworks table.
- [x] Create `WaterTracker Watch App/Intents/LogWaterIntent.swift` - `@MainActor` AppIntent with `@Parameter` amount (Int), validates > 0, calls `HydrationStore.shared.logIntake(Double(amount))`, returns dialog with logged amount and remaining.
- [x] Create `WaterTracker Watch App/Intents/CheckHydrationProgressIntent.swift` - `@MainActor` AppIntent with no parameters, reads `HydrationStore.shared` state, returns dialog with current/goal/remaining or goal-met message.
- [x] Create `WaterTracker Watch App/Intents/WaterTrackerShortcutsProvider.swift` - `AppShortcutsProvider` registering both intents with natural-language trigger phrases.
- [x] Verify build passes (`xcodegen generate` + `xcodebuild build`) - no project.yml edits needed (natural-directory source globbing).
- [x] Verify all existing tests still pass (`xcodebuild test`) - no new tests needed (intents are thin wrappers calling already-tested `HydrationStore` methods).
- [ ] Manual verification: invoke "Log water in WaterTracker" via Siri on a real device or Simulator Siri; confirm dialog response; verify complication updates; invoke "Check hydration progress in WaterTracker" and confirm accurate remaining-intake dialog.

---

## Task 15: Beverage Type Logging with Net Hydration Multipliers

**Satisfies**: REQ-12 (beverage type logging with hydration multipliers)

- [x] Update `.kiro/specs/watertracker-watch-app/requirements.md` - add REQ-12 in EARS format covering DrinkType enum, multiplier table with evidence-based reasoning, effective vs. raw amount split, backward-compatible decode, beverage picker, history icons, alcohol caveat.
- [x] Update `.kiro/specs/watertracker-watch-app/design.md` - add section 9 describing DrinkType model, effective vs. raw amount architecture, HydrationLogEntry extension, HydrationStore changes, LogEntryView picker, and HistoryView icon display.
- [x] Create `Shared/DrinkType.swift` - pure, framework-free `enum DrinkType: String, Codable, CaseIterable` with `displayName`, `systemImageName`, and `hydrationMultiplier` computed properties.
- [x] Update `WatchAppCore/HydrationLogEntry.swift` - add `drinkType: DrinkType` field with custom `init(from:)` using `decodeIfPresent` defaulting to `.water` for backward compatibility.
- [x] Update `WatchAppCore/HydrationStore.swift` - add `drinkType: DrinkType = .water` parameter to `addIntake` and `logIntake`; raw amount stored in entry, effective amount (`raw * multiplier`) added to `todayTotalML`.
- [x] Update `WaterTracker Watch App/Views/LogEntryView.swift` - add compact beverage-type Picker defaulting to `.water`, pass through to `logIntake`, reset after each log, show alcohol caveat when selected.
- [x] Update `WaterTracker Watch App/Views/HistoryView.swift` - show drink type SF Symbol icon alongside each entry's time and raw amount.
- [x] Create `WaterTrackerTests/DrinkTypeTests.swift` - verify each case's multiplier, displayName, systemImageName.
- [x] Extend `WaterTrackerTests/HydrationStoreTests.swift` - test multiplier application to todayTotalML, raw amount in entry, default (.water) backward compatibility, JSON decode without drinkType key defaults to .water.
- [x] Verify build passes (`xcodegen generate` + `xcodebuild build`).
- [x] Verify all tests pass (`xcodebuild test`).
- [ ] Manual verification: select Coffee on Log page, log 250 mL, confirm todayTotalML increments by 250; select Alcohol, log 250 mL, confirm todayTotalML increments by 125; History shows correct icons and raw amounts; picker resets to Water after each log.

---

## Task 16: Accessibility Support (VoiceOver, Reduce Motion, Dynamic Type)

**Satisfies**: REQ-13 (accessibility support)

- [x] Update `.kiro/specs/watertracker-watch-app/requirements.md` - add REQ-13 in EARS format covering VoiceOver labels/values, Reduce Motion, Dynamic Type.
- [x] Update `.kiro/specs/watertracker-watch-app/design.md` - add section 10 describing VoiceOver strategy, Reduce Motion gating, and Dynamic Type compliance.
- [x] Update `WaterTracker Watch App/Views/WaterWaveView.swift` - add `.accessibilityElement(children: .ignore)` + combined `.accessibilityLabel` announcing progress/pace; read `@Environment(\.accessibilityReduceMotion)` to freeze wave phase and disable celebration sparkle animation when enabled.
- [x] Update `WaterTracker Watch App/Views/LogEntryView.swift` - add `.accessibilityLabel("Water amount")` + `.accessibilityValue` on the crown container; add `.accessibilityLabel(type.displayName)` on each picker `Image`.
- [x] Update `WaterTracker Watch App/Views/HistoryView.swift` - add combined `.accessibilityLabel` per row announcing drink type, amount, and time.
- [x] Update `WaterTracker Watch App/Views/SettingsView.swift` - add `.accessibilityLabel("Daily goal")` + `.accessibilityValue` on the crown container.
- [x] Update `WaterTracker Watch App/Views/SipDetectionView.swift` - add `.accessibilityLabel` on the toggle describing its purpose.
- [x] Verify no hardcoded `.font(.system(size:))` on user-facing text content (only decorative sparkle icon glyph - acceptable).
- [x] Verify build passes (`xcodegen generate` + `xcodebuild build`).
- [x] Verify all tests pass (`xcodebuild test`).
- [ ] Manual verification: enable VoiceOver on watchOS Simulator, confirm coherent reading on all pages; toggle Reduce Motion in accessibility settings, confirm wave animation freezes and celebration shows static sparkles.

---

## Task 17: Always-On Display Support

**Satisfies**: REQ-14 (Always-On Display support)

- [x] Update `.kiro/specs/watertracker-watch-app/requirements.md` - add REQ-14 in EARS format covering animation freeze, flat dimmed fill, sparkle suppression, legible text, and combined condition with Reduce Motion.
- [x] Update `.kiro/specs/watertracker-watch-app/design.md` - add section 11 describing how AOD extends the Reduce Motion pattern rather than introducing a separate code path.
- [x] Update `WaterTracker Watch App/Views/WaterWaveView.swift` - read `@Environment(\.isLuminanceReduced)`, combine with `reduceMotion` into `animationsDisabled`, use for animation gating; render single flat dimmed fill when luminance reduced; suppress sparkle overlay entirely in AOD; pass combined flag to `HydrationCharacterView`.
- [x] Update `WaterTracker Watch App/Views/HydrationCharacterView.swift` - read `@Environment(\.isLuminanceReduced)`, combine with `reduceMotion` into `blinkDisabled`, gate `startBlinkTimer()` on the combined condition.
- [x] Verify build passes (`xcodegen generate` + `xcodebuild build`).
- [x] Verify all tests pass (`xcodebuild test`) - 153 tests, 0 failures.
- [ ] Manual verification: install on a real Apple Watch, confirm wave animation freezes and sparkle suppresses when wrist drops to AOD state; confirm current/goal mL text and character remain visible; confirm flat dimmed color renders instead of gradient.

---

## Task 18: Goal Source Transparency

**Satisfies**: REQ-15 (goal source tracking and display)

- [x] Add `isGoalFromHealthKit` key to `Shared/AppGroupConstants.swift`.
- [x] Add `GoalFetchResult` struct and `HealthKitGoalError` enum to `WatchAppCore/HealthKitGoalService.swift`.
- [x] Fix bug: `queryRollingAverage` now throws `HealthKitGoalError.calendarCalculationFailed` instead of silently returning fallback.
- [x] Change `fetchGoal()` return type from `Double` to `GoalFetchResult`.
- [x] Add `@Published var isGoalFromHealthKit: Bool` (persisted) to `WatchAppCore/HydrationStore.swift`.
- [x] Add `applyFetchedGoal(_:)` method to `HydrationStore` - sets both `cachedGoalML` and `isGoalFromHealthKit`.
- [x] Update `setManualGoal(_:)` to set `isGoalFromHealthKit = false`.
- [x] Update `WaterTrackerApp.swift` - `refreshGoalFromHealthKitIfNeeded` uses `GoalFetchResult` and calls `applyFetchedGoal`.
- [x] Update `WaterTracker Watch App/Views/SettingsView.swift` - show goal source caption (HealthKit origin vs. default fallback) when goal is not manually set.
- [x] Add unit tests to `WaterTrackerTests/HydrationStoreTests.swift` - default value, persistence across instances, setManualGoal clears flag, applyFetchedGoal sets both, resetToAutoGoal does not set flag to true.
- [x] Update `.kiro/specs/watertracker-watch-app/requirements.md` - add REQ-15 in EARS format.
- [x] Update `.kiro/specs/watertracker-watch-app/design.md` - add section 12 describing GoalFetchResult, HealthKitGoalError, HydrationStore integration, and Settings captions.
- [x] Verify build passes (`xcodegen generate` + `xcodebuild build`).
- [x] Verify all tests pass (`xcodebuild test`).
- [ ] Manual verification: fresh Simulator shows "Default goal - Health data unavailable" on Settings; after seeding HealthKit data and re-foregrounding, shows "From your 14-day average (Health)"; setting a manual goal shows unchanged "Use HealthKit Goal" button behavior.

---

## Task 19: Edit and Delete History Entries

**Satisfies**: REQ-16 (edit and delete history entries)

- [x] Update `.kiro/specs/watertracker-watch-app/requirements.md` - add REQ-16 in EARS format.
- [x] Update `.kiro/specs/watertracker-watch-app/design.md` - add section 13 describing pure methods, side-effecting wrappers, todayTotalML adjustment math, and edit UI.
- [x] Update `WatchAppCore/HydrationStore.swift` - add `deleteEntry(_:)` (pure), `updateEntry(_:newAmountML:newDrinkType:)` (pure), `deleteLoggedEntry(_:)` (side-effecting), `updateLoggedEntry(_:newAmountML:newDrinkType:)` (side-effecting).
- [x] Create `WaterTracker Watch App/Views/EditHistoryEntryView.swift` - crown-dial amount picker + tappable beverage-icon-row (same pattern as LogEntryView), Save and Delete buttons.
- [x] Update `WaterTracker Watch App/Views/HistoryView.swift` - add swipe-to-delete and tap-to-edit-sheet on each row.
- [x] Add unit tests to `WaterTrackerTests/HydrationStoreTests.swift` - deleteEntry with multiplier, nonexistent id no-op, updateEntry delta (increase/decrease), drink type change, non-positive rejection, nonexistent id no-op, todayTotalML clamped at 0.
- [x] Verify build passes (`xcodegen generate` + `xcodebuild build`).
- [x] Verify all tests pass (`xcodebuild test`).
- [ ] Manual verification: swipe-to-delete subtracts correct effective amount; tap opens edit sheet with pre-populated values; Save adjusts total correctly; Delete from sheet works identically to swipe; editing an alcohol entry to water increases the effective contribution; crown focuses immediately in edit sheet.

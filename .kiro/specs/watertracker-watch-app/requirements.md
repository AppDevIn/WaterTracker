# WaterTracker – Requirements (EARS Format)

## REQ-1: Crown-Dial Intake Logging with Auto-Return-Home Navigation

**WHEN** the user swipes left from the Home page,
**THE SYSTEM SHALL** reveal the Log page containing a Digital Crown dial for selecting an intake amount.

**THE SYSTEM SHALL** allow the user to rotate the Digital Crown to select an intake amount between 0 and 1000 mL in 25 mL steps.

**WHEN** the Log page appears,
**THE SYSTEM SHALL** immediately focus the Digital Crown for rotation input with no prior screen tap required.

**WHEN** the user taps the "Log" button with a selected amount greater than 0,
**THE SYSTEM SHALL** add that amount to today's total intake, append a timestamped log entry, persist both to UserDefaults, refresh the complication timeline, re-evaluate notification scheduling, and navigate the user back to the Home page automatically.

**WHEN** the user's total intake transitions from below-goal to at-or-above-goal as a result of logging intake,
**THE SYSTEM SHALL** trigger a one-shot visual celebration (sparkle/shimmer overlay on the Home page water wave) and a success haptic (`WKInterfaceDevice.current().play(.success)`), lasting approximately 2.5 seconds before automatically clearing.

**THE SYSTEM SHALL NOT** re-trigger the celebration on subsequent logs once the goal has already been met for the current day (only the exact crossing triggers it).

**THE SYSTEM SHALL NOT** trigger the celebration if the daily goal is zero or negative.

**WHEN** the selected amount is 0 or less,
**THE SYSTEM SHALL** disable the "Log" button to prevent empty submissions.

**THE SYSTEM SHALL** defocus the Digital Crown when the Log page disappears to prevent stale crown focus from leaking into sibling pages.

## REQ-2: HealthKit Goal Read (Never Write)

**WHEN** the app launches or returns to foreground,
**THE SYSTEM SHALL** request read-only HealthKit authorization for `HKQuantityType(.dietaryWater)` with an empty `toShare` set (no write permission).

**WHEN** HealthKit authorization is granted and dietary water samples exist,
**THE SYSTEM SHALL** compute the user's daily goal as the rolling 14-day average of daily dietary water totals, rounded to the nearest 250 mL.

**WHEN** HealthKit authorization is denied, or fewer than 1 day of data exists,
**THE SYSTEM SHALL** fall back to a hardcoded goal of 2000 mL.

**THE SYSTEM SHALL NOT** write any data to HealthKit under any circumstance.

## REQ-3: Local-Only Intake Persistence with Midnight Reset

**THE SYSTEM SHALL** persist today's total intake (`todayTotalML`), the date of last reset (`lastResetDate`), and today's individual log entries (`todayLogEntries` as JSON-encoded Data) in UserDefaults using the App Group suite `group.com.studises.WaterTracker`.

**WHEN** the app enters the foreground and `lastResetDate` does not match the current calendar date,
**THE SYSTEM SHALL** reset `todayTotalML` to zero, clear `todayLogEntries` to an empty array, and update `lastResetDate` to today's date.

**THE SYSTEM SHALL NOT** store intake history beyond the current day in v1.

## REQ-4: WidgetKit Complication Display

**THE SYSTEM SHALL** provide a WidgetKit complication supporting families: `.accessoryCircular`, `.accessoryRectangular`, `.accessoryInline`, and `.accessoryCorner`.

**WHEN** the complication's TimelineProvider generates an entry,
**THE SYSTEM SHALL** read `todayTotalML` and `cachedGoalML` from the shared App Group UserDefaults to compute progress.

**WHEN** the complication's TimelineProvider determines the next reload policy,
**THE SYSTEM SHALL** return `.after(...)` with a fallback interval of 60–90 minutes (primary refresh occurs via `WidgetCenter.shared.reloadAllTimelines()` from the app on each log).

**WHEN** the user taps the complication on their watch face,
**THE SYSTEM SHALL** launch the WaterTracker app.

**FOR** the `.accessoryCircular` family,
**THE SYSTEM SHALL** display a `Gauge` with `.accessoryCircularCapacity` style matching the main app's ring visual.

**WHEN** the user is behind their expected pace (per the same `ReminderScheduling.isBehindPace` logic used for reminders) and has not yet met the goal,
**THE SYSTEM SHALL** render an ambient urgency signal across all complication families: an orange tint (in place of blue) plus an icon/glyph swap (an exclamation glyph in place of the water drop, or a warning emoji for the inline family) - not tint alone, since watchOS complication accessory families often override custom tint to match the watch face's accent color.

## REQ-5: Pace-Aware Local Notification Reminders

**WHEN** the app launches for the first time,
**THE SYSTEM SHALL** request notification authorization via `UNUserNotificationCenter`.

**THE SYSTEM SHALL** compute an "on pace" expected intake by linearly interpolating the daily goal across a waking window (08:00-22:00), and consider the user "behind pace" if `todayTotalML` is more than 200 mL below that expected value.

**WHEN** the app enters the foreground or the user logs intake, and the goal is not yet met and the current time is within the waking window,
**THE SYSTEM SHALL** clear any existing `hydration_reminder_*` notification request and schedule exactly one new `UNTimeIntervalNotificationTrigger` reminder: 45 minutes out if behind pace, 120 minutes out if on pace. The notification copy reflects urgency (a more direct nudge when behind pace, a gentler check-in otherwise).

**WHEN** the user logs intake that causes `todayTotalML` to meet or exceed the daily goal, or the current time is outside the waking window,
**THE SYSTEM SHALL** clear all pending reminder notifications and schedule nothing further.

**Known limitation (v1)**: reminders will not fire on days the app is never opened, since scheduling is foreground/log-triggered only, not a guaranteed background task.

**THE SYSTEM SHALL** present three actionable notification buttons on every hydration reminder (category `HYDRATION_REMINDER`):
- **"Log 250 mL"** — logs 250 mL via the same `logIntake` path as manual logging (persists, updates complication, reschedules reminders).
- **"Snooze 30 min"** — schedules a single additional reminder 30 minutes from now with the same action buttons.
- **"Not now"** (destructive style) — dismisses the notification with no further action.

## REQ-6: Millilitre-Only Units

**THE SYSTEM SHALL** display all volume quantities as integer millilitres followed by the literal suffix " mL".

**THE SYSTEM SHALL NOT** provide any unit conversion or locale-based unit selection.

## REQ-7: Five-Page Swipeable Scope

**THE SYSTEM SHALL** present exactly five pages via a swipeable `TabView`:
- **Page 0 (Home)**: an animated water wave visualization showing today's progress (no interactive controls).
- **Page 1 (Log)**: a Digital Crown dial for selecting and logging intake amounts.
- **Page 2 (History)**: a read-only list of today's individual log entries.
- **Page 3 (Settings)**: a Digital Crown dial for manually adjusting the daily hydration goal.
- **Page 4 (Sip Detection)**: an experimental, opt-in motion-based sip confirmation prompt (see REQ-10).

**THE SYSTEM SHALL NOT** include onboarding or any navigation beyond the five-page swipeable structure.

## REQ-8: Same-Day Log History

**WHEN** the user swipes left past the Log page,
**THE SYSTEM SHALL** reveal the History page listing every intake entry logged today.

**THE SYSTEM SHALL** display each entry with its logged time (short time style) and amount in mL, sorted most recent first.

**THE SYSTEM SHALL** persist today's log entries as a JSON-encoded array in the shared App Group UserDefaults store.

**WHEN** the midnight reset occurs (per REQ-3),
**THE SYSTEM SHALL** clear all log entries alongside the daily total.

**THE SYSTEM SHALL** display an empty state ("No logs yet") when no entries have been logged today.

**THE SYSTEM SHALL NOT** provide multi-day history or any history beyond the current calendar day in v1.

## REQ-9: Manual Goal Override via Settings Page

**WHEN** the user swipes left past the History page,
**THE SYSTEM SHALL** reveal the Settings page containing a Digital Crown dial for adjusting the daily hydration goal.

**THE SYSTEM SHALL** allow the user to rotate the Digital Crown to select a goal between 500 and 5000 mL in 250 mL steps.

**WHEN** the Settings page appears,
**THE SYSTEM SHALL** initialise the dial to the current `cachedGoalML` value and immediately focus the Digital Crown for rotation input with no prior screen tap required.

**WHEN** the user taps the "Save" button,
**THE SYSTEM SHALL** persist the dialed value as the daily goal (`cachedGoalML`) and set a flag (`isGoalManuallySet`) indicating the goal was user-chosen.

**WHEN** `isGoalManuallySet` is true and the app performs its HealthKit goal auto-fetch on launch/foreground,
**THE SYSTEM SHALL NOT** overwrite the manually-set `cachedGoalML` with the HealthKit-derived value.

**WHEN** `isGoalManuallySet` is true,
**THE SYSTEM SHALL** display a secondary "Use HealthKit Goal" button that, when tapped, clears the manual flag (setting `isGoalManuallySet` to false) so the next app foreground will restore the HealthKit-derived goal.

**THE SYSTEM SHALL** display a brief explanatory caption ("Goal will sync from Health next time you open the app") below the "Use HealthKit Goal" button to set correct expectations about timing.

**THE SYSTEM SHALL** defocus the Digital Crown when the Settings page disappears to prevent stale crown focus from leaking into sibling pages.

## REQ-10: Experimental Opt-In Sip Detection

Research on automatic drink detection via wrist accelerometer/gyroscope patterns reports roughly 0.59–0.79 F1 score in real-world (non-lab) conditions — meaningfully unreliable. A full ML classifier (Core ML model trained on labeled data) was explicitly rejected: there is no labeled dataset available, collection/training is infeasible in a hackathon context, and even trained classifiers only reach ~0.59–0.85 F1 outside constrained lab conditions. The RIGHT engineering choice given that accuracy ceiling is a more rigorous multi-signal heuristic (not pretending to be ML) combined with mandatory user-confirmation UX (never silently auto-log) — the confirmation step is what makes even an imperfect heuristic product-safe. This requirement is scoped accordingly: the system never silently auto-logs water from motion data.

**THE SYSTEM SHALL** default sip detection to disabled (opt-in only), persisted as a device-local preference (not shared via the App Group, since it is a UI preference rather than hydration data).

**WHEN** the user enables sip detection on the Sip Detection page,
**THE SYSTEM SHALL** monitor `CMDeviceMotion` wrist-tilt patterns via `CMMotionManager` using a multi-phase gesture heuristic (not ML), and gracefully do nothing if motion hardware is unavailable.

### Gesture Classification: 3-Phase State Machine

**THE SYSTEM SHALL** classify a candidate sip gesture by validating ALL phases of a realistic drinking motion sequence:
1. **Idle/Rest** — wrist at rest with low rotation-rate variance (stillness requirement met).
2. **Raising** — pitch climbing past the threshold (~0.8 rad), entering the raise phase.
3. **Dwelling** — pitch sustained above threshold within a realistic duration band (0.8–4.0 seconds). Too short (< 0.8s) indicates a reflex motion/noise; too long (> 4.0s) indicates a non-sip hold (resting arm up, reading phone at face level).
4. **Returning** — pitch dropping back below threshold toward rest, completing the sequence.

**THE SYSTEM SHALL** confirm a sip detection ONLY when the full 4-phase sequence (idle → raise → dwell → return) completes within realistic bounds AND all rejection criteria below are satisfied.

### Rejection Criteria (False-Positive Guards)

**THE SYSTEM SHALL** reject a candidate gesture (return false, reset state machine to idle) if ANY of the following conditions are detected:

**WHEN** the dwell duration falls outside the realistic band (< 0.8 seconds or > 4.0 seconds),
**THE SYSTEM SHALL** reject the candidate (too-short = noise/reflex, too-long = not a sip).

**WHEN** a high number of raise/lower transitions (oscillation) occurred within the preceding time window (e.g. > 2 transitions within the last 5 seconds before the current raise),
**THE SYSTEM SHALL** reject the candidate (indicates waving, typing, or other repetitive gestures rather than one clean sip motion).

**WHEN** insufficient stillness (low rotation-rate variance) was present immediately before the raise phase began (e.g. less than 0.5 seconds of low rotation-rate magnitude in the pre-raise window),
**THE SYSTEM SHALL** reject the candidate (walking/arm-swinging rarely has a still rest period before a deliberate raise; a real sip starts from a stationary wrist).

**THE SYSTEM SHALL** use rotation-rate magnitude (gyroscope) as a secondary validation signal alongside pitch — a real sip has a characteristic smooth rotation profile during the raise/return phases, and excessive rotation-rate magnitude during the dwell phase indicates non-sip activity (e.g. brushing teeth has high oscillation during the "raised" period).

### UX Behavior (unchanged from v1)

**WHEN** the heuristic confirms a valid sip gesture (full sequence completed, all rejection criteria passed, with a 30-second cooldown to avoid repeat prompts),
**THE SYSTEM SHALL** present a confirmation prompt ("Possible sip detected — log 250 mL?") rather than logging anything automatically.

**WHEN** the user confirms the prompt,
**THE SYSTEM SHALL** log the amount via the same `logIntake(_:)` path used by manual crown-dial logging — sip detection has no separate persistence path.

**WHEN** the user disables sip detection or navigates away from the Sip Detection page,
**THE SYSTEM SHALL** stop `CMMotionManager` updates to avoid unnecessary battery drain.

## REQ-11: Siri / App Intents Voice Logging

**THE SYSTEM SHALL** expose an `AppIntent` ("Log Water") that allows the user to log a specified mL amount of water via Siri or the Shortcuts app without requiring the app to be foregrounded.

**THE SYSTEM SHALL** expose an `AppIntent` ("Check Hydration Progress") that allows the user to query today's remaining intake (goal minus current total) via Siri, returned as a spoken and displayed dialog.

**WHEN** the user invokes the Log Water intent with a valid positive amount,
**THE SYSTEM SHALL** call `HydrationStore.shared.logIntake(_:)` — the exact same code path as manual crown-dial logging — ensuring persistence, complication reload, celebration-flag evaluation, and notification rescheduling all occur identically to an in-app log.

**WHEN** the Log Water intent completes successfully,
**THE SYSTEM SHALL** return a spoken/displayed dialog confirming the amount logged and the remaining intake for the day (e.g. "Logged 250 mL. You have 750 mL left today.").

**WHEN** the user invokes the Log Water intent with a zero or negative amount,
**THE SYSTEM SHALL** return a dialog indicating the amount is invalid and log nothing.

**WHEN** the user invokes the Check Hydration Progress intent,
**THE SYSTEM SHALL** read `HydrationStore.shared.todayTotalML` and `cachedGoalML` and return a spoken/displayed dialog stating today's intake, the goal, and the remaining amount (e.g. "You've had 750 mL of your 2000 mL goal today. 1250 mL left.").

**WHEN** the user has already met or exceeded the daily goal,
**THE SYSTEM SHALL** return an appropriately different dialog acknowledging goal completion (e.g. "You've reached your 2000 mL goal today! Great job.").

**THE SYSTEM SHALL** register both intents with an `AppShortcutsProvider` exposing natural-language trigger phrases (e.g. "Log water in WaterTracker", "How much water do I have left in WaterTracker") so they appear in Siri suggestions and the Shortcuts app without manual user setup.

**THE SYSTEM SHALL** operate on the `HydrationStore.shared` singleton — never instantiate a fresh `HydrationStore()` — ensuring voice-logged intake is immediately consistent with the in-app UI and complication.

**THE SYSTEM SHALL NOT** require any new entitlements or capabilities beyond what the project already has (AppIntents framework is available on watchOS 9+ with no additional provisioning).

## REQ-12: Beverage Type Logging with Net Hydration Multipliers

### Rationale & Evidence Base

Not all beverages hydrate equally. However, the outdated "caffeine dehydrates you" advice has been comprehensively debunked by modern evidence: for moderate intake, the water content of coffee and tea fully offsets caffeine's mild diuretic effect, making them effectively equivalent to water for net hydration. The multipliers below reflect current scientific consensus:

| Beverage | Multiplier | Reasoning |
|----------|-----------|-----------|
| Water | 1.0x | Baseline |
| Coffee | 1.0x | Moderate caffeine intake does not meaningfully dehydrate; water content offsets the mild diuretic effect |
| Tea | 1.0x | Same reasoning as coffee |
| Sports Drink | 1.0x | Broadly comparable to water for ordinary (non-heavy-sweat) hydration |
| Alcohol | 0.5x | Dose-dependent diuretic effect; single conservative multiplier as a simplification (this project does not distinguish beer vs. wine ABV) |

**Simplification caveat (displayed in-app for Alcohol)**: "Alcohol hydration is a rough estimate. Real-world effect varies with ABV, drinking pace, and body weight — higher ABV and faster drinking mean more dehydration."

### Requirements (EARS Format)

**THE SYSTEM SHALL** allow the user to select a beverage type (Water, Coffee, Tea, Sports Drink, Alcohol) when logging intake on the Log page, defaulting to Water so the existing water-only logging flow is unchanged unless the user explicitly picks something else.

**THE SYSTEM SHALL** define a `DrinkType` enum with cases: `water`, `coffee`, `tea`, `sportsDrink`, `alcohol`, each carrying a `hydrationMultiplier`, `displayName`, and `systemImageName`.

**WHEN** the user taps "Log" with a selected beverage type,
**THE SYSTEM SHALL** apply the beverage's `hydrationMultiplier` when computing the amount added to `todayTotalML` (the effective/net hydration contribution), such that `todayTotalML += rawAmountML * drinkType.hydrationMultiplier`.

**THE SYSTEM SHALL** store the raw (un-multiplied) amount the user reported drinking in the `HydrationLogEntry`, so that the History page accurately reflects what the user actually consumed (e.g. "250 mL Wine" not "125 mL Wine").

**THE SYSTEM SHALL** persist the selected `drinkType` in each `HydrationLogEntry` (Codable, backward-compatible: entries from before this feature decode with `drinkType` defaulting to `.water`).

**THE SYSTEM SHALL** display each history entry's beverage type icon (SF Symbol via `drinkType.systemImageName`) alongside the existing time and raw amount in the History view.

**WHEN** the user selects the Alcohol beverage type,
**THE SYSTEM SHALL** display the simplification caveat text (see above) on the Log page to inform the user of the approximation.

**THE SYSTEM SHALL** reset the beverage type picker back to `.water` after each successful log (consistent with the amount dial resetting to 0).

**THE SYSTEM SHALL NOT** modify the existing Siri/AppIntents LogWaterIntent for this iteration — voice logging remains water-only.

**THE SYSTEM SHALL NOT** modify any existing call sites that use `addIntake` or `logIntake` without a `drinkType` argument — default parameter `.water` preserves full backward compatibility.

## REQ-13: Accessibility Support

### VoiceOver Labels & Values

**THE SYSTEM SHALL** provide a combined VoiceOver accessibility label on the Home page's water wave visualization that announces today's progress as a single coherent sentence (e.g. "750 of 2000 millilitres, 38 percent of daily goal, 250 millilitres behind pace") rather than allowing VoiceOver to read disconnected Canvas-drawn fragments.

**THE SYSTEM SHALL** suppress VoiceOver child traversal on the WaterWaveView container (since Canvas-drawn content has no inherent accessibility semantics) via `.accessibilityElement(children: .ignore)`.

**THE SYSTEM SHALL** provide accessibility labels and values for all interactive Digital Crown dials (Log page amount, Settings page goal) so VoiceOver announces the current dialed value and the control's purpose without requiring visual inspection.

**THE SYSTEM SHALL** provide accessibility labels for each beverage-type picker option (using `DrinkType.displayName`) since SF Symbol icons alone have no meaningful VoiceOver text.

**THE SYSTEM SHALL** provide combined accessibility labels for each History list row that announce the drink type, raw amount, and logged time as one coherent phrase (e.g. "250 millilitres of Coffee, logged at 3:45 PM").

**THE SYSTEM SHALL** provide an accessibility label for the Sip Detection toggle that describes its purpose.

### Reduce Motion

**WHEN** the system `accessibilityReduceMotion` setting is enabled,
**THE SYSTEM SHALL** freeze or significantly reduce the continuous wave animation on the Home page (rendering at a fixed phase rather than a continuously advancing timeline-driven phase).

**WHEN** the system `accessibilityReduceMotion` setting is enabled and a goal-reached celebration triggers,
**THE SYSTEM SHALL** display the celebration overlay as a static sparkle image (no animated scale, rotation, or opacity transitions) rather than the fully animated particle effect.

### Dynamic Type

**THE SYSTEM SHALL** use SwiftUI semantic text styles (`.headline`, `.title2`, `.caption2`, `.body`, `.footnote`, etc.) for all user-facing text content to ensure compatibility with the system Dynamic Type accessibility setting.

**THE SYSTEM SHALL NOT** use hardcoded fixed pixel-size fonts (`.font(.system(size: N))`) for text content that communicates information to the user. Fixed sizes are acceptable only for decorative icon glyphs whose visual size is intentionally independent of Dynamic Type.

## REQ-14: Always-On Display Support

**WHEN** the system `isLuminanceReduced` environment value is true (the watch display is in its Always-On dimmed state),
**THE SYSTEM SHALL** freeze all continuous animation — wave motion, character blink timer, and celebration sparkle overlay — identically to the existing Reduce Motion behaviour, reusing the same code path.

**WHEN** `isLuminanceReduced` is true,
**THE SYSTEM SHALL** render the water fill as a single flat, moderately dimmed color (reduced brightness relative to the normal progressive color) instead of the full two-layer gradient treatment, to favor strong contrast and simplicity on a dimmed display.

**WHEN** `isLuminanceReduced` is true,
**THE SYSTEM SHALL** suppress the celebration sparkle overlay entirely (even if a goal-reached celebration is active), since fine decorative particle detail does not render meaningfully on a dimmed display.

**WHEN** `isLuminanceReduced` is true,
**THE SYSTEM SHALL** continue to display the current/goal mL text and pace status caption legibly, preserving all essential glanceable information.

**WHEN** `isLuminanceReduced` is true,
**THE SYSTEM SHALL NOT** start or continue the hydration character's periodic blink animation timer.

**THE SYSTEM SHALL** combine `isLuminanceReduced` and `accessibilityReduceMotion` into a single derived condition for animation gating, so both states trigger the same static rendering path without code duplication.

## REQ-15: Goal Source Transparency

**THE SYSTEM SHALL** track whether the current daily goal (`cachedGoalML`) was derived from a successful HealthKit query or is a fallback/default value, persisting this as a Bool (`isGoalFromHealthKit`) in the shared App Group UserDefaults store.

**THE SYSTEM SHALL** set `isGoalFromHealthKit` to `true` ONLY when `HealthKitGoalService.fetchGoal()` successfully computes a rolling average from real dietary water data — never from any other code path.

**WHEN** the user sets a manual goal via the Settings page,
**THE SYSTEM SHALL** set `isGoalFromHealthKit` to `false` (a manually-chosen value is by definition not HealthKit-derived).

**WHEN** the user taps "Use HealthKit Goal" to revert to automatic mode,
**THE SYSTEM SHALL NOT** set `isGoalFromHealthKit` to `true` — this only clears `isGoalManuallySet`; the actual source flag is determined by the next successful HealthKit fetch.

**WHEN** the Settings page is displayed and the goal is not manually set and `isGoalFromHealthKit` is true,
**THE SYSTEM SHALL** show a brief caption indicating the goal's HealthKit origin (e.g. "From your 14-day average (Health)").

**WHEN** the Settings page is displayed and the goal is not manually set and `isGoalFromHealthKit` is false,
**THE SYSTEM SHALL** show a brief caption indicating the goal is a default fallback (e.g. "Default goal – Health data unavailable"), so the state reads as intentional rather than broken.

**THE SYSTEM SHALL** ensure that `HealthKitGoalService.queryRollingAverage` throws a descriptive error (rather than silently returning a fallback value) when calendar arithmetic fails, so that `fetchGoal()`'s catch block is the single centralized path for all fallback returns — making the `isFromHealthKit` determination always accurate.

## REQ-16: Edit and Delete History Entries

**WHEN** the user swipes left on a history entry row,
**THE SYSTEM SHALL** reveal a destructive "Delete" action that, when tapped, removes the entry from `todayLogEntries` and subtracts its effective (multiplier-applied) amount (`entry.amountML * entry.drinkType.hydrationMultiplier`) from `todayTotalML`, clamped at a floor of zero.

**WHEN** the user taps on a history entry row,
**THE SYSTEM SHALL** present an edit sheet pre-populated with the entry's current amount and beverage type, using the same Digital Crown dial and tappable beverage-icon-row interaction pattern as the Log page.

**WHEN** the user taps "Save" on the edit sheet with a valid positive amount,
**THE SYSTEM SHALL** update the entry's amount and/or beverage type in place (preserving its original id and timestamp), adjusting `todayTotalML` by the delta between the old and new effective amounts (`max(0, todayTotalML - oldEffective + newEffective)`).

**WHEN** the user taps "Delete" on the edit sheet,
**THE SYSTEM SHALL** perform the same delete behavior as swipe-to-delete (remove entry, subtract effective amount, clamp at zero).

**THE SYSTEM SHALL NOT** allow the edited amount to be zero or negative (same validation floor as normal logging - the Save action is disabled or rejected when the amount is non-positive).

**THE SYSTEM SHALL NOT** re-trigger the goal-reached celebration (`justReachedGoalToday`) from an edit or delete action. This is a correction flow, not a logging flow - a deliberate scope decision.

**THE SYSTEM SHALL** refresh the complication timeline and reschedule notifications after a successful edit or delete, consistent with the existing `logIntake` side-effect behavior.

**THE SYSTEM SHALL** dismiss the edit sheet after a successful Save or Delete action.

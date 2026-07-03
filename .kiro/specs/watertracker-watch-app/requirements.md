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

## REQ-5: Local Notification Reminders

**WHEN** the app launches for the first time,
**THE SYSTEM SHALL** request notification authorization via `UNUserNotificationCenter`.

**THE SYSTEM SHALL** schedule local notification reminders at 08:00, 10:00, 12:00, 14:00, 16:00, 18:00, and 20:00 using `UNCalendarNotificationTrigger(repeats: false)`.

**WHEN** the user logs intake that causes `todayTotalML` to meet or exceed the daily goal,
**THE SYSTEM SHALL** cancel all pending reminder notifications for the current day.

**WHEN** the app enters the foreground or the user logs intake,
**THE SYSTEM SHALL** clear existing `hydration_reminder_*` notification requests and reschedule only those reminder slots that are still in the future and for which the goal has not yet been met.

**Known limitation (v1)**: reminders will not fire on days the app is never opened, since scheduling is foreground-triggered only.

## REQ-6: Millilitre-Only Units

**THE SYSTEM SHALL** display all volume quantities as integer millilitres followed by the literal suffix " mL".

**THE SYSTEM SHALL NOT** provide any unit conversion or locale-based unit selection.

## REQ-7: Four-Page Swipeable Scope

**THE SYSTEM SHALL** present exactly four pages via a swipeable `TabView`:
- **Page 0 (Home)**: an animated water wave visualization showing today's progress (no interactive controls).
- **Page 1 (Log)**: a Digital Crown dial for selecting and logging intake amounts.
- **Page 2 (History)**: a read-only list of today's individual log entries.
- **Page 3 (Settings)**: a Digital Crown dial for manually adjusting the daily hydration goal.

**THE SYSTEM SHALL NOT** include onboarding or any navigation beyond the four-page swipeable structure.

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

# WaterTracker – Requirements (EARS Format)

## REQ-1: Preset-Button Intake Logging with Swipe Navigation

**WHEN** the user swipes left from the Home page,
**THE SYSTEM SHALL** reveal the Log page containing preset serving-size buttons (100 mL, 250 mL, 500 mL).

**WHEN** the user taps a preset amount button on the Log page,
**THE SYSTEM SHALL** add that amount to today's total intake, persist it to UserDefaults, refresh the complication timeline, and re-evaluate notification scheduling.

**THE SYSTEM SHALL** use a `TabView` with `.page` tab view style to provide the swipeable two-page navigation between Home and Log pages.

## REQ-2: HealthKit Goal Read (Never Write)

**WHEN** the app launches or returns to foreground,
**THE SYSTEM SHALL** request read-only HealthKit authorization for `HKQuantityType(.dietaryWater)` with an empty `toShare` set (no write permission).

**WHEN** HealthKit authorization is granted and dietary water samples exist,
**THE SYSTEM SHALL** compute the user's daily goal as the rolling 14-day average of daily dietary water totals, rounded to the nearest 250 mL.

**WHEN** HealthKit authorization is denied, or fewer than 1 day of data exists,
**THE SYSTEM SHALL** fall back to a hardcoded goal of 2000 mL.

**THE SYSTEM SHALL NOT** write any data to HealthKit under any circumstance.

## REQ-3: Local-Only Intake Persistence with Midnight Reset

**THE SYSTEM SHALL** persist today's total intake (`todayTotalML`) and the date of last reset (`lastResetDate`) in UserDefaults using the App Group suite `group.com.studises.WaterTracker`.

**WHEN** the app enters the foreground and `lastResetDate` does not match the current calendar date,
**THE SYSTEM SHALL** reset `todayTotalML` to zero and update `lastResetDate` to today's date.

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

## REQ-7: Two-Page Swipeable v1 Scope

**THE SYSTEM SHALL** present exactly two pages via a swipeable `TabView`:
- **Page 1 (Home)**: an animated water wave visualization showing today's progress (no interactive controls).
- **Page 2 (Log)**: preset serving-size buttons for logging intake.

**THE SYSTEM SHALL NOT** include settings, history, onboarding, or any navigation beyond the two-page swipeable structure in v1.

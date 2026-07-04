# WaterTracker - Product Context

## What It Is

WaterTracker is a standalone Apple Watch hydration-tracking app. It has no iPhone companion - everything lives on the wrist. Users glance at an animated water level to see how much they've consumed today versus their goal, swipe to a logging page, dial in an amount with the Digital Crown, and tap to confirm. That's the entire interaction loop.

## Who It's For

Anyone who wears an Apple Watch and wants a frictionless way to log water intake without pulling out their phone. The app prioritizes speed and simplicity: three pages, one tap, zero configuration.

## Core Interaction Loop

1. **Glance** - Raise wrist or tap complication. An animated floating water visualization shows today's intake vs. goal (e.g. "750 / 2000 mL") with a liquid-fill level that rises as progress increases and a continuously undulating wave surface. A small pace status caption ("On track" or "X mL behind pace") appears below the mL total, surfacing the same pace math used by the reminder system.
2. **Swipe** - Swipe left from the Home page to reveal the Log page with a Digital Crown dial.
3. **Dial** - Rotate the Digital Crown to select an intake amount (0-1000 mL in 25 mL steps). The crown focuses immediately on page appear with no prior tap needed.
4. **Tap** - Tap the "Log" button to record the selected amount. The water level rises on the Home page, the complication updates, notification reminders reschedule around the new total, and the app automatically navigates back to the Home page.
5. **Review** - Swipe left past the Log page to reach the History page, which lists every intake logged today with its time and amount (most recent first). This is same-day history only - entries clear at midnight alongside the daily total.
6. **Settings** - Swipe left past the History page to reach the Settings page, which allows manual goal adjustment via a Digital Crown dial (500-5000 mL, 250 mL steps). A manually-set goal is not overwritten by subsequent HealthKit auto-fetches until the user explicitly reverts to automatic mode.
7. **Sip Detection (experimental)** - Swipe left past Settings to an opt-in page that uses CoreMotion wrist-tilt heuristics to suggest "possible sip, log 250 mL?" - never auto-logs, always requires confirmation, off by default.

## Key Product Decisions (v1)

- **Units**: always millilitres (mL). No locale-based unit switching.
- **Goal source**: read from HealthKit via a rolling 14-day average of logged dietary water (never writes to HealthKit). Falls back to 2000 mL if HealthKit is denied or has no data.
- **Persistence**: local only (UserDefaults via App Group shared with the complication). No cloud sync, no server.
- **Scope**: five-page swipeable layout (Home + Log + History + Settings + experimental Sip Detection). No onboarding flow.
- **History**: same-day only. Individual log entries are persisted as JSON in the App Group store and cleared on the same midnight reset as the daily total. No multi-day history in v1.
- **Reminders**: pace-aware, not fixed-slot. A single dynamically-timed reminder is (re)scheduled on every foreground/log: 45 minutes out if behind the expected on-pace intake for the time of day, 120 minutes out otherwise, nothing scheduled once the goal is met or outside the 08:00-22:00 waking window.
- **Sip detection**: experimental, opt-in, off by default. Real-world wrist-motion drink-detection accuracy research shows ~0.59-0.79 F1 in non-lab conditions, so this only ever prompts for confirmation - it never silently logs.
- **Reset**: intake and log entries reset to zero at midnight, evaluated lazily on next foreground.
- **Complication**: WidgetKit-based, shows today's progress as a circular gauge. Tap opens the app.

## App Name & Identity

- Display name: **WaterTracker**
- Bundle ID: `com.studises.WaterTracker`
- Accent colour: system blue with a `drop.fill` SF Symbol motif.

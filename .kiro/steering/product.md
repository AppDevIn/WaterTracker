# WaterTracker – Product Context

## What It Is

WaterTracker is a standalone Apple Watch hydration-tracking app. It has no iPhone companion — everything lives on the wrist. Users glance at an animated water level to see how much they've consumed today versus their goal, swipe to a logging page, and tap a preset button to confirm. That's the entire interaction loop.

## Who It's For

Anyone who wears an Apple Watch and wants a frictionless way to log water intake without pulling out their phone. The app prioritizes speed and simplicity: two pages, one tap, zero configuration.

## Core Interaction Loop

1. **Glance** – Raise wrist or tap complication. An animated floating water visualization shows today's intake vs. goal (e.g. "750 / 2000 mL") with a liquid-fill level that rises as progress increases and a continuously undulating wave surface.
2. **Swipe** – Swipe left from the Home page to reveal the Log page with preset serving-size buttons (100 mL, 250 mL, 500 mL).
3. **Tap** – Tap a preset button to log that amount. The water level rises on the Home page, the complication updates, and notification reminders reschedule around the new total.

## Key Product Decisions (v1)

- **Units**: always millilitres (mL). No locale-based unit switching.
- **Goal source**: read from HealthKit via a rolling 14-day average of logged dietary water (never writes to HealthKit). Falls back to 2000 mL if HealthKit is denied or has no data.
- **Persistence**: local only (UserDefaults via App Group shared with the complication). No cloud sync, no server.
- **Scope**: two-page swipeable layout (Home + Log). No settings screen, no history screen, no onboarding flow.
- **Reminders**: local notifications every 2 hours (08:00–20:00) until the daily goal is met. Hardcoded cadence, no user configuration.
- **Reset**: intake resets to zero at midnight, evaluated lazily on next foreground.
- **Complication**: WidgetKit-based, shows today's progress as a circular gauge. Tap opens the app.

## App Name & Identity

- Display name: **WaterTracker**
- Bundle ID: `com.studises.WaterTracker`
- Accent colour: system blue with a `drop.fill` SF Symbol motif.

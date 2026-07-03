# WaterTracker – Product Context

## What It Is

WaterTracker is a standalone Apple Watch hydration-tracking app. It has no iPhone companion — everything lives on the wrist. Users glance at a progress ring to see how much water they've consumed today versus their goal, dial in an amount using the Digital Crown, and tap to confirm. That's the entire interaction loop.

## Who It's For

Anyone who wears an Apple Watch and wants a frictionless way to log water intake without pulling out their phone. The app prioritizes speed and simplicity: one screen, one action, zero configuration.

## Core Interaction Loop

1. **Glance** – Raise wrist or tap complication. A circular progress ring shows today's intake vs. goal (e.g. "750 / 2000 mL").
2. **Dial** – Rotate the Digital Crown to set the amount to log (0–1000 mL in 25 mL steps). The crown is focused automatically on appear — no preliminary tap required.
3. **Confirm** – Tap the "Log" button. The ring animates forward, the complication updates, and notification reminders reschedule around the new total.

## Key Product Decisions (v1)

- **Units**: always millilitres (mL). No locale-based unit switching.
- **Goal source**: read from HealthKit via a rolling 14-day average of logged dietary water (never writes to HealthKit). Falls back to 2000 mL if HealthKit is denied or has no data.
- **Persistence**: local only (UserDefaults via App Group shared with the complication). No cloud sync, no server.
- **Scope**: single main screen. No settings screen, no history screen, no onboarding flow.
- **Reminders**: local notifications every 2 hours (08:00–20:00) until the daily goal is met. Hardcoded cadence, no user configuration.
- **Reset**: intake resets to zero at midnight, evaluated lazily on next foreground.
- **Complication**: WidgetKit-based, shows today's progress as a circular gauge. Tap opens the app.

## App Name & Identity

- Display name: **WaterTracker**
- Bundle ID: `com.studises.WaterTracker`
- Accent colour: system blue with a `drop.fill` SF Symbol motif.

# WaterTracker

A standalone Apple Watch hydration tracker — no iPhone companion app required. Built for [Kiro BuildFest 2026 Singapore](https://kiro-buildfest-2026.devpost.com).

## What it does

- **Home**: a continuously animated liquid-fill visualization of today's water intake vs. your goal — glanceable, no interaction needed.
- **Log** (swipe left): dial an amount with the Digital Crown (0–1000 mL, 25 mL steps), tap Log — the app automatically returns you to Home so you see your progress rise immediately.
- **History** (swipe left again): every drink logged today, timestamped, most recent first.
- **Settings** (swipe left once more): manually set your daily goal with the Digital Crown, or revert to the automatic HealthKit-derived goal.
- **Goal reached**: a one-shot sparkle animation + success haptic when you cross your daily goal.
- **Complication**: a WidgetKit complication on your watch face showing live progress, tap to open the app.
- **Reminders**: local notifications nudge you through the day if you're behind on your goal.
- **Goal source**: read from HealthKit (a 14-day rolling average of your own dietary water data — HealthKit has no public "water goal" API, so this is a documented approximation with a 2000 mL fallback), or set manually in Settings. Logged intake is stored locally only and never written back to HealthKit.

## Building & running

Requires Xcode 15+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
xcodegen generate
xcodebuild -project WaterTracker.xcodeproj -scheme "WaterTracker Watch App" \
  -destination "platform=watchOS Simulator,name=Apple Watch Series 9 (45mm)" build
```

Open `WaterTracker.xcodeproj` in Xcode and run the `WaterTracker Watch App` scheme on a watchOS Simulator — no iPhone Simulator pairing needed, since this is a `WKWatchOnly` app.

`.xcodeproj` is intentionally not committed — it's fully generated from `project.yml` by XcodeGen, which keeps the repo diff-friendly for an agent-driven workflow.

## Testing

```bash
xcodebuild -project WaterTracker.xcodeproj -scheme "WaterTracker Watch App" \
  -destination "platform=watchOS Simulator,name=Apple Watch Series 9 (45mm)" test
```

75 unit tests covering the data/persistence layer, HealthKit goal-approximation math, reminder scheduling, midnight-reset logic, manual goal overrides, and the goal-crossing celebration state — all pure/side-effect-free logic extracted specifically to be testable in an unhosted XCTest bundle (WidgetKit and UserNotifications calls crash outside a real app host, so those are deliberately kept out of the tested paths).

## Project structure

```
Shared/                    # Used by all 3 targets (app, widget extension, tests)
WatchAppCore/               # Used by the app + tests, NOT the widget extension
WaterTracker Watch App/     # App-only UI (SwiftUI views, app entry point)
WaterTrackerComplication/   # WidgetKit complication extension
WaterTrackerTests/          # XCTest unit tests
.kiro/                      # Spec-driven development artifacts (see below)
```

`Shared/` and `WatchAppCore/` exist because of a real XcodeGen bug discovered mid-build: sharing a source file across targets with mismatched reference styles (a natural directory scan in one target, an explicit path in another) silently corrupts the build path. The fix — every target references shared code the *same* way, as a plain directory `sources:` entry — is documented in `.kiro/agents/watertracker-engineer.json` so it's never rediscovered the hard way again.

## `.kiro/` — spec-driven development

This project was built with [Kiro](https://kiro.dev)'s spec-driven workflow, orchestrated end-to-end via `kiro-cli`, with code review from Devin and Codex at key checkpoints:

- `.kiro/specs/watertracker-watch-app/` — `requirements.md` (EARS-format requirements), `design.md` (technical design), `tasks.md` (implementation checklist) — kept in sync with actual behavior through every product pivot, not just the original plan.
- `.kiro/steering/` — persistent product/tech/structure context loaded into every session.
- `.kiro/agents/watertracker-engineer.json` — a custom project-local Kiro agent with hard-won conventions and gotchas baked into its system prompt, set as the workspace default. It also wires an `agentSpawn` hook that runs `git log`/`git status` automatically at session start, so every invocation opens already knowing the real repo state instead of guessing.
- Two features (pace-aware reminders, experimental sip detection) were built by two `kiro-cli` agents running **concurrently** with disjoint file ownership, to avoid the concurrent-edit collision risk this project hit once already — then manually integrated and re-verified with a full test run.

See [`DEVPOST_WRITEUP.md`](./DEVPOST_WRITEUP.md) for the full "how we used Kiro" write-up.

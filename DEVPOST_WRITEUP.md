# WaterTracker — Devpost submission write-up (draft)

Two separate blocks below, each under 300 words, matching Devpost's two required fields. Edit freely before submitting.

---

## Solution write-up (≤300 words)

WaterTracker is a standalone watchOS hydration app — no iPhone companion required, installable straight from the Apple Watch. The problem it solves is simple but real: hydration apps that live on your phone get ignored, because the phone is in your pocket when you're thirsty. WaterTracker puts the entire loop on your wrist.

The core experience is a swipeable three-page layout. Home shows a continuously animated liquid-fill visualization of today's progress toward your goal — glanceable, no taps required. Swiping left reaches the Log page, where you dial an amount with the Digital Crown (0–1000 mL in 25 mL steps) and confirm — after logging, the app automatically returns you to Home so you immediately see your new water level rise. Swiping left again reveals History: every drink you've logged today, timestamped, most recent first. Reaching your daily goal triggers a one-shot sparkle animation and success haptic — a small, deliberate moment of positive feedback that many hydration apps skip entirely.

Under the hood: your daily goal is read directly from HealthKit (a 14-day rolling average of your own dietary water data, since HealthKit has no public "water goal" API — we approximate it and document the workaround), a WidgetKit complication keeps your watch face itself updated, and local notifications nudge you if you're behind on your goal by evening. Everything is local-only and privacy-respecting: your data never leaves your Watch's App Group storage.

The app is thoroughly tested — 70 unit tests covering the data layer, HealthKit goal math, reminder scheduling, and the goal-crossing celebration logic — and was built with continuous code review from Devin catching real bugs along the way (a launch-crashing missing Info.plist key, a double-tap race condition, a Task-cancellation bug), not just a one-shot generation.

---

## How we used Kiro (≤300 words)

We used Kiro's CLI as the primary implementation engine for this entire build, driven non-interactively and orchestrated task-by-task rather than as a single "generate the app" prompt.

**Spec-driven from the start**: every feature — including two significant product pivots mid-build (crown-dial vs. preset buttons; a static progress ring replaced with an animated water visualization) — went through `.kiro/specs/watertracker-watch-app/{requirements,design,tasks}.md` first. Requirements are written in EARS format; tasks are checkbox-tracked and kept in sync with what was actually implemented, not what was originally planned. `.kiro/steering/{product,tech,structure}.md` carried persistent product/architecture context across every session.

**A custom project agent with hooks**: we created `.kiro/agents/watertracker-engineer.json` — a workspace-local Kiro agent with hard-won project conventions baked into its system prompt (a real XcodeGen cross-target file-sharing bug we found and fixed, testing patterns for code with framework side effects, Digital Crown gotchas) and auto-loaded steering/spec resources. It wires an `agentSpawn` hook that runs `git log`/`git status` at session start, so every invocation opens already grounded in real repo state. It's the workspace default agent.

**Concurrent agents, disjoint file ownership**: two later features (pace-aware reminders, an experimental opt-in sip-detection prompt) were built by two `kiro-cli` agents running truly concurrently, with explicit disjoint file ownership to avoid the concurrent-edit collision this project had already hit once. Both merged cleanly on the first try.

**Real bugs, not just green tests**: Kiro iterated against the real `xcodebuild` toolchain and Simulator until tests passed, catching several bugs invisible to type-checking alone (missing `CFBundleIdentifier`/`WKApplication`/`NSHealthUpdateUsageDescription`, a widget extension missing its `NSExtensionPointIdentifier`). Devin review passes at every milestone caught further bugs post-merge, including a reminder-scheduling regression that would have silently stopped all reminders after the first one fired.

The result: 27+ commits, each independently buildable, tracing a real development history — not one large opaque drop.

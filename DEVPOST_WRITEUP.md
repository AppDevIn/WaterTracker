# WaterTracker — Devpost submission write-up (draft)

Two separate blocks below, each under 300 words, matching Devpost's two required fields. Edit freely before submitting.

---

## Solution write-up (≤300 words)

WaterTracker is a standalone watchOS hydration app - no iPhone companion required. The problem it solves is real: hydration apps that live on your phone get ignored, because the phone is in your pocket when you're thirsty. WaterTracker puts the entire loop on your wrist, including voice.

Home shows an animated liquid-fill visualization of today's progress plus a pace status line. Swipe left to dial an amount with the Digital Crown and pick a beverage type - water, coffee, tea, sports drink, or alcohol, each applying an evidence-based net hydration multiplier (moderate caffeine doesn't meaningfully dehydrate you, so it counts fully; alcohol counts at a conservative half rate) - then confirm, and the app returns you to Home so your water level visibly rises. Swipe again for History with beverage icons, or Settings to override your goal.

An experimental opt-in sip-detection page uses a CoreMotion wrist-gesture classifier - a three-phase state machine rejecting eating, waving, walking, and brushing-teeth false positives - to suggest logging a sip, always requiring confirmation. Pace-aware notifications are pre-scheduled for the whole day so the reminder chain survives even without reopening the app, with actionable Log/Snooze buttons. Say "Hey Siri, log water in WaterTracker" to log hands-free. A WidgetKit complication shows live progress on your watch face with an ambient urgency tint when you fall behind. Your daily goal is read from HealthKit (a 14-day rolling average, since no public water-goal API exists) or set manually. Everything is local-only.

148 unit tests cover every piece of decision logic, built with continuous independent code review, which caught real bugs including a data-loss bug where a notification action wrote to a separate app instance than the visible UI, and a classifier that would have falsely rejected nearly every real sip.

---

## How we used Kiro (≤300 words)

We used Kiro's CLI as the primary implementation engine for this entire build, driven non-interactively and orchestrated task-by-task, never as a single "generate the app" prompt.

**Spec-driven from the start**: every feature, including two mid-build product pivots (crown-dial vs. preset buttons; a static ring replaced by an animated water visualization), went through `.kiro/specs/watertracker-watch-app/{requirements,design,tasks}.md` first, in EARS format, kept in sync with what was actually built. Later features - a rigorous sip-gesture classifier, Siri/App Intents voice logging, beverage-type net hydration - followed the same discipline even more strictly: requirements and design were written and frozen before any implementation code existed.

**A custom project agent with hooks**: `.kiro/agents/watertracker-engineer.json` is a workspace-default agent with hard-won conventions baked into its prompt (a real XcodeGen cross-target file-sharing bug we found and fixed, testing patterns for framework side effects, Digital Crown gotchas) and a working `agentSpawn` hook that runs `git log`/`git status` at session start, so every invocation opens already grounded in real repo state.

**Concurrent agents, disjoint file ownership**: several features (pace-aware reminders, sip detection) were built by kiro-cli agents running truly concurrently with explicit disjoint file ownership, avoiding the concurrent-edit collision this project hit once early on. All merged cleanly.

**Real bugs, not just green tests**: Kiro iterated against the real `xcodebuild` toolchain and Simulator until tests passed, catching bugs invisible to type-checking (missing Info.plist keys, a widget extension missing its extension point identifier). Independent code review passes at every milestone caught deeper bugs post-merge - a reminder chain that would silently die after one fire, a data-loss bug from a stale singleton, and a sip classifier that would have rejected nearly every real sip.

The result: 38+ commits, each independently buildable, tracing a real development history.

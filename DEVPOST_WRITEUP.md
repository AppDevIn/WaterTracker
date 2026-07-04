# WaterTracker - Devpost submission write-up (draft)

Two separate blocks below, each under 300 words, matching Devpost's two required fields. Edit freely before submitting.

---

## Solution write-up (≤300 words)

WaterTracker is a standalone watchOS hydration app - no iPhone companion required. The problem it solves is real: hydration apps that live on your phone get ignored, because the phone is in your pocket when you're thirsty. WaterTracker puts the entire loop on your wrist, including voice.

Home shows an animated liquid-fill visualization plus a small water-drop character whose fill and mood (happy, worried, celebrating) track your progress. Swipe left to dial an amount with the Digital Crown and pick a beverage type - water, coffee, tea, sports drink, or alcohol, each applying an evidence-based net hydration multiplier (moderate caffeine doesn't meaningfully dehydrate you; alcohol counts at a conservative half rate) - then confirm, and the app returns you to Home so your water level visibly rises. History lets you delete or edit any entry; Settings shows exactly where your goal came from (HealthKit, default, or manual).

An experimental opt-in sip-detection page uses a CoreMotion wrist-gesture classifier - a three-phase state machine rejecting eating, waving, walking, and brushing-teeth false positives - to suggest logging a sip, always requiring confirmation. Pace-aware notifications are pre-scheduled for the whole day so the reminder chain survives even without reopening the app, with actionable Log/Snooze buttons. Say "Hey Siri, log water in WaterTracker" to log hands-free. A WidgetKit complication shows live progress with an ambient urgency tint, simplified for Always-On Display. Your daily goal is read from HealthKit or set manually. Everything is local-only and accessible (VoiceOver, Dynamic Type, Reduce Motion).

171 unit tests cover every piece of decision logic, built with continuous independent code review, which caught real bugs including a data-loss bug where a notification action wrote to a separate app instance than the visible UI, and a classifier that would have falsely rejected nearly every real sip.

---

## How we used Kiro (≤300 words)

We used Kiro's CLI as the primary implementation engine for this entire build, driven non-interactively and orchestrated task-by-task, never as a single "generate the app" prompt.

**Spec-driven from the start**: every feature, including two mid-build product pivots (crown-dial vs. preset buttons; a static ring replaced by an animated water visualization), went through `.kiro/specs/watertracker-watch-app/{requirements,design,tasks}.md` first, in EARS format, kept in sync with what was actually built. Later features - a rigorous sip-gesture classifier, Siri/App Intents voice logging, beverage-type net hydration - followed the same discipline even more strictly: requirements and design were written and frozen before any implementation code existed.

**A custom project agent with hooks**: `.kiro/agents/watertracker-engineer.json` is a workspace-default agent with hard-won conventions baked into its prompt (a real XcodeGen cross-target file-sharing bug we found and fixed, testing patterns for framework side effects, Digital Crown gotchas) and a working `agentSpawn` hook that runs `git log`/`git status` at session start, so every invocation opens already grounded in real repo state.

**Concurrent agents, disjoint file ownership**: several features (pace-aware reminders, sip detection) were built by kiro-cli agents running truly concurrently with explicit disjoint file ownership, avoiding the concurrent-edit collision this project hit once early on. All merged cleanly.

**Real bugs, not just green tests**: Kiro iterated against the real `xcodebuild` toolchain and Simulator until tests passed, catching bugs invisible to type-checking (missing Info.plist keys, a widget extension missing its extension point identifier). Independent code review passes at every milestone caught deeper bugs post-merge - a reminder chain that would silently die after one fire, a data-loss bug from a stale singleton, and a sip classifier that would have rejected nearly every real sip.

The result: 50+ commits, each independently buildable, tracing a real development history.

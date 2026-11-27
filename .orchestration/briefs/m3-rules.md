# M3 shared rules (every m3 brief includes these)
Spec: /Users/vincelin/Documents/Peepl/FEATURES-PLAN.md sections 2, 3 and "Phase 3: correct your data". Repo /Users/vincelin/Documents/Peepl, SwiftUI iOS 26+, code in ios/. Base branch `features-v2` (use the base named in your brief). Never push, never touch main.
- Work in your own worktree. If you cannot cd elsewhere: `git checkout -B task/<id> <base>` inside your worktree and verify `git log -1`.
- NEVER read a raw xcodebuild log. Redirect to a file, then read only `tail -40` or `grep -E "error:|failed|Executed"`, or `xcrun xcresulttool get test-results summary --path <xcresult>`.
- Commands from ios/: `xcodegen generate && xcodebuild test -project Peepl.xcodeproj -scheme Peepl -destination 'platform=iOS Simulator,name=<sim>' -derivedDataPath build > /tmp/<id>.log 2>&1` (unit) and `-scheme PeeplUI` (UI). Simulators: iPhone 18 Pro, iPhone 18 Pro Max, iPhone 17e. Unit suites may run in parallel on different simulators with own derivedDataPath. Use `-only-testing` for focus.
- UI tests (scheme PeeplUI): ONLY the lead hands out the UI slot; run UI tests only if your brief says you have it. One UI suite at a time team-wide.
- `EmbeddingSpikeTests` may time out on network under load; rerun alone before calling it a failure.
- Fixtures in ios/PeeplTests/Fixtures/ are frozen; never regenerate.
- UI tests pass `-PeeplSkipOnboarding YES` except OnboardingUITests.
- No new dependencies; nothing new sent to OpenAI; no em dashes in user-facing text; accessibility labels/identifiers on new controls; Reduce Motion fallbacks. Reuse `.glass()`, `Theme`, `PressStyle`, `Motion`, `Nav.say`.
- Existing tests change only where Phase 3 says behavior changes on purpose (`testProfileTodoTagConnectionsDelete` delete steps, `testAddMutualLinksBothWays`). Any other test change must be justified in your report.
- Screenshots (opt-in): in UI tests write PNGs when env `PEEPL_SHOT_DIR` is set (pattern: ios/PeeplUITests/AddAnotherUITests.swift line 64). Name them m3-<what>.png. Run with `PEEPL_SHOT_DIR=<dir>` only when you have the UI slot.
- Do not commit ios/build or the xcodeproj. Commit on your branch. Trailer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Final message = short report: files changed, tests (counts pass/fail), anything surprising. Smallest complete change; no extra features.
- Kill-safety (m3-3, m3-4 especially): `hide()` passed to `nav.deleteWithUndo` may change VIEW state only (e.g. a hidden-ids set). It must never mutate or save the SwiftData model (autosave would persist the delete, e.g. removing from a relationship array). Only `commit()` touches the model. Per item type, a UI test that deletes, terminates the app (XCUIApplication.terminate) before the toast ends, relaunches, and sees the item still there; and a UI test that taps UndoButton and sees the item back.

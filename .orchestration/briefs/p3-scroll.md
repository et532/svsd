# Task p3-scroll: Last talked line; profile keeps its scroll position
Owner: lead   Builder: sonnet
Base: features-v2 at <SHA: filled in after p1 and p2 are merged>. Start with: git checkout -b task/p3-scroll <SHA: filled in after p1 and p2 are merged>
Setup: in your worktree's `ios/`, run `xcodegen generate` first.
Unit tests (from `ios/`):
`xcodebuild -project Peepl.xcodeproj -scheme Peepl -destination 'id=CC980021-0D81-4881-951E-493D55B6DA19' -derivedDataPath build -test-timeouts-enabled YES -default-test-execution-time-allowance 180 -maximum-test-execution-time-allowance 180 test`
Never run two UI test suites at once on this Mac. If the worktree lacks a git-ignored file needed to build, report it.
End every commit message with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Never push. Do not edit `CLAUDE.md`, `PLAN.md` or `DECISIONS.md`.

Goal: show when you last talked, and keep a profile's place when you come back to it.

Files you may touch: `ios/Peepl/Screens/ProfileView.swift`, `ios/Peepl/Screens/Shell.swift`, `ios/Peepl/Components/AskBar.swift` (the "back to <name>" pill), `ios/Peepl/Screens/AddView.swift` (the "Last updated" wording only), `ios/PeeplTests/NavTests.swift`, `ios/PeeplTests/LastTalkedTests.swift` (added by p1; extend it), `ios/Peepl/Services/PeopleStore.swift` (`edit` only, item 3), `ios/PeeplTests/PeopleStoreTests.swift`, `ios/PeeplUITests/*.swift` (tests that reference "Talked today", plus coverage for the scroll).
Do not touch: `Capture.swift`, any other file.

1. In `touch` (ProfileView), replace the standalone "Talked today" pill with a line "Last talked: Today / Yesterday / MMM d, yyyy" (from `person.lastContacted`) plus a "Mark talked today" button, hidden when it is already today. Rename the due card's pill to "Mark talked today" (the due card stays otherwise; no extra line in it). The toast text stays.
   Never show an invented day: p1 stores `lastContacted` as the end of a partial moment date (`2023` -> `2023-12-31`, `2023-12` -> `2023-12-31`, never later than the day it was added). When `lastContacted` equals p1's normalised end of a partial moment date, show "Last talked: 2023" / "Last talked: Dec 2023" (the precision stored on the moment). This also covers the clamped case (a current month or year, so `lastContacted` is an earlier day inside that period). A real day wins: show the full date if a full-dated moment or the manual mark (`peepl.talkedMarks`) is on that day. The button still depends only on whether `lastContacted` is today. Reuse p1's `PeopleStore.contactDay` and `PeopleStore.talkedMarks()`; test this with fixed dates (month, year, clamped, real day wins). Update `MVPFlowUITests.testReachOutAndTalkedToday` and search all tests for "Talked today".
   Add result card (`AddView.swift`, about line 196, two places): "Last updated <date>" becomes "Last talked <date>", since that date is now the meeting date. Keep its month-year format, but the same no-invented-date rule applies (a year-only meeting reads "Last talked 2023", not "Dec 2023"); share one formatter. No test expected the old text when this brief was written; search again.
2. Returning to a profile keeps its scroll position and the matching banner collapse:
   (a) after opening a mutual and going back. Reproduce first; fix only if it resets, and say which you found.
   (b) after "View connections" and then the "back to <name>" pill. `Nav.viewConnections` empties `layers`, so the profile view is destroyed and the pill pushes a new one: the position has to be remembered in `Nav` and restored only through the pill.
   Every other way of opening a profile (list row, mindmap name pill, Find, mutual) opens at the top as now. The newly opened screen itself opens normally.
3. `PeopleStore.edit` must not rewrite a field the user did not change. Saving a Where tile turns a stored job "Unknown" into "" (`edit` and `Edits.init`, PeopleStore.swift about lines 244-266), and name / story may get trimmed. Fix in the shared function, so `EditPersonView` benefits too: write a field only when its value differs from `Edits(p)`. A changed field behaves as now. Unit test: saving one changed field leaves a stored "Unknown" job and untrimmed name / story exactly as they were.

Tests: UI coverage for (b), and for (a) if it was broken; a `NavTests` case for what `Nav` remembers and clears (including a deleted person, `Nav.forget`).
UI tests: same command with `-scheme PeeplUI`, only the classes you touched (`MVPFlowUITests`, `M5FlowUITests`, `EditPersonUITests`). Known: `M5FlowUITests.testProfileTodoTagConnectionsDelete` has hung in its final tap-Back loop before this work; report it, do not treat it as yours without comparing with the base. `M4ProfileUITests/testRemindMePersistsAcrossRelaunch` already fails at `M4UITests.swift:56` on the old base (7170923), so it is not your regression: report whether it still fails, and do not chase it unless the cause is in your files.

Acceptance check: unit tests pass; the touched UI tests pass.
Validator should also check: standard checks; scroll restored at both a part-way (banner collapsed) and top position.
If blocked: stop and report. Do not guess at scope changes.

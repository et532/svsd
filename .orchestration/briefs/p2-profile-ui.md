# Task p2-profile-ui: tag height, Remind me shadow, editable Where tiles
Owner: lead   Builder: sonnet
Base: features-v2 at 7170923. Start with: git checkout -b task/p2-profile-ui 7170923
Setup: in your worktree's `ios/`, run `xcodegen generate` first.
Unit tests (from `ios/`):
`xcodebuild -project Peepl.xcodeproj -scheme Peepl -destination 'id=CC980021-0D81-4881-951E-493D55B6DA19' -derivedDataPath build -test-timeouts-enabled YES -default-test-execution-time-allowance 180 -maximum-test-execution-time-allowance 180 test`
Never run two UI test suites at once on this Mac. If the worktree lacks a git-ignored file needed to build, report it.
End every commit message with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Never push. Do not edit `CLAUDE.md`, `PLAN.md` or `DECISIONS.md`.

Goal: three profile UI fixes.

Files you may touch: `ios/Peepl/Screens/ProfileView.swift`, new `ios/Peepl/Screens/PlaceEditView.swift`, new `ios/PeeplUITests/PlaceEditUITests.swift`.
Do not touch: `PeopleStore.swift`, `Capture.swift` (task p1-data is editing them), `Shell.swift`, `EditPersonView.swift`, any other file.

1. "+ tag", the tag suggestions and the inline tag field are drawn the same height as existing tags (`ProfileChip` with `button: false`), each keeping a 44 pt tap area (`View.hitArea`, Theme.swift). Do NOT shrink the "Talked today" / "Snooze 30 days" pills: they share `chipButton` via `pill()`.
2. "Remind me" (`remindRow`): after opening and closing the menu the card shadow is clipped to a box until it settles. Likely cause (unverified): `.glass(16)` is inside the `Menu` label. Move it outside and verify with a simulator screen recording (`xcrun simctl io <SIM> recordVideo`), before and after. If that is not the cause, report what you saw.
3. Each Where tile (From, Met, Lives now) is a button (accessibility ids `Where-From`, `Where-Met`, `Where-Lives`) opening a small sheet (`PlaceEditView`) with one text field, Cancel and Save. Prefill the current value ("Unknown" shows blank). Save with `PeopleStore.edit(p, edits, in:)` where `edits = PeopleStore.Edits(p)` with only that field changed. Follow the look of `MomentEditView`.
   Met only: "Somewhere" (the placeholder for an unknown meeting place) also shows blank, and saving blank stores "Somewhere". Do this in the UI files only.

Test: one UI test in `PlaceEditUITests.swift`: edit From and Save shows the new value; Cancel changes nothing. Launch it the way `EditPersonUITests` does.
UI tests (only your own class): same command with `-scheme PeeplUI -only-testing:PeeplUITests/PlaceEditUITests`.

Acceptance check: unit tests pass; the new UI test passes.
Validator should also check: standard checks; tag controls match tag height in a screenshot; pills unchanged; the shadow recording or the builder's stated cause; editing one tile leaves the other fields as they were.
If blocked: stop and report. Do not guess at scope changes.

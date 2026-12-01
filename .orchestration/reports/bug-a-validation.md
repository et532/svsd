# Validation bug-a: FAIL

Branch `task/bug-a` (51e351c), base `fix/composer-voice-clip` (85ea7d1). One new visual defect against "text must never be drawn outside the box". Everything else asked for in the brief checks out.

The base branch moved during this run (now 9956185, bug-b3 merged, 2 lines of `Composer.swift` changed). `task/bug-a` merges into it without conflicts, but the merged result was not built or tested.

Evidence folder: `/private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/bug-a-val/`

## Checks run
- `xcodegen generate`, build: ok, no warnings seen for the changed files.
- Scheme `Peepl` unit tests on Peepl-M2: 309 run, 1 skipped, 0 failures.
- `PeeplUITests/VoiceFlowUITests`: 4 of 4 pass. `testSpeechPermissionPrompt` got no system alert, so it passed without asserting anything.
- Other UI tests (the full `PeeplUI` run was stopped, too slow on a loaded machine, so the rest of the suite is NOT verified): pass: AddAnother (2), EditPerson, ItemActions `testFirstMeetingHasNoDelete` / `testMomentDeleteThenUndo` / `testMomentEditPersists`, both "yesterday moment" tests (M4), MVP `testMarkTalkedTodayOverACurrentYearMeeting`, M5 `testAddMutualLinksBothWays`, `testAskBarMicListensInFind`, `testCopyTicksTheTodoItCloses`, `testFindExampleCardAndHandOffToAdd`, `testMicDeniedMessageShowsOverTypedText`, `testMomentWithSomeoneYouKnowOpensExpanded`, `testTypedAddOutlinesNames`.
- Two UI failures, both reproduced on base on the same simulator: `ItemActionsUITests.testMomentDeleteThenKillKeepsMoment` (line 45, "Connections" button not found) and `M5FlowUITests.testProfileTodoTagConnectionsDelete` (3 min timeout in the tap-Back loop).
- No linter installed (swiftlint). Web `tsc` / eslint / tests not run: no web files changed.
- Gaps, measured in screenshot pixels (3x): stop / send circle (120 px) to box top 17-18, right 17-18, bottom 17-18 px (6 pt, differences are circle anti-aliasing) on iPhone 18 Pro class (M2), 17e and 18 Pro Max, single line and long text. Mic frame gives the same 6 pt. Top gap measured on one-line states only (taller boxes have text above).
- Concentric corner: gap along rays from the button centre at 0, +-22.5, +-45, +-67.5, +-90 degrees is 5.7-6.0 pt on a one-line box. Box radius 26 = 40/2 + 6, derived in code.
- Looked at, all fine: recording empty / 1 word / 1 line / long (transcript exactly 144 pt, follows newest words, waveform full width under the text up to Stop); review short and long (mic + send, opens at the end of the note); name fix near the end and after scrolling to the top (scroll position kept); tap plain text to edit; Find composer; profile composer; `tall` variant (via temporary flag); voice-denied message, mic primer (inner radius concentric), mic-off row; typing 1-7 lines with real software-keyboard taps in Add / Find / profile (box grows, text stays inside, caps at 6 lines); onboarding step 5 on all three phones; narrow (17e) and wide (18 Pro Max).
- Not verified: real microphone, physical device, Reduce Motion on screen (code path unchanged in kind), large Dynamic Type.

## Files touched vs allowed
ok: `Composer.swift`, `Waveform.swift`, `OnboardingDemos56.swift` (removes a `Spacer` so the waveform fills the row), `PeeplUITests/VoiceFlowUITests.swift` (one test added, launch args added to the permission test).

## Problems
1. NEW. First spoken words are drawn outside the box while it grows. `ios/Peepl/Components/Composer.swift:102` inserts `transcript` above the waveform row and `:137` (`.animation(snap, value: voice.text.isEmpty)`) animates the box height, so the text is placed at its final position while the background is still 52 pt tall. Screen recording of Add: "Met" straddles the top edge, upper half on the aura, for about 3 frames at 60 fps (about 50 ms), faded. Base does not do this (text sat in the button row, same height). A longer first partial would be expected to show more overflow (not tested). Evidence: `frame-first-word-outside-box.png`, `growvoice.mp4` at about 13.3 s. Possible fixes, untested: remove line 137, or clip the content to the box shape before `.pastel`.

## Not caused by this branch (do not block on these; worth a follow-up)
- Text is drawn well outside the box while the software keyboard is re-appearing with multi-line text. Seen when XCUITest `typeText` hides and re-shows the keyboard; identical on base (`sheet-base-add-type.png`, `sheet-add-nl.png`). It never happened with real key taps. Whether re-focusing the field by hand on a phone triggers it was not tested.
- Stop then review cross-fades the old transcript over the new review note (double text for about 0.25 s, `s-stop-full.png`). Base also cross-fades (`s-stop-base.png`).
- Stop before any words arrive leaves an empty review note: no placeholder and no text field (confirmed on base, `base/stop-empty.png`; same code on the branch).
- No caller passes `tall: true` (base too), so the profile "Add a moment" composer is the normal height, unlike what the brief and CLAUDE.md say.
- Cosmetic: when the transcript is scrolled, the top line is cut 6 pt below the box edge (inside the box).

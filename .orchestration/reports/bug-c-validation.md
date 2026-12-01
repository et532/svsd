# Validation bug-c: FAIL

Branch `task/bug-c` at `01f9fad`, base `85ea7d1` (`fix/composer-voice-clip` when validation started). Simulator Peepl-M4 only.
The base branch has since moved (Composer / Waveform / Speech / Dictation / onboarding / tests, no file in common); the
branch still merges cleanly, but nothing below was run on that merged result.

## Checks run

- `xcodegen generate`, build, `-scheme Peepl` unit tests: PASS (309 tests, 1 skipped, 0 failures).
- Linter: none configured. Type check: the Swift build. Web checks not run (only iOS files changed).
- UI tests on the branch (AddAnother, EditPerson, ItemActions, M4UITests class, MVPFlow, Undo; 180 s allowance): three
  `ItemActionsUITests` hit the time allowance: `testMutualRemoveThenKillKeepsLink`, `testTagRemoveThenKillKeepsTag`,
  `testTodoDeleteThenKillKeepsTodo`. The others that ran passed.
- Those three plus `testFirstMeetingHasNoDelete`, re-run with a 480 s allowance on base AND branch: 4/4 pass on both
  (base 170-191 s, branch 173-183 s for the three). So they are slow tests against a tight limit, not a regression.
- UI tests not run: M5Flow, Onboarding, PlaceEdit, VoiceFlow, and the other classes in `M4UITests.swift`.
- Visual: own temporary UI test with `recordVideo` on base and branch, `Motion.layer` slowed to response 3.0 in both
  (reverted, test file removed). Covered: open and Back from the top and scrolled part way, edge drag held short
  (springs back) and long (leaves), profile from the mindmap with held drag and Back, rest states.
- Experiment: branch with only `.scrollClipDisabled()` removed, same recording (reverted).
- Taps and scrolling: the temporary test passed on both builds (row taps, top and bottom of the list, ask pill, add
  button, view toggle, Sort menu, Settings, swipes).

## Files touched vs allowed

OK: `ios/Peepl/Components/AskBar.swift`, `ios/Peepl/ConnectionsView.swift`, `ios/Peepl/Screens/Shell.swift`.

## What works

- The reported bug reproduces on base (list and ask-bar gradient end in a hard line above the home indicator and short of
  the right edge, on open, Back and held drag) and is gone on the branch: gradient and rows reach the bottom and right.
- Rest state of the list and ask bar looks the same as base (bottom gradient within a few colour levels, aura drift).
- `Recede` gives the same transform as the old `scaleEffect` + `offset` (checked by algebra and row positions in frames).
- Mindmap tab (not transformed) and the profile composer gradient during a held drag show no new edge.

## Problems

1. `ios/Peepl/ConnectionsView.swift:106` (`.scrollClipDisabled()`): new hard edge at the TOP whenever the list is
   scrolled and a profile is opening, closing or held part way by an edge drag. Rows above the scroll view's receded frame
   are now drawn outside the soft scroll-edge effect: sharp, unfaded text ("Emma Ostrowski / ER nurse · Chicago") sits
   over the status bar clock and ends in a straight horizontal line (about 15 pt from the top mid-open, about 10 pt in the
   held drag; up to about 18 pt at full recede by calculation). It stays on screen for as long as the finger holds the
   drag, so it is not an artefact of the slowed animation. Opening a profile with the list at the very top showed none.
   Frames: `FAIL-after-top-edge-opening.png`, `FAIL-after-top-edge-held-drag.png`.
2. Same place: the faded top area is a rectangle that also stops short of the right edge (about x 369 of 402 pt
   mid-open), a faint vertical step. Frame: `FAIL-after-top-right-edge.png`.

For the builder: with line 106 removed the sharp text goes away, but rows are then cut about 12 pt above the bottom
mid-open and a faint top boundary remains, so deleting the line alone does not meet the brief. Base also had a hard top
edge (list cut near the status bar, plain aura above); the brief did not mention it, but the branch's version, with sharp
text over the clock, is a new artefact.

## Not verified

- Physical device.
- Normal-speed recording of the transitions (geometry was checked slowed, plus the speed-independent held drag).
- Reduce Motion (code read only: depth is forced to 0 as before) and AskBar ignoring the keyboard (line unchanged).
- VoiceOver.

Evidence: `/private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/bug-c-val/evidence/`
(videos in `../before/rec.mov`, `../after/rec.mov`, `../exp-noclip/rec.mov`).

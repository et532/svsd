# Validation bug-c (round 2): FAIL

Branch `task/bug-c` at `687b7db` (includes the merge of `fix/composer-voice-clip` at `db5dfc9`, the base), checked in a
temporary detached worktree. Simulator Peepl-M4 only.

## Checks run

- `xcodegen generate`, build, `-scheme Peepl` unit tests: PASS (316 tests, 1 skipped, 0 failures).
- Linter: none configured. Type check: the Swift build. Web checks not run (only iOS files changed).
- Temporary UI test (not in the branch; copy in the evidence folder's parent) with `recordVideo`, `Motion.layer` slowed to
  response 3.0: open, Back, short edge drag (springs back) and long held edge drag, with the sample list at the top,
  scrolled, at the bottom and filtered (2 people). All passed after one fix to my own helper for the 2-row filtered list.
- Tap probe on a scrolled list at rest (18 points), filter pill, back-to-name pill, empty list.
- Existing UI test suite: not run (time box).

## Files touched vs allowed

OK: `ios/Peepl/Components/AskBar.swift`, `ios/Peepl/ConnectionsView.swift`, `ios/Peepl/Screens/Shell.swift`.

## What works

- No hard edge seen at the top, bottom or right while a profile opens, on Back, or in a held edge drag, at rest or
  scrolled. Round 1's sharp text over the status bar and the right-side step are gone. (A held drag's vertical line is the
  profile page's own left edge.)
- Rows fade out under the top controls and the ask bar; nothing is drawn in the status bar or below the ask bar.
- "Connections" title intact at rest; last row (Zara Ahmed) fully visible and unfaded at the bottom of the list.
- Filter pill: shown above the ask bar, survives open / Back / drag, Clear restores the full list. Back-to-name pill:
  shown on the mindmap, reopens the profile at its scroll position, no pill afterwards or on the list.
- Empty list: title, text and three buttons centred, unfaded and hittable; "Try with sample people" loads the list.

## Problems

1. `ios/Peepl/ConnectionsView.swift:108-115` (`.mask`): faded-out rows still receive taps. `.mask` hides pixels but does
   not limit hit testing. With the list scrolled, tapping where nothing is drawn opened a hidden person's profile at every
   point tried (402x874 pt screen):
   - below the ask bar / home indicator: (200,844), (200,852), (200,862), (200,870), (8,824), (397,814)
   - status bar and beside / between the top controls: (200,56), (200,66), (200,75), (200,89), (6,90)
   - e.g. (200,870) is over the invisible "Anna Kowalski" row, (200,66) over the invisible "Adrian Voss" row.
   A user who touches blank space (near the home indicator, between the view toggle and Settings, or on the status bar,
   which iOS users tap to scroll to the top) lands in a random profile. On the base, rows are visibly drawn in those
   places, so this branch turns visible tap targets into invisible ones. XCUITest also reports such rows as hittable.
   Fix required: stop touches reaching rows in the fully faded bands (the mask alone cannot), without blocking the top
   controls, Settings, the ask bar or the Sort button, then re-run a tap probe at the points above and check that
   scrolling still works.
   Evidence: `evidence/taps.txt`, `evidence/FAIL-invisible-row-tap-200-870.png`, `evidence/FAIL-invisible-row-tap-200-66.png`
   (screen just before each tap), `evidence/base-vs-after-rest.png` (base left, branch right).

## Not verified

- Physical device; normal-speed recording (transitions were slowed; the held drag does not depend on speed).
- Reduce Motion and AskBar ignoring the keyboard (not exercised); VoiceOver.
- Mindmap tab transitions and the profile composer gradient specifically (passed in round 1 on the older commit; only the
  mindmap pill states were re-checked here). A long filtered list scrolled under the filter pill.
- Whether the profile opened by each probe tap was exactly the row listed (only that a profile opened).

Evidence: `/private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/bug-c-val2/`
(videos `rec.mov`, `rec-c.mov`; frames in `att/`, `att-c/`, `sheets/`, `evidence/`).

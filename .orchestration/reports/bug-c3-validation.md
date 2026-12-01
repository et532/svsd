# Validation bug-c (round 3): PASS

Branch `task/bug-c` at `f332e32`, base `db5dfc9` (`fix/composer-voice-clip`), fresh temporary detached worktree.
Simulator Peepl-M4 only, 402x874 pt.

## Checks run

- `xcodegen generate`, build, `-scheme Peepl` unit tests: PASS (316 tests, 1 skipped, 0 failures).
- Linter: none configured. Type check: the Swift build. Web checks not run (only iOS files changed).
- `PeeplUITests/ConnectionsEdgeUITests`: PASS. Negative control (`ConnectionsView.swift` put back to `687b7db`): it
  FAILS at "top 200,56 opened a profile", so it does detect the bug.
- Temporary probe tests (not in the branch). The long one hit my own 6-minute allowance during its last step
  (open / Back / drag), after all taps, scroll drags and the status bar tap had reported; the held drag and three rest
  points were then run in a short second test, which passed.
- Rest of the UI suite: not run (time box).

## Files touched vs allowed

`ios/Peepl/Components/AskBar.swift`, `ios/Peepl/ConnectionsView.swift`, `ios/Peepl/Screens/Shell.swift`: allowed.
Extra: `ios/PeeplUITests/ConnectionsEdgeUITests.swift` (new test, not on the brief's list; the re-check request names it).

## Results

- Blank areas, at rest and scrolled: no tap opened a profile, at 22 points each (status bar and top controls row down to
  y=88, below y=812 including corners and beside the ask bar). Covers the round 2 points except (200,89) and (6,90),
  which sit where the fade starts and were not re-probed.
- Visible rows still open: (200,100), (200,130), (200,450), (200,740), (200,778), (8,800) scrolled; two at rest.
- Mindmap / Connections toggle, Settings, ask bar, mic area and add button respond at rest and scrolled. In the long
  probe the toggle did not switch once at rest, right after a probe that had left Add / Find closing; a fresh retry
  switched. Its (55,64) point is above the 44 pt toggle button, so no response there is expected.
- (325,815), between the ask pill and the add button, opens Add or Find (not a profile; which one was not checked).
  At rest, (8,870) and (397,870) first read as "layer open" for the same carry-over reason; fresh retries opened nothing.
- Sort menu opens and re-sorts (Z–A checked). Scrolling up and down from the middle and up from y=775 works. Status bar
  tap scrolls to the top.
- Visual: rest, scrolled, sorted, open, Back and held edge drag show no new artifact or hard edge.

## ConnectionsEdgeUITests: meaningful, with limits

It fails without the fix and ends with a positive check that a visible row opens. Limits: it stops at the first failure
(the negative control proved only the top half), assumes one swipe puts rows under both ends without asserting it,
probes only after scrolling, goes to y=85 at the top, and does not cover scrolling, Sort or the controls.

## Problems

None blocking. One minor behaviour to know about: a drag that starts in a fully faded band (tried at y=75 downward and
y=850 upward, x=200) does not scroll the list; the new shields (`ConnectionsView.swift:117-125`) take the touch. Not
compared with `687b7db`. It follows from blocking touches there.

## Not verified

- Physical device (including real finger slop at the band edges and the home swipe).
- Transitions at slowed speed on this commit (normal-speed recording plus held drag only; the fix adds no drawing).
- Reduce Motion, keyboard, VoiceOver, mindmap transitions, profile composer gradient, empty list and filter pill on this
  commit (empty list and pill states were checked in round 2).

Evidence: `/private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/bug-c-val3/`
(`probes.txt`, `neg.log`, `shots.png`, `openback.png`, `drag.png`, `rec.mov`, `rec2.mov`; `openback.png` ends on the home
screen because the long test was stopped by its time allowance).

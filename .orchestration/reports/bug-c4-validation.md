# Validation bug-c4: PASS

Branch `task/bug-c4` at `82c3e0a`, compared with `ac97778` (previous state) and `85ea7d1` (app base). Xcode 27.2, iOS 27.2, iPhone 18 Pro simulators only. Not checked on a device or a phone without a home indicator.

Evidence folder (session scratchpad, temporary): `/private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/val-c4`

## Checks run

**1. Controls do their own thing: PASS.**
- Own throwaway UI probe: Add person, ask pill, ask mic, Settings and view toggle (both ways), at rest, scrolled, scrolled + 23 pt, and after Add, Find, Settings, profile Back and profile edge swipe. Sort at rest, nudged under the top fade, and after returns.
- 168 control taps: 164 as expected. The other 4 are correct app behaviour: 2 hit a Sort button already scrolled off screen (y = -5), 2 hit a Sort button lying fully behind Settings (Settings opened). The 8 list-toggle taps also passed. No tap opened the row underneath.
- The bug reproduces on `ac97778`: the new `testControlsOverRowsTakeTheirOwnTaps` fails there ("Add person did not open its screen"), and Add person did nothing on its empty list. Both work on `82c3e0a`.

**2. Hidden rows open nobody, visible rows open: PASS.**
- Top, 49 taps (y 2 to 88): 40 nothing, 9 Settings (on the button). 0 profiles.
- Bottom (y 814 to 871), 58 taps: 25 nothing, 24 Find, 9 Add. 0 profiles. The Find / Add hits are the ask bar's touch slop, up to about 14 pt beside it.
- Visible rows opened at y 92 to 175 (top fade; y 99 to 150 also after Find, Add, Settings and a nudge), 440, 700, 762 and 776.

**3. No hard edge when a profile opens: PASS.**
- Recorded `tr-head.mov` and `tr-base.mov`: open (middle, low, top row), Back, held edge swipe, swipe out.
- `85ea7d1` shows horizontal lines at the bottom and top (left-margin brightness steps of 55 to 75 grey levels near y 2500 px, and 32 to 57 near y 220 px except when opening the top row; visible in `tr/pair-swipe.png`, `tr/edge-bottom.png`, `tr/edge-top.png`).
- `82c3e0a`: no such line in the frames viewed. Its largest steps (22 bottom, 16 top) were pill and avatar outlines in the crops checked.

**4. List looks as on `ac97778`: PASS.**
- Same title and row positions at rest, scrolled, end of list, back at top, empty list and two-person list. Same soft fade at both ends. Rows do not move while the keyboard is dismissed. Side by side: `cmp1.png` to `cmp3.png`.
- Differences seen: the aura animates; the first-run callout and one parsed subtitle ("· Acme") differed between simulators (this commit touches neither area). One extra short drag landed at different offsets between runs (probably pre-existing item 3).

**5. Tests**
- Unit (scheme `Peepl`): PASS. 316 run, 1 skipped, 0 failures.
- Full UI suite (scheme `PeeplUI`) on `Peepl-M2`: 48 run, 40 passed, 8 failed.

| Failure | `82c3e0a` M2 | `85ea7d1` M2 | `82c3e0a` clean sim | `85ea7d1` clean sim |
|---|---|---|---|---|
| 4 `ItemActionsUITests ...ThenKill...` (Moment, Mutual, Tag, Todo) | fail | fail | pass with 400 s allowance (see below) | pass |
| 3 `M4ProfileUITests` (DateAddedStaysAfterRelaunch, DateDeleteThenKillKeepsDate, RemindMePersistsAcrossRelaunch) | fail | fail | pass | pass |
| `M5FlowUITests.testProfileTodoTagConnectionsDelete` | hang | not run on M2 | not completed (M2 hang stands; store is in memory) | hang |

- The 7 disk-store failures are environmental: `Peepl-M2` holds a store this code cannot open ("Peepl can't open your people", `unknownDataStoreSchema`, seen in the head recordings; base fails at the same lines with near-identical durations). The brief warns about M4; M2 is affected too. `Models.swift` is not changed by the branch.
- **Timing caveat at the brief's settings (180 s default).** The 4 Kill tests sit right at the limit on a clean simulator. With no other test runs going: head 176.8 / 177.7 / 181.8 / 182.8 s, and in an earlier run 173.1 / 187.0 / 181.0 / 181.1 s; base 171.9 / 179.9 / 178.1 / 173.1 s (earlier, with other runs going: 171.3 to 175.4 s). Head was over 180 s in 5 of 8 timings, base in 0 of 8; head about 2 to 4 % slower on average. All passed functionally. Cause of the gap not determined (noise or real). Expect some timeouts on head with the 180 s default.

**Add and voice tests ran on the right screen:** recordings from the head suite checked (`sheets/`): both AddAnother tests, all four VoiceFlow tests, `testYesterdayMomentFromAdd`, `testYesterdayMomentFromProfileComposer`, and the M5 typed-add, moment, mic-denied, Find-to-Add, no-match and add-mutual tests. All reached the Add screen. One passes without testing its subject (pre-existing item 1).

**Linter / type check:** no Swift linter found; the build succeeded. Web `tsc` / `eslint` not run: nothing outside `ios/` was in the diff from `85ea7d1`.

## Files touched vs allowed
The brief lists no allowed files. Against `ac97778` only `ios/Peepl/ConnectionsView.swift` and `ios/PeeplUITests/ConnectionsEdgeUITests.swift` changed, both in scope.

## Problems
Nothing blocking. Non-blocking, in this branch:
- `ios/PeeplUITests/ConnectionsEdgeUITests.swift:44` only waits for "Close", which Add and Find both have, so Add person opening Find (or the reverse) would pass. Assert each screen's heading.
- Same file, lines 17 and 29: `buttons["Back"]` also matches the Add / Find close button (identifier "Back", `Shell.swift:326`), so "a visible row still opens" would pass on Add or Find. Use `buttons["More"]`.
- The committed tests do not cover the ask mic, view toggle, Sort or the return-from-screen cases, and the old taps beside the ask bar were removed (those points open Find / Add, checked above).
- Drags starting in the 27 / 28 pt end strips should not scroll (documented for `ac97778`; not re-tested here).
- The main checkout's `CLAUDE.md` still names `ConnectionsView.shield`, which this commit removes. Update on merge.

Pre-existing, not caused by this commit:
1. `VoiceFlowUITests.testSpeechPermissionPrompt` passes without testing anything: it stops at the in-app mic primer, logs "M4 ALERT: no alert" and "found=false", and asserts only if it tapped Don't Allow (`VoiceFlowUITests.swift:96`). Same on `85ea7d1`. One extra base run on another simulator failed instead ("No matches" for Add person; the test does not wait before that tap).
2. The M5 hang: with the debug launch argument `-findQuery`, after Back from the opened profile, Find's X does not close Find (same on `85ea7d1`), so the test's loop never ends. With a typed query the X closes Find normally. Cause not investigated.
3. After Mindmap then Connections, the first 20 pt drag moves the list about 145 pt (measured on `85ea7d1` and `ac97778`; the same offset appeared on `82c3e0a` in the probe matrix).

## Cleanup
Temporary worktrees, build folders and the throwaway simulator `Peepl-ValC4` removed; `Peepl-M3` and `Peepl-MVP1` shut down again. `Peepl-M2` now has the `85ea7d1` build installed (its data was not erased). No source edited, nothing committed.

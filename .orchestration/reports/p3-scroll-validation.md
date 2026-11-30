# Validation p3-scroll: PASS

Branch `task/p3-scroll` at ebd4c83, base a73151f. Includes the orchestrator amendment ("Mark talked today" is hidden only when the line reads "Today").

Checks run:
- Unit tests (`-scheme Peepl`, simulator CC980021): 302 tests, 0 failures, 1 skipped.
- Touched UI classes (`MVPFlowUITests`, `M5FlowUITests`, `EditPersonUITests`): all pass except `M5FlowUITests.testProfileTodoTagConnectionsDelete`, which exceeds the 3 minute allowance in its final tap-Back loop (`M5FlowUITests.swift:113`). Base a73151f does the same. This is the known hang in the brief.
- All other UI classes (28 tests): 20 pass, 8 fail on CC980021. The same 8 fail on base on that simulator, same lines, similar durations: `ItemActionsUITests` Moment/Mutual/Tag/Todo "ThenKill" (`ItemActionsUITests.swift:45`); `M4ProfileUITests` testDateAddedStaysAfterRelaunch, testDateDeleteThenKillKeepsDate, testRemindMePersistsAcrossRelaunch (`M4UITests.swift:56`); `VoiceFlowUITests.testSpeechPermissionPrompt`. Cause (seen in the screen hierarchy on both): the simulator's on-disk store gives `unknownDataStoreSchema`, so the app shows "can't open your people". The branch does not change the models.
- Those 8 on a fresh temporary simulator, branch: 6 pass at the 180 s allowance; the Mutual and Todo "ThenKill" tests exceed it, then pass at 420 s (189 s, 180 s). Base on a fresh simulator at 420 s: Moment 182 s, Mutual 173 s, Todo 174 s, all pass. These tests sit at the limit on base too.
- `testRemindMePersistsAcrossRelaunch` still fails at `M4UITests.swift:56` on CC980021 and passes on a clean store.
- Temporary probe tests (a scratch copy, not committed), all pass:
  - open mutual then Back, part-way with the banner collapsed: same frame before and after (item 2a is not broken);
  - View connections then pill, part-way, twice, then scrolling and adding a moment (scrolls to the new moment, line reads "Today", button gone);
  - View connections then pill from the top (short profile): same frame, banner expanded.
- Amendment: unit and UI tests show a current-year meeting reads the year with the button, and tapping makes it "Today" and hides the button.
- "Talked today" search: only the "Marked as talked today" toast and the new wording remain. No "Last updated" left.
- Type check: the iOS build compiles. `tsc` / `eslint` / web tests not run: no web file changed.
- Both commits carry the required Co-Authored-By line.

Files touched vs allowed: ok (10 files, all on the list).

Problems (none blocking):
- `ios/Peepl/Screens/ProfileView.swift:534-536`: `LastTalked.shown` does not use `PeopleStore.contactDay` as the brief asked; it prefix-matches, which the clamped case needs. It is broader: any `lastContacted` inside a partial meeting's period, with no full-dated moment or mark on that day, reads as the period. `peepl.talkedMarks` is not in backups (`Backup.swift`), so after a restore on another phone a marked day inside such a period would read as the period and the button would return (from reading the code, not run). Less precise, never an invented day.
- `ios/Peepl/Screens/ProfileView.swift:554`: `monthYear` takes month names from `Calendar.current`, while full dates on the same line use `en_US_POSIX`; mixed wording on a non-English or non-Gregorian phone (not run). The helper logic was moved from `AddView`.
- The branch's UI coverage only exercises the part-way pill case; the top position is covered by `NavTests` alone (verified here by probe).
- Outside this branch: "Met Rae Okonjo in 2026 at a book club" saves From = "2026" (seen in a screenshot; `Capture.swift` is unchanged by the branch).
- Environment: CC980021 needs its app data reset before disk-store UI tests can pass there.

Not verified: a real device; the reopen animation frame by frame (whether it shows the top before jumping).

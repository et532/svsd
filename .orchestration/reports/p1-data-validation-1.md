# Validation p1-data: FAIL

Branch `task/p1-data` at 28d8be6, base 7170923. Checked in a temporary detached worktree (removed afterwards).

Checks run:
- Acceptance (unit test command from the brief, simulator A8EE0C70): PASS. 290 tests, 1 skipped, 0 failures. All 17 `LastTalkedTests` ran and passed. The build compiles; no new warnings seen in the touched files (the one in `PeopleStore.swift:304`, `undoDelete`, is in code this branch did not change).
- Allowed files (`git diff --name-only` against 7170923): PASS.
- No schema or backup change: PASS (`Models.swift`, `Backup.swift` untouched).
- `git diff --check`: clean. No Swift linter configured or installed. Web `tsc` / `eslint` not run (no web files changed).
- UI tests: NOT run (not part of the acceptance check; another UI suite was running on this Mac).
- Rule coverage: every rule in the brief has a unit test, except the case under Problem 1.
- Changed old tests (changed, not deleted): `AddFlowTests` lastContacted assert; `PeopleStoreTests` create-person to-do assert, disk round trip, `testAddNoteToExisting...` (renamed to `...MovesLastContactedAndLinks`), `testNewTodoSortsLastEvenWithEarlierId`, `testPastMeetingSetsFirstMomentDate`, and the life-stage label test (sets `metDateUnknown = false`).

Files touched vs allowed: ok (`PeopleStore.swift`, `Capture.swift`, `MomentEditView.swift`, `PeeplTests/AddFlowTests.swift`, `PeeplTests/LastTalkedTests.swift`, `PeeplTests/PeopleStoreTests.swift`).

Problems:

1. Blocking. An existing dateless person loses "Met in college" after a new note, and shows a made-up meeting date. Brief: "Old dateless people must still read 'Met in college'."
   - Where: `ios/Peepl/Services/PeopleStore.swift:76` (`addNote` now calls `moveLastContact`) and `:216` (`editMoment` moving forward), with the fallback in `ios/Peepl/Logic/Capture.swift:442-443`, which needs `first.date == lastContacted` when `metDateUnknown` is false (everyone saved before this change).
   - Reproduced for `addNote` with a throwaway test (not committed): old-style person (flag false, first moment and lastContacted 2025-03-01, story "Met Pat Lowe in college") reads `Met in college`; after `addNote(Draft(), note: "Coffee")` it reads `Met Mar 2025`. The `editMoment` path is read from the code, not run.
   - New in this branch: at the base, `addNote` did not move `lastContacted`, so the label survived a note. The second commit fixes this for newly created people only; the code comment at `Capture.swift` records the rest as a limit. No test covers an old person plus a later note (`LastTalkedTests.testLifeStageLabelOnlyWithoutADateInTheStory` stops before any note).
   - Possible fix (for the builder): before `lastContacted` moves, if the person currently reads as dateless, set `metDateUnknown = true`. This changes an existing flag only on a user action; the lead should confirm that fits "no migration". `addMoment` and `talkedToday` already flipped the label at the base; the same fix would cover them.

Non-blocking, for the lead:
- Partial date in the current period (follows the brief's rule literally): "this month" saved on the 10th gives lastContacted = the 10th; on the 20th `contactDay("2026-11")` is the 20th, so re-dating or deleting that moment does not match (`PeopleStore.swift:201`) and lastContacted is not recalculated. Read from the code, not run.
- `MomentEditView.savedDate` recomputes "today": a sheet held open across midnight on a current-period partial date would rewrite the stored string. Very unlikely. Not run.
- `peepl.talkedMarks` is not in the backup (as briefed), so after a restore on another phone a "Talked today" mark is lost; a restored person can also pick up an old mark left by a deleted id.
- `createPerson` setting `metDateUnknown` for a life stage with no date is not asked for by the brief; it uses an existing field and is tested.
- Both test logs contain CoreData "Cannot use staged migration with an unknown model version" lines at app-host launch on this simulator. No model file changed here, so probably leftover simulator data; cause not verified.

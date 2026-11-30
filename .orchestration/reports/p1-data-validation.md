# Validation p1-data: PASS

Branch `task/p1-data` at a4a70f5, base 7170923 (confirmed merge base).

Checks run:
- Acceptance: unit test command on simulator A8EE0C70 after `xcodegen generate`, in a temporary detached worktree: TEST SUCCEEDED, 293 tests, 1 skipped, 0 failures.
- Changed files (`git diff --name-only 7170923 task/p1-data`): 6, all allowed.
- No change to `Models.swift` or `Backup.swift` (no schema or backup change). `metDateUnknown` is an existing field that backup already exports and restores.
- `MomentEditView.swift`: date handling only.
- Existing tests: changed, none deleted (one renamed: `testAddNoteToExistingKeepsLastContactedAndLinks` to `testAddNoteToExistingMovesLastContactedAndLinks`).
- Every rule in the brief has a test (mostly `LastTalkedTests.swift`).
- Commit trailers present.
- Not run: UI tests (not in acceptance; another UI suite was running on this Mac). Web tsc / eslint / tests not run (diff is only under `ios/`). No Swift linter run. Nothing checked on a device or by hand.

Files touched vs allowed: ok (`Logic/Capture.swift`, `Screens/MomentEditView.swift`, `Services/PeopleStore.swift`, `PeeplTests/AddFlowTests.swift`, `PeeplTests/LastTalkedTests.swift`, `PeeplTests/PeopleStoreTests.swift`).

Problems: none blocking. Minor edge cases, found by reading the code (not reproduced by a test):

1. `PeopleStore.swift:21,208,222-223`: a partial date covering the current month or year is clamped to "today" at the time of each check, so its value drifts. Example: "met Sam this month" on Nov 10 gives first moment `2026-11`, last talked `11-10`. On Nov 20 the user re-dates that moment to `11-15`: old value is now `11-20`, so it is not "later" (no forward move) and not equal to `11-10` (no recalculation). Last talked stays `11-10`, older than the moment. Re-dating to `11-03` likewise leaves `11-10`. This follows the brief's wording literally; the gap is in the rule.
2. `Capture.swift:440-444`: for a life-stage note with a day-level date ("yesterday ... in college"), first moment and last talked are now equal, so only the story text keeps the date visible. If the user later edits the story and removes the date phrase, the label becomes "Met in college", and the next last-talked change sets `metDateUnknown` permanently (`PeopleStore.swift:27`). This is the brief's suggested approach.
3. Talked marks are not in backup (as the brief requires) and a Replace restore does not clear them, so after a restore a stale mark for the same id can be used in a recalculation, and on a new phone there are none.
4. Test hygiene: older tests that call `talkedToday` (`NudgesTests`, `PeopleStoreTests`) now leave `peepl.talkedMarks` in the simulator's UserDefaults. No failure results today.

Merge note: `features-v2` has moved past the base, but only in docs and briefs.

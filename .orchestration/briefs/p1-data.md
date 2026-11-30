# Task p1-data: last-talked and to-do rules
Owner: lead   Builder: sonnet
Base: features-v2 at 7170923. Start with: git checkout -b task/p1-data 7170923
Setup: in your worktree's `ios/`, run `xcodegen generate` first.
Unit tests (from `ios/`):
`xcodebuild -project Peepl.xcodeproj -scheme Peepl -destination 'id=A8EE0C70-D757-4E13-A0B9-AEDFD078CE36' -derivedDataPath build -test-timeouts-enabled YES -default-test-execution-time-allowance 180 -maximum-test-execution-time-allowance 180 test`
Never run two UI test suites at once on this Mac. If the worktree lacks a git-ignored file needed to build, report it.
End every commit message with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Never push. Do not edit `CLAUDE.md`, `PLAN.md` or `DECISIONS.md`.

Goal: "last talked" follows real meeting dates, and notes stop creating to-dos out of interests.

Files you may touch: `ios/Peepl/Services/PeopleStore.swift`, `ios/Peepl/Logic/Capture.swift`, `ios/Peepl/Screens/MomentEditView.swift` (date handling only), `ios/PeeplTests/*.swift`.
Do not touch: `Models.swift` (no schema change), `Backup.swift`, `ProfileView.swift`, any other file.

## Last talked
- `lastContacted` = newest moment or the last manual "talked today" mark, whichever is later. It stays a full `yyyy-MM-dd`.
- One normalising function, with `today` injected: `yyyy-MM` -> last day of that month, `yyyy` -> Dec 31, never later than today. (Not `padDate`, which is for sorting and uses mid-period.)
- The manual mark has no field today. Keep it in UserDefaults (`peepl.talkedMarks`, person id -> day), like the snooze in `Nudges.swift`. `talkedToday` writes it. `createPerson` clears any mark for its id (ids are reused after a delete). `delete` leaves it (Undo needs it).
- `createPerson`: `lastContacted` = normalised `Capture.parseMetDate(note, ...)`; no date (including life stage only) = today. The first moment keeps its partial date as now.
- `addNote`: move `lastContacted` forward to the new moment's date; clear the snooze only when it moves. (Its moment stays dated today, as now.)
- `editMoment`, date changed to later: move forward, same snooze rule. Date unchanged: leave `lastContacted` alone.
- Recalculation after edit / delete: only when `lastContacted` equals the normalised old date of that moment (so existing data is never rewritten otherwise). Result = later of the newest normalised remaining moment and the mark. With neither, keep the value.
- `MetDate.label(for:)` (Capture.swift) treats "life stage and first moment on the `lastContacted` day" as no known date. With the new rule, a note like "Ran into Sam yesterday, we were in college together" would wrongly read "Met in college". It must show the date. Keep `lifeStage` stored (search uses it). Suggested: also require `parseMetDate(p.story, ...) == nil` for dateless. Old dateless people must still read "Met in college".
- `MomentEditView`: a partial date (`2023`, `2023-05`) does not parse, so the picker shows today and Save rewrites the date to today even if untouched. Saving without changing the date must keep the stored string.

## To-dos (`createPerson` and `addNote`)
- Follow-ups stay.
- A goal becomes "Ask about their plan to X" (strip a leading "Wants to" / "Want to", any case). Dedupe against the follow-up BEFORE rephrasing.
- Interests (`draft.remember`) never become to-dos. Tags only: `createPerson` already tags them; `addNote` must add the interest tag too (reuse Capture's `interest` logic, no copy; no duplicate tag).
- Never invent activities.

No migration: existing saved data is not rewritten.

## Tests (fixed dates; reset the UserDefaults keys you touch)
One per rule above: normalisation (month, year, clamp to today, leap February), createPerson with a past month / year / day / life stage only / no date, addNote forward and not backward with snooze, editMoment forward, recalculation with a partial moment date and with a manual mark on the deleted day, the label case, to-do rules including dedupe, interest tag from addNote.
Existing tests that assert the old behaviour must be changed, not deleted: `PeopleStoreTests` (interest to-do "Loves trail running" in two tests, `testAddNoteToExistingKeepsLastContactedAndLinks`, `testPastMeetingSetsFirstMomentDate`), `AddFlowTests` (about line 36-43). Name each changed test in your report.

Acceptance check: the unit test command passes with 0 failures.
Validator should also check: standard checks; no schema or backup change; every rule above has a test.
If blocked: stop and report. Do not guess at scope changes.

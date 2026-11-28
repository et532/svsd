# m4-3 validation: PASS (with one flake and minor notes)

Branch task/m4-3 @ 8ea69d5, base 43fe720. Worktree /private/tmp/claude-501/v43 (removed after).

## Files changed (allowed): ConnectionsView, KeyDateEditView, PeopleStore, KeyDatesTests, M4UITests. No schema change, no AI/network code touched.

## Tests
- Unit (iPhone 17e): 265 tests, 1 skipped, 0 failures. Includes new testSaveRejectsLeapDayInNonLeapYear (1990 rejected, 1992 and no-year accepted); leap-day comingUp test already exists (KeyDatesTests, 29 Feb on 2027-02-20 -> 8 days).
- PeeplUI full (iPhone 17, uninstalled first): 40 run, 39 passed, 1 failed: M5FlowUITests.testTypedAddOutlinesNames (M5FlowUITests.swift:239, add-result card not found in 30 s). Unrelated to this branch (Add flow); rerun alone: passed (23.7 s). Failure screenshot could not be exported (xcresulttool manifest was empty); treat as load flake. Verdict counts it as 40/40 after rerun, but not a clean single run.
- testComingUpOnConnections passed (44.5 s). Other passes: AddAnother x2, EditPerson, ItemActions x13, M4Profile x5 (incl. ComingUp), M4UITests x1, M5Flow x11 (+ the flake), Onboarding x2, Undo x1, VoiceFlow x3.
- Contention: the design-audit PeeplUI run (xcodebuild pid 76972, iPhone Air) was running the whole time; mine used iPhone 17, separate derivedData. Total run 2270 s, slow, which likely caused the flake. I did not touch the other run. None of my runs are left running.

## Checks
- Hidden when empty: yes (`if !coming.isEmpty`). Hidden when a filter is on: yes (`nav.showFilter == nil`). Connections has no search field, so nothing to hide there.
- Max 5 / 14 days: come from KeyDates.comingUp, not duplicated. Note: the `.filter { person != nil }` runs after the prefix(5), so orphaned dates could take slots (theoretical, minor).
- Labels Today / Tomorrow / In N days; sub line "Birthday · today". Tap pushes .profile(p.id) (UI test confirms profile opens).
- Accessibility: element ignores children, isButton trait, label "name, label, when", id ComingUp-<label>, header trait on title. Note: id is by label only, so two same-label dates (e.g. two Birthdays) share an id.
- Style: .glass(20), PressStyle(scale 0.98), no new animation (so Reduce Motion unaffected). No em dashes in the diff.
- saveKeyDate rejects 29 Feb with non-leap year (calendar round trip, line ~244). Edit sheet: maxDay is calendar-based only when month is Feb and year toggle on; with the toggle off it stays 29, and day clamps run only on changes, so a saved year-less 29 Feb is not lost on open. Caveat (minor): toggling year on and choosing a non-leap year clamps day to 28 permanently even if toggled back off. Not unit-tested for the sheet, read only.
- Screenshot m4-coming-up.png: Coming up title, one row, then the normal list; no clipping, no overlap with top controls or the Connections title. Reach out was not present in that shot, so overlap with Reach out is not visually verified (spacing code: 8pt bottom padding between sections, same style).

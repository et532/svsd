# m4-2 validation: PASS (one minor finding, one unrelated flake)

Branch task/m4-2 @ 0f7c770, base c077a36. Files changed: KeyDateEditView.swift (new), ProfileView.swift, PeopleStore.swift, AIRankDraftTests.swift, KeyDateStoreTests.swift, M4UITests.swift. All on the allowed list; no Models.swift change (no schema change).

## Runs
- Unit (iPhone 17e, uninstalled first): 264 tests, 1 skipped, 0 failures.
- PeeplUI (iPhone 18 Pro Max clone, uninstalled first): 39 tests, 1 failure: AddAnotherUITests.testExistingNameChooser (47 s). Rerun alone: passed (24 s). Another session's PeeplUI run (sim 2B70BB2C, 3 xcodebuild procs) was active the whole time; tests took 100-175 s each from contention. Treated as contention flake, unrelated to this diff (no AddAnother/Capture files touched). I did not capture the failure screenshot.
- M5FlowUITests.testCopyTicksTheTodoItCloses passed (22 s), so FLAKE-ONLY does not apply.
- Named UI tests, all passed: M4ProfileUITests 5 (testRemindMePersistsAcrossRelaunch, testDateAddedStaysAfterRelaunch, testDateDeleteThenUndo, testDateDeleteThenKillKeepsDate, testYesterdayMomentFromProfileComposer) + M4UITests 1 (testYesterdayMomentFromAdd) = 6 with the composer 'yesterday'; ItemActionsUITests 12; EditPersonUITests 1; UndoUITests 1; M5FlowUITests 12.
- No worktree runs left in the background; temp worktree removed.

## Checks
- hide() for key dates: removeWithUndo (ProfileView:145) hides via @State `hidden` set only; commit calls PeopleStore.deleteKeyDate. OK. Kill test uses -PeeplToastSeconds 120 (disk) and passes.
- Remind choices: Auto/2 weeks/1 month/3 months/6 months/Never write nil/14/30/90/180/0; Nudges.threshold honors nil=auto, 0=never, d=d. OK. Unit test covers set + updatedAt.
- AI payloads: test testKeyDatesAndRemindAreNeverSent runs draft + rank and asserts bodies lack label, id, year, "remind", 77. Code: AIClient.facts is not touched and PersonInfo does not carry them. Test covers draft and rank only; parse/live/transcribe tasks are not exercised (they take note text only, not read-verified line by line).
- Backup Merge and Replace keep key dates and remindEveryDays (unit test, version 2). Cascade delete with person tested. No Backup.swift change.
- Tint: .tint(Theme.ink) on the sheet; screenshot shows legible pickers and toggle. No em dashes found in the new Swift or UI test file. Accessibility labels/identifiers present on rows and the Remind me value. Reduce Motion: uses go()/tr() helpers like the rest of the profile.
- Screenshots: m4-remind-me (menu OK, no clipping), m4-dates-section (OK), m4-add-date (no clipping; keyboard not showing in the shot, so keyboard overlap was not visually verified; sheet is a ScrollView with scrollDismissesKeyboard).

## Finding (minor, not blocking)
Impossible dates: saveKeyDate (PeopleStore.swift, new function) rejects empty label and 31 Apr / 30 Feb, but accepts 29 Feb with a non-leap year given (e.g. 29 Feb 2001), because the year is ignored on purpose and the picker allows Feb 29 with any year. Fix: in saveKeyDate, when year != nil, also require the date to exist in that year (e.g. DateComponents(year:month:day:) round trip), and add a test.

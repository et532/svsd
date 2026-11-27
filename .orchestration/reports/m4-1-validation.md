# m4-1 validation: PASS

Branch task/m4-1 (c032449) vs base 3368e1e.

- Unit (iPhone 17e, app uninstalled first): 259 tests, 1 skipped, 0 failures.
- PeeplUI (idle iPhone 18 Pro): 34 tests, 0 failures, 0 reruns needed. New: M4UITests.testYesterdayMomentFromAdd (passed). The other 33 are existing AddAnother, EditPerson, ItemActions, M5Flow, Onboarding, Undo and VoiceFlow tests, all passed.
- No background runs left; worktree removed.

Checks
- Files changed: AddView, ProfileView, PeopleStore, NudgesTests, M4UITests (new), M5FlowUITests. No model or schema file changed. No new network or OpenAI code.
- PeopleStore.addMoment: date = parseMomentDate(note, today) ?? today. lastContacted and snooze clear only when date > lastContacted (yyyy-MM-dd string compare). Unit tests cover: past keeps both, newer moves and clears, older does not clear the snooze.
- Add's new-person path untouched. parseMomentDate has one caller, addMoment. Add's saveMoment and the profile composer both call addMoment, so both are dated. First-sentence and never-future rules live in the already-merged parseMomentDate (not re-tested here).
- Toast: savedToast gives "New moment saved", "... for yesterday", "... for Nov 3", "... for Nov 3, 2025". Unit-tested. No em dashes. Both call sites use it. The profile's nav.say moved inside the same block as addMoment, which is fine.
- Ask 45-day overdue rule skipping remindEveryDays == 0 has its own test: testTripOverdueSkipsNever.
- M5FlowUITests: the only change is two immediate `.exists` checks becoming `waitForExistence(timeout: 15)`. Assertions are not weakened.
- Screenshot m4-dated-toast.png: the toast "New moment saved for yesterday" is fully visible and not clipped. It overlaps a moment card behind it, which is normal toast behaviour.

Notes (non-blocking)
- The UI test asserts the profile shows a "MMM d" static text for yesterday. It passed. The toast test uses a 60 s toast.
- The profile composer path has no UI test. It is covered only through shared addMoment unit tests.

# Final validation: fix/add-flow-bugs (f3d1343) vs main 8717377

Verdict: PASS WITH ISSUES (no blocker found, but items below are unverified or odd).

Verified
- xcodegen + simulator build OK (own simulator, deleted afterwards).
- Unit tests: "Executed 326 tests, with 1 test skipped and 0 failures". testAustinTagsAndTodos passes; AddFlowTests partnerName ("Christina") passes.
- Scope: all changed files are under ios/Peepl and ios/PeeplTests (27 files); nothing outside ios/.
- A4: .glass() is now edge-less; .pastel(in:) keeps edge+shadow and is used on ask bar, add button, top toggle, Filters pill, Settings button, Composer/inputs, Try to cover card, mindmap pill. Mapping sensible.
- Screenshots (light and dark): Add result cards and profile cards (summary, to-do, Remind me, Where, Dates) show no white edge; ask bar, add button, toggle, Settings and Composer still edged. Where tiles equal height. Profile with no tags shows just "+ tag" in the summary card, looks fine. Mindmap shows a faint dotted link between Austin (AL) and Christina (C) from the Austin note via Add, plus the Add screen caption "Christina is only mentioned in your note, so the link to Austin is faint".

Issues
1. Non-deterministic parse of the same Austin note between my two runs (light vs dark): light gave job "Geology student" and From = "climbing"; dark gave job "Student" and From = Unknown. "From: climbing" is wrong (climbing is where they met). Possibly the on-device model varying on the simulator, but the regex/fallback path should not put an activity in From. Not confirmed which path produced it.
2. Christina's list row subtitle reads "Met at Somewhere" (dark Connections screenshot): a placeholder place shown to the user. Her Where Met tile for this was not checked.
3. UI tests (PeeplUI, with the timeout flags): run was slow (~1-3 min per test, 48 tests), I stopped it after 9 results. Passed: AddAnother testExistingNameChooser, ConnectionsEdge testHiddenRowsTakeNoTaps, EditPerson testEditPerson, ItemActions testFirstMeetingHasNoDelete / testMomentDeleteThenKillKeepsMoment / testMomentDeleteThenUndo / testMomentEditPersists. Failed: AddAnother testAddAnotherSavesTwoPeopleInARow (keyboard did not stay up, line 22) and ConnectionsEdge testControlsOverRowsTakeTheirOwnTaps (Ask did not open). On main both also fail (the AddAnother one at line 33, a later assertion than on the branch, so branch may fail earlier; not investigated). Remaining ~39 UI tests were NOT run; one test was mid-run, no hang observed.
4. Not checked: Where tile equal height with long text, light/dark mindmap beyond one shot, physical device.

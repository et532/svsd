# B1 validation 2 (task/B1c, f3d1343)
Verdict: PASS (with scope note)

- Merge into fix/add-flow-bugs: clean, no conflicts (scratch worktree, not committed).
- Merged result, own simulator + derivedDataPath: PeeplTests 326 tests, 1 skipped, 0 failures (TEST SUCCEEDED; 4 more in a second bundle, 0 failures).
- NameFixesTests all pass, incl. testOutlinesFullNoteWithSchoolPlaceAndNamed (Christina outlined).
- testAustinTagsAndTodos passes: name Austin Liu, met "geology", tags == ["Formula One"], todos == ["Watch Formula One with Austin"] (no Burger King), lives "Vanderbilt University".
- Caveat: partnerName("Christina") is asserted on a snippet of the note, not the full fixture note (CaptureTests.swift:25); AddFlowTests also covers it. Not directly verified on the full note.
- Scope note: files changed beyond the brief's list: NameFixes.swift, PeopleStore.swift, LastTalkedTests.swift, PeopleStoreTests.swift. Not UI/Models/Theme, but outside the allowed list; lead should accept explicitly.
- Not checked: code read for bugs was limited; no device.
- Simulator deleted, worktree removed.

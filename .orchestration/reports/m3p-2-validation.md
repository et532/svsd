# m3p-2 validation: FAIL

Branch task/m3p-2b (0df4e9d) merged into features-v2 5c90932 (throwaway val/m3p-2).

## Results
- Unit (scheme Peepl): 234 tests, 1 skipped (FoundationModelsEvalTests, opt-in), 0 failures. By name, passed: FindRefreshTests.testEditRefreshesCardsWithoutAskingAgain, PeopleStoreTests.testEditPersistsAndKeepsUnchangedPlaces, MindmapModelTests.testSyncReactsToGroupValueChange, UndoTests suite.
- UI (scheme PeeplUI, iPhone 18 Pro): 21 tests, 1 failure. Passed by name: UndoUITests.testLaunchHasNoUndoButton, M5FlowUITests.testCopyTicksTheTodoItCloses, M5FlowUITests.testProfileTodoTagConnectionsDelete (updated steps).
- FAILED: EditPersonUITests.testEditPerson, at EditPersonUITests.swift:25 (`XCTAssertTrue(app.staticTexts["Jordan Leigh"]...)` after tapping EditSave, "the profile shows the new name"). Reproduced in an isolated rerun, so deterministic, not flaky. Cause not isolated: likely the test's select-all step (press + "Select All") did not replace the text, so the typed name was appended (screenshot shows "Jordan Leex" before it); but a real profile-not-updating bug is not ruled out. Because it stops at line 25, the list / mindmap rename checks and the delete-confirm step never ran, so m3-delete-confirm.png was NOT produced. Needs the builder to fix the test (or the app) and rerun.

## Checks
1. Find with OpenAI: PASS (code). FindView.onChange(shown) only calls PeopleAnswer.refreshed (swap person by id, reasons kept); no ask()/rank. Unit test asserts rankCalls unchanged. Note: adds a test-only static `AIClient.rankCalls` counter in production code (minor).
2. Place rebuilt only on city text change: PASS (PeopleStore.edit; unit test checks coords kept, then London rebuilds). Note "Met at" edit sets met.context only.
3. Mindmap reacts: PASS for names and city/job (MindmapView onChange + sync keysChanged -> regroup; unit test for group change). Caveat: the met group key is met.city, which the Edit "Met at" field does not change (it writes met.context), so editing Met at does not regroup under Met at. Not covered by a test.
4. Screenshots: m3-profile-menu.png ok (Edit, Delete; menu overlaps banner, normal system menu). m3-edit-person.png: Save/Cancel visible, keyboard covers lower fields (Story, Closeness) but the form scrolls, no clipping. m3-delete-confirm.png missing (see above).
5. Merge not shown, Delete behind confirmationDialog, no undo for person delete, identifier More kept: PASS (code; delete flow confirmed by testProfileTodoTagConnectionsDelete).
6. Accessibility: labels/identifiers present (More, EditPerson, DeletePerson, Edit* fields, EditSave, EditCancel). No em dashes in new user text. PASS.
7. Files: all 13 expected (Ask.swift, AIClient.swift, PeopleStore.swift small additions are justified). Only existing-test change is M5FlowUITests delete steps. PASS.

## Verdict
FAIL until testEditPerson passes and the delete-confirm screenshot exists. Everything else verified.

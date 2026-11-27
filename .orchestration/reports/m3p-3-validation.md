# m3p-3 validation (branch task/m3p-3b, 822757b, base 8a186ed)

Verdict: PASS with one caveat (a flaky UI test, see below). Code meets the brief; no scope creep.

## Evidence
- Files changed: MomentEditView.swift (new), ProfileView.swift, Shell.swift, PeopleStore.swift, ItemActionsTests.swift, ItemActionsUITests.swift, M5FlowUITests.swift. All plausible for the brief.
- Unit (iPhone 18 Pro, fresh uninstall): 242 tests, 1 skipped, 0 failures.
- PeeplUI full run, once: 30 tests, 29 pass, 1 fail. Failed: ItemActionsUITests/testTagRemoveThenUndo (line 54: the TagRemove menu item did not appear within 5 s after the long press). Re-run alone twice: pass both times (60 s each). Flaky test-side timing, not a product bug, but the full suite was not green on a single run.
- Named UI tests present and passing: all 9 ItemActionsUITests except the flake above (8 pass: FirstMeetingHasNoDelete, Moment/Tag/Todo DeleteThenKill x3, MomentDeleteThenUndo, TodoDeleteThenUndo, MomentEditPersists, TodoEditPersists; TagRemoveThenUndo passes alone); EditPersonUITests.testEditPerson, UndoUITests.testLaunchHasNoUndoButton, M5FlowUITests.testCopyTicksTheTodoItCloses, testAddMutualLinksBothWays all pass.

## Specific checks
1. PeeplToastSeconds: Shell.swift:64 reads UserDefaults key PeeplToastSeconds, which is only set by the launch arg; unset gives nil, so the default 5 s / 10 s VoiceOver logic in say() (line 71) is unchanged. OK.
2. lifeStage cleared only in editMoment when m.firstMeeting and date != old (PeopleStore). Unit test covers same-date (kept) and changed date (cleared). Other moments cannot reach it. OK.
3. Kill tests (tag, to-do, moment): disk store, -PeeplToastSeconds 120, app.terminate() right after the item disappears, relaunch, item asserted present. All pass. OK.
4. Only one nav.deleteWithUndo call site (ProfileView removeWithUndo). hide = insert into @State hidden set only; commit closures are the only model mutations (removeTag/deleteTodo/deleteMoment). Lists filter by hidden. OK.
5. canDelete(!firstMeeting) gates the Delete item; unit tests for delete/re-date moving lastContacted back, and for non-deletable first meeting. editMoment clears metDateUnknown only on a changed date. OK.
6. Screenshots (regenerated, read): m3-tag-menu (Remove menu visible), m3-undo-toast (toast with Undo, tag gone), m3-moment-edit (keyboard up, Cancel/Title/Note/Date/Save all visible, not clipped), todo/moment menus produced. Note: caret lands at the start of the note, which is a test artifact. OK.
7. No em dashes in added lines. Existing test changes: M5FlowUITests testAddMutualLinksBothWays stabilisation only (accepted). OK.

## Minor
- Date picker has no "no change" edge issue; a same-day pick keeps the original date string (good).
- Flaky: ItemActionsUITests.choose() waits only 5 s for the menu item; consider a retry of the long press.

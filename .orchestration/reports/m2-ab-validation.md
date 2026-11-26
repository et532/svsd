# Validation m2-ab: PASS

Branch task/m2-ab-fix vs dd115d4.

- Files: only allowed ones (AddView, Shell, Backup, PeopleStore, AddFlowTests, PeopleStoreTests, AddAnotherUITests). No Settings*.
- Unit: 227 executed, 1 skipped, 0 failures.
- UI (run alone): 19 executed, 1 failure: M5FlowUITests.testCopyTicksTheTodoItCloses (line 162, "Draft for Ana ready" toast). Repeats on an idle rerun, but it ALSO fails identically on baseline dd115d4 (Find/draft flow, unrelated to Add). Not a regression. Other 18 pass, including new testExistingNameChooser and Add another tests.
- Code review: keyboard resigned on chooser phases (keys 1, 5); candidate card shows subtitle; createPerson returns Person (no `existed`); Add another remounts composer (composerKey) so keyboard returns; repairLinks does not stamp updatedAt, idempotent, run at launch and after restore; addNote leaves lastContacted unchanged (stamps updatedAt, as required); link() stamps only changed side.
- testSameNameTwiceIsNotDuplicated renamed to testSameNameTwiceMakesTwoPeople: justified by the new requirement that same-name people coexist.
- Em dashes in diff: 0.
- Not verified: chooser screenshot visual (m2-chooser.png not inspected), no device run.

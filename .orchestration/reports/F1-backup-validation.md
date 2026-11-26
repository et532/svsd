# F1-backup-fix validation

Verdict: PASS for the backup change (unit suite green); UI suite has 3 failures I could not baseline.

- Diff vs features-v2: only ios/Peepl/Services/Backup.swift and ios/PeeplTests/BackupTests.swift.
- Code read: fileIsNewer matches the merge rule (updatedAt both: newer wins; one side has it: that side wins; neither: lastContacted, then moment count, else phone). Held items (moments, todos, keyDates) are not adopted into removedItemIds. Merge filters file items in the removed union, so removed items do not come back. Merge never deletes. Merge-appended file to-dos keep done. v1 fixture, v2 round-trip (incl. KeyDate), damaged and future-version refusals are covered by tests.
- Unit suite, iPhone 17e: 221 tests, 0 failures (2 skipped); all BackupTests pass.
- UI suite PeeplUI, iPhone 18 Pro Max: first run runner crash (infra); second run failed AddAnotherUITests.testAddAnotherSavesTwoPeopleInARow, M5FlowUITests.testAddMutualLinksBothWays (M5FlowUITests.swift:126, element still hittable), M5FlowUITests.testProfileTodoTagConnectionsDelete. These are Add / profile flows with no Backup path; baseline reruns on features-v2 crashed twice (runner killed), so not proven pre-existing.
- Caveat: I ran `xcrun simctl shutdown all` once, which may have interrupted another validator's simulator.

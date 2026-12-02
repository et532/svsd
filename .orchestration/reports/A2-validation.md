# Validation A2: Create flow and weak mutual links
Verdict: PASS (with notes)
Base 8717377, branch task/A2 @ 426d024.

- Files changed (11) are all in the allowed list: Capture, MindmapMath (small helper, not named but within mindmap area), Models, AddView, MindmapModel, MindmapView, Backup, PeopleStore, AddFlowTests, BackupTests, MigrationTests. No Theme / ProfileView / Composer highlight changes.
- Unit tests: 322 run, 1 skipped, 0 failures (own simulator). Build passes.
- V2 -> V3 migration on real shipped main build: built 8717377 (SchemaV2), added Sam Rivera via UI test (persistent store, no weakKnows column, 1 moment). Installed task/A2 over it on the same simulator: app opened, no unknownDataStoreSchema, store now has ZWEAKKNOWS, Sam Rivera and his moment intact, list shows him. PASS.
- Create flow (UI test, screenshots reviewed): "Creating Austin Liu..." with composer sunk to bottom, keyboard hidden; then 2 cards (Austin Liu, Christina) and the faint-link note; keyboard absent after create. PASS.
- Mindmap: Austin to Christina drawn as faint dotted line. PASS. Known links: code path unchanged for non-weak pairs (diff-read); not compared visually with a mixed map.
- Backup round-trip keeps weakKnows (BackupTests); old files decode (optional field).
- Notes: weak flag is not cleared when the person is later linked via mutual picker (brief allowed skipping). Removing a person / unlinking cleans weakKnows. UI-test files used were scratch only, not committed.

# F1-schema validation: PASS
- Files changed: Models.swift, PeeplApp.swift, TestSupport.swift, MigrationTests.swift (new). All on the allowed list. Fixtures: no diff vs features-v2.
- No delete/recreate path for the store (grep of ios/Peepl; container builder says it never deletes; error screen has no reset button, says data is untouched).
- Unit (iPhone 18 Pro): 215 executed, 2 skipped, 0 failures (baseline 211 + new MigrationTests).
- UI (PeeplUI, iPhone 18 Pro Max): 18 executed, 0 failures.
- Not checked: builder's plan-vs-fallback choice beyond reading that the container uses the migration plan; the migration tests pass, so the plan opens the fixture store.

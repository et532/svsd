# Task F1-schema: SchemaV1/V2, migration plan, container, MigrationTests
Owner: lead   Builder: expert (Opus)   Branch: task/f1-schema (worktree off features-v2)
Spec: FEATURES-PLAN.md sections 2, 3 and "Phase 1" (Models.swift, PeeplApp.swift, MigrationTests parts only).
Goal: user data must survive the schema change. Today's store is UNVERSIONED (see ios/PeeplTests/Fixtures/fixture.store, made in M0; never regenerate fixtures).
Do:
- Models.swift: `SchemaV1` (VersionedSchema; exact frozen copy of today's Todo/Moment/Person as nested types) and `SchemaV2` (current models) plus `SchemaMigrationPlan` (lightweight stage) and typealiases (Person = SchemaV2.Person, etc.) so other files do not change.
- New on Person (optional/defaulted): `updatedAt: Date?`, `remindEveryDays: Int?` (nil auto, 0 never), `metDateUnknown: Bool = false`, `removedItemIds: [String] = []`. New model `KeyDate` (id unique, label, month, day, year: Int?, person inverse; Person.keyDates cascade delete).
- One shared container builder (e.g. in Models.swift or PeeplApp.swift) used by the app AND tests' `makeContainer(at:)`, using the plan. In-memory path for -PeeplInMemory kept.
- PeeplApp: if container creation fails, show an error screen (plain text, tells user their data is untouched, no delete/reset button). NEVER delete or recreate the store anywhere (today's app code has no such path; confirm and keep it so).
- MigrationTests: copy fixture.store(+shm,+wal) to a temp folder, open with new schema, assert every Person field, Todo/Moment fields and order, relationships, the one-way knows link intact and new fields at defaults; reopen twice, nothing changes. Update FixtureTests only as far as needed.
- If the explicit plan cannot open the unversioned store, fall back to automatic lightweight migration (container without plan) and say which you used and why in your report.
Files: ios/Peepl/Models.swift, ios/Peepl/PeeplApp.swift, ios/PeeplTests/TestSupport.swift, ios/PeeplTests/MigrationTests.swift (new), ios/PeeplTests/FixtureTests.swift, ios/project.yml only if needed. Not others unless compile requires (report it).
Acceptance: full unit suite green on iPhone 18 Pro Simulator (baseline 211 tests, 2 skipped; EmbeddingSpikeTests may time out under load, rerun once).
Rules: run xcodegen generate in ios/; own -derivedDataPath ios/build; log xcodebuild to a file, read only tail -40 / grep -E "error:|Executed|FAILED|failed", never raw output. Use only the Simulator named here. Touch data only in temp folders. Commit on your branch, no push, no em dashes, message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Final message: files changed, approach (plan vs fallback), test counts, surprises.

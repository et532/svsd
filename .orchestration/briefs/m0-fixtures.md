# Task m0-fixtures: old-app fixtures + FixtureTests
Owner: M0 lead   Builder: sonnet   Branch: task/m0-fixtures (worktree off features-v2)
Goal: capture frozen "old app" data from today's unchanged models/Backup code, and prove current code loads it.
Files you may touch: ios/PeeplTests/FixtureGeneratorTests.swift, ios/PeeplTests/FixtureTests.swift, ios/PeeplTests/Fixtures/*, ios/project.yml. NEVER edit anything under ios/Peepl/.
Do:
1. Generator test, skipped unless env TEST_RUNNER_PEEPL_RUN_FIXTURES=1 (see FoundationModelsEvalTests for the gating pattern). It builds an on-disk store via makeContainer(at:) in a temp folder with >=3 people, EVERY Person field filled, several moments (one firstMeeting voice note with transcript+seconds), todos (one done), tags, closeness, mutualNotes, alsoContext, lifeStage; knows links where A knows B but B does not list A. Saves, then copies .store, -wal, -shm (checkpoint-aware: copy all three that exist; if wal absent after close, keep the main store and note it) into ios/PeeplTests/Fixtures/ (write to an absolute path passed via env PEEPL_FIXTURE_OUT). Also writes the v1 backup JSON via the real BackupFile.export(people:) (copy it to Fixtures/backup-v1.json).
2. Run the generator once, commit the produced files.
3. project.yml: PeeplTests copies Fixtures as resources (folder reference/resources, not compiled). Run xcodegen generate.
4. FixtureTests: copy fixture store files to a temp folder (never open the bundle copy), open with makeContainer(at:), assert people, moments, todos (done flag), tags, closeness, and the one-way link. Restore backup-v1.json with BackupFile.read + restore(into:, mode: .replace) into an in-memory container and assert the same. FixtureTests must not need the env var.
Acceptance (from ios/, use -derivedDataPath <worktree>/ios/build): xcodegen generate && xcodebuild test -project Peepl.xcodeproj -scheme Peepl -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build; all tests green incl. new. Commit on your branch. Do not run the UI scheme. No em dashes.
Report: files changed, test counts, surprises.

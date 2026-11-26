# Task m2-ab: existing-name chooser (A) and two-way mutuals (B)
Owner: lead   Builder: sonnet
Branch: task/m2-ab off features-v2 (dd115d4), own worktree.
Read first: /Users/vincelin/Documents/Peepl/FEATURES-PLAN.md sections 2, 3, Phase 2 (A and B); DECISIONS.md last lines.
Goal:
A. `PeopleStore.createPerson` stops silently reusing a name. Add `PeopleStore.matches(name:)` (ignores case and accents, returns every match). `AddView` checks after parsing and asks: "Add to their profile" or "New profile". Reuse the existing "Which Jordan did you catch up with?" candidate-card chooser pattern (no new UI style); several matches = a card each. "Add to their profile" saves the note as a moment plus any follow-up to-do (and the mutual link when Add was opened from a profile's mutual Add), through PeopleStore so updatedAt is set, and does NOT move lastContacted. Several-person notes (AddMany): add that person's part to the existing profile and say so on the result screen. Two people with the same name must be able to exist. Change `testSameNameTwiceIsNotDuplicated` to the new behavior and list that change in your report.
B. Every mutual found in a note is written both ways. Add an idempotent repair making every existing `knows` link two-way, run at launch (and after backup restore if one line). It must NOT stamp updatedAt. The M0 fixture has a one-way link: a test shows the repair fixes it on a copy.
Tests: note saved for an existing name by each route (single, several-person, from a profile's mutual Add); lastContacted unchanged; same-name people coexist; links two-way after create and after repair; repair twice changes nothing. UI test: chooser appears, both buttons do the right thing.
Screenshot: save a Simulator screenshot of the chooser to /Users/vincelin/Documents/Peepl/.orchestration/reports/m2-chooser.png.
Files you may touch: ios/Peepl (PeopleStore, AddView, AddMany/result views, app launch, Backup restore line), ios/PeeplTests, ios/PeeplUITests. Not touching Settings*.swift.
Machine rules: NEVER read raw xcodebuild output; log to a file, then `tail -40` or `grep -E "error:|Executed|failed"`. Own -derivedDataPath. ONLY ONE UI test suite may run at a time machine-wide (another agent may be running unit tests; UI failures count only if they repeat on an idle rerun; check `pgrep -fl xcodebuild` before starting UI tests). Baseline 221 unit (2 skipped), 18 UI. No em dashes. Do not push.
Commit on your branch; message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
Report: files changed, test counts, changed tests, surprises.
If blocked: stop and report.

# Validation p2-profile-ui: PASS

Commit 91e14d5, base 7170923. Simulator CC980021 (Peepl-M4), Xcode 27.2.

Checks run:
- Unit tests (scheme Peepl): PASS, 273 run, 1 skipped, 0 failures.
- `PeeplUITests/PlaceEditUITests` (scheme PeeplUI): PASS, 1 test, 0 failures.
- Compiler: builds. The one warning seen in a touched file is `ProfileView.swift:585` (deprecated `Text +`, line not changed by this branch). No iOS linter; no web files changed.
- Tag height (own screenshots, base vs branch): PASS. "+ tag", the 4 suggestions and the inline field are drawn the same height as existing tags. A tap about 18 to 19 pt below centre (outside the capsule) works on "+ tag" and on a suggestion; those button frames are 44 pt tall.
- Pills: "Talked today" looks the same in base and branch screenshots; `pill()` (ProfileView.swift:185) expands to the same modifiers as before. "Snooze 30 days" shares that code, not screenshotted.
- Remind me shadow (own `simctl recordVideo`, base and branch, dismiss outside and pick an item): PASS. Base shows the shadow clipped to a rectangle while the menu closes, until it settles; branch shows no box.
- Editing one tile (throwaway probe in a scratch copy): saving Lives then Met left the other two tiles unchanged. From is covered by the committed test.
- Merge with features-v2 (8795461): `git merge-tree` is clean. Merged tree not built or tested.

Files touched vs allowed: ok (`ProfileView.swift`, new `PlaceEditView.swift`, new `PlaceEditUITests.swift`).

Problems (none judged blocking; the first is the lead's call):
1. `ProfileView.swift:266-267`: the inline tag field matches tag height but has no 44 pt tap area (TextField frame measured 110 x 15.7 pt, no `hitArea`). The brief says "each keeping a 44 pt tap area"; the field measured the same on base, and it autofocuses.
2. `ProfileView.swift:251`: `hitArea(3, 10)` with 6 pt row spacing means wrapped rows overlap about 4 pt into each other's drawn chips (the later view should win the tap). Very short (1 to 2 character) tags would also be under 44 pt wide. From geometry, not tested.
3. Saving any tile for a person with no job changes stored `profession` from "Unknown" to "" (`PeopleStore.swift:205` and `:216`, reached from `PlaceEditView.save()`). Inherited from `PeopleStore.edit`, which the brief requires and the Edit person screen also uses. Likely visible effect: sort by Job moves them to the blanks (`ConnectionsView.swift:30`). From code, not run.
4. Cosmetic, `ProfileView.swift:351-354`: the press scale now applies to the row's text only, not the card, and the card shows empty behind the open menu while the label morphs back over it.

Not verified:
- `M4ProfileUITests/testRemindMePersistsAcrossRelaunch` fails on both base and branch at `M4UITests.swift:56` (before reaching a profile), so Remind me persistence across relaunch is unverified. Selecting a value in memory works.
- Other UI suites not run (including `M5FlowUITests`, which taps "Add tag"). No real device.

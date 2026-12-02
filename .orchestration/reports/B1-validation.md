# B1 validation: FAIL (merged result)

Branch task/B1 (376444f) merged into fix/add-flow-bugs (db97527): merge is clean (no conflicts). Validated the merged tree.

## Findings
1. Regression (blocker): NameFixesTests.testOutlinesFullNoteWithSchoolPlaceAndNamed fails after merge at NameFixesTests.swift:54: "Christina" is no longer outlined. Passes on fix/add-flow-bugs alone (10/10). Cause: B1 strips the partner clause before name detection (Capture.swift ~196, `sub(partnerRx, t)`), which A1-retry's name outlines relied on. Fix needed so the partner name is still outlined while not becoming the created person's name.
2. Scope: B1 also changed ios/Peepl/Services/PeopleStore.swift (tagsOf known:, addTag case-insensitive), LastTalkedTests.swift, PeopleStoreTests.swift; not on the brief's allowed list (changes look reasonable, tests updated for Title Case, but need lead sign-off).
3. Tag-sharing: `known` only keeps the spelling of an identical existing tag; "plus tags other people already have" is otherwise not implemented (minor).

## Austin note (checked via createPerson in a scratch test, not committed)
- name = Austin Liu (not Christina): OK
- tags = ["Formula One"]: OK
- todos = ["Watch Formula One with Austin"]; no Burger King to-do: OK
- Met = New York | "geology and have become really really good friends" -> geology-based, not Burger King: OK-ish. Met text includes the trailing clause "and have become really really good friends" (untidy). Met city shows "New York" placeholder place (pre-existing behavior, not checked on base).
- lives = Vanderbilt University, from = California, profession = "Econ student": OK
- Christina via Capture.partnerName: asserted by B1's test, passes.
- Burger King never became Met.

## Build and tests (merged tree, own iPhone 17 simulator, deleted after)
- Build OK. Unit tests (-only-testing:PeeplTests): 327 run (326 incl. my 1 scratch test; so grand total 326 real), 1 skipped, 1 failure (item 1). B1's CaptureTests.testAustinTagsAndTodos passes.
- Linter/typechecker: none beyond the build.

## Not verified
- Empty tag area on a profile (no screenshot taken; UI not run).
- UI tests not run.

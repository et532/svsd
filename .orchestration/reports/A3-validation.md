# A3 validation

Verdict: PASS

- Diff vs fix/add-flow-bugs: only Capture.swift, ProfileView.swift, CaptureTests.swift (all allowed). Met logic untouched.
- Unit suite PeeplTests, own simulator iPhone 18 Pro: every suite 0 failures (1 skipped, pre-existing); the output was cut by a head filter so I did not see the grand total line. New testStudentLivesAtSchool passes (Austin Liu: lives "Vanderbilt University", from California; "studies at MIT" -> MIT; EBI and Hank Ingram House accepted by Capture.place).
- Tile heights: scratch UI test (deleted after) set Lives now = "Hank Ingram House at Vanderbilt University", From = "EBI". All three tiles measured 118 x 74, equal. Both values were accepted in PlaceEditView. Screenshot: /private/tmp/claude-501/val-A3-tiles.png (not visually inspected, frames measured).
- Not checked: a one-line-only profile (all tiles equal by the same code path); dark mode; "studying" notes where "at" names a non-school (e.g. "studying at the library") would put it in Lives now (minor risk).
- Cleanup: scratch test removed, simulator deleted.

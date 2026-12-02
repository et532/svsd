# A1 validation: FAIL

Branch task/A1 (commit b8cd24d). Own simulator created and deleted; no device, no shared simulator touched.

Passed
- Files changed: only Composer.swift, NameNote.swift, Capture.swift (parseLeadName, schoolRx1 lowercase), NameFixes.swift, NameFixesTests.swift. All allowed.
- Build and unit tests (scheme Peepl): TEST SUCCEEDED, includes new testOutlinesFullNoteWithSchoolPlaceAndNamed.
- Screenshot (temp UI test in a scratch copy): Austin, Liu, Vanderbilt, university, California, Christina are bold and outlined, each word separately.

Critical Bug: Caret and newest text go out of view past the 144pt cap
In Composer.swift (typed-field branch with `people`), the TextField sits in a ScrollView (maxHeight 144). A ScrollView does not follow the caret. After typing about 8 lines the box shows the top of the note and the caret and new words are hidden below; the view stays at the top (screenshot 2-long). Typing becomes blind.
**Fix Required:** scroll to the bottom as text grows (for example ScrollViewReader with an anchor id on the end plus onChange(of: text), or defaultScrollAnchor(.bottom)), and confirm the caret is visible.

Bug: Names later in a long note are not outlined
"hiking with Maria Gomez at Stanford University ..." showed "Maria Gomez" plain (no bold or outline) in the visible part. Brief asks every full name. Stanford University and later names were off-screen (hidden by the bug above), so not verified.

Not verified
- Outlines scrolling with the text: they share one ScrollView, so likely fine, but the scroll could not be exercised because of the bug above.
- Tap-to-fix after Stop: not exercised in UI (NameNote tap path changed only in font and outline opacity). Typed-field outlines are non-tappable by design as before.
- Bold uses kerning to match regular width; slight visual gap between words ("Austin Liu" outlines nearly touch).

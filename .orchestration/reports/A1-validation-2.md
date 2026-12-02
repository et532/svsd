# Validation A1-retry: PASS
Checks run (branch task/A1-retry, 3047de8; own simulator created and deleted; scratch copy with a temp UI test, not committed):
- Build + unit tests (scheme Peepl): TEST SUCCEEDED, 320 tests, 0 failures, 1 skipped.
- Long typed note: caret and newest words visible after 8+ lines (screenshots 1-long, 2-end). Fixed from the prior failure.
- "Maria Gomez" (after "hiking with"), "Stanford University", Austin, Liu, Vanderbilt university, California, Christina: all bold and outlined, each word separately.
- Scrolled up by swipe: outlines moved with the words (3a-scrolled-up).
- Edit mid-note (tap in text, type "XYZ "): outlines re-flowed correctly, caret visible, view did not jump.
- Tap-to-fix after Stop (scripted voice): Jorden -> Jordan worked; Maria Gomez and Stanford University outlined in review.
Files touched vs allowed: ok (Composer.swift, NameNote.swift, NameFixes.swift, Capture.swift, NameFixesTests.swift).
Problems: none blocking. Minor: bold words are kerned to regular width, so adjacent outlines nearly touch ("Maria|Gomez"). Not run: lint (none configured), physical device.

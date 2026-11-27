# m3-flakes validation: PASS (with a caveat on flake proof)
Branch task/m3-flakes 7003fc0 vs base 3ed98f9. Files changed: Shell.swift (+2), EditPersonUITests.swift, ItemActionsUITests.swift only.

Runs (iPhone 18 Pro, app uninstalled first, one run each, no background processes left):
- Unit scheme Peepl: 245 tests, 1 skipped, 0 failures.
- PeeplUI: 33 tests, 0 failures (1910 s). AddAnother 2, EditPerson 1, ItemActions 13, M5Flow 11, Onboarding 2, Undo 1, VoiceFlow 3. All passed, including all TagRemove/TodoDelete/MomentDelete kill+undo tests.
- "menu-missing" diag (choose() second-press path) fired 0 times, so the retry was not needed this run.

accessibilityHidden checks (Shell.swift):
- Layer has three cases (add, find, profile), all hosted in LayerHost as opaque full-screen ZStack with their own background; no partial sheet. Sheets from a profile (edit, mutual picker, moment edit) are presented from inside the layer, not hidden.
- Hidden container holds only tab page, TopControls, Settings sheet host, AskBar. Toast and Undo button are siblings outside the container (zIndex 1000), so they stay reachable; UndoButton tests pass with a profile layer open.
- Hidden is a pure function of !nav.layers.isEmpty, so it clears when the last layer pops. "View connections" calls nav.viewConnections (layers emptied, nav.focus set); the "back to profile" pill lives in AskBar, which is unhidden then. testProfileTodoTagConnectionsDelete and the profile/mindmap tests pass.
- Settings sheet only opens with no layers. Onboarding is a separate overlay, not affected.

Test-only changes: scrollTo now requires the row to be clear of the ask bar/top controls and waits for rest (stricter, no assertion removed). openJordan's second-tap retry removed (stricter: the row tap must open the profile first time). choose() keeps its second press and adds a kept screenshot/tree attachment. No assertions weakened. App change is minimal (one modifier).

Caveats: both flakes were intermittent; one green full run does not prove them fixed. The relaunch fix is a test-side change judged from reasoning, and the AX-tree cause of the TagRemove flake is inferred, not reproduced. If menu-missing diag appears in a later run, the cause is still open.

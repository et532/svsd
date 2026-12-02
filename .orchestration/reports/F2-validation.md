# F2 validation (task/F2 6728d7a, includes F1 7606523) vs fix/add-flow-bugs f3d1343

Verdict: PASS (with one pre-existing hang noted)

- Diff: 7 files (NameNote.swift, Capture.swift, LocalAI.swift, Models.swift, 3 test files). All reasonable. Claimed "keyboard returns on Add another" is test-only (AddAnotherUITests lines 22/25 assertions); no source change for it, and those assertions pass (the test fails later at line 33).
- F2 label: NameOutlines now `.accessibilityElement(children: .ignore)` + label "Names found: a, b" and hidden when no names. Rendering unchanged: screenshot of a long typed note (8 names) shows outlines, bold, and caret at end of text all correct. Label read "Names found: Sally Gallagher, Voltcell, MIT, Brooklyn, Maya Chen, Theo Park, Austin, Daniel Okafor". (Kiln not outlined: detection, not this change.)
- Unit tests (Peepl scheme, iPhone sim iOS 27.2): 328 executed, 1 skipped, 0 failures.
- UI (M5FlowUITests, AddAnotherUITests, EditPersonUITests, with timeouts): M5 passes incl. testTypedAddOutlinesNames (asserts the label); EditPersonUITests.testEditPerson passes. Failures:
  - AddAnotherUITests line 33 (known pre-existing).
  - M5FlowUITests.testProfileTodoTagConnectionsDelete hangs (3 min allowance exceeded). Reproduced alone on F2, on F1 7606523 and on base f3d1343, so NOT caused by F1/F2. It passed once on main 8717377 (73 s), so the regression lives in commits between main and fix/add-flow-bugs; not bisected. Not in the known-failures list given.
- Not checked: physical device / real VoiceOver reading.
- Scratch worktrees and both simulators removed; no commits made.

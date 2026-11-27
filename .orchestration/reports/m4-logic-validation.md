# m4-logic validation: PASS (commit 7798276, base 3ed98f9)
Full Peepl unit suite on iPhone 17e (own derivedDataPath): Executed 254 tests, 1 skipped, 0 failures. PeeplUI not run.
1. parseMomentDate (Capture.swift): all listed phrases handled; first sentence only; guard d <= today; 0 days ago -> nil. testMomentDateTable (19 rows incl. second-sentence "last year", "next week/Friday") and testMomentDateBoundaries (1 Jan, month/year edges, 31 Mar last month) are meaningful.
2. Nudges.threshold(Person) reads remindEveryDays (nil auto, 0 nil, d) before closeness; tests: choices 14/30/90/180 at boundary, Never, back to Auto, snooze. Ask overdue (45-day) and "haven't talked" list skip 0; testFindCatchUpSkipsNever covers the list (the overdue rule itself has no dedicated test; minor).
3. KeyDates.nextOccurrence/comingUp: today, tomorrow, year wrap, 29 Feb -> 28 Feb non-leap, invalid dates nil, window 14, max 5, tie order; tests cover each. Optional year is ignored by design; tested via kd(..., year: 1990).
4. PersonInfo is Decodable only, remindEveryDays not in CodingKeys (default nil), no encoder; AIClient has no reference to it. Existing fixtures decode (suite passes).
5. parseMomentDate has no callers outside tests.
6. No schema change (Models.swift untouched), no UI files, no existing tests edited (only additions), 8 files all in scope.

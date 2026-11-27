# Task m4-logic: Phase 4 pure logic (H parse, I nudges, J key dates)
Base: features-v2 3ed98f9. Branch task/m4-logic. Rules: /Users/vincelin/Documents/Peepl/.orchestration/briefs/m3-rules.md. Spec: FEATURES-PLAN.md Phase 4 and section 3 defaults. Unit tests ONLY on iPhone 17e; do NOT run the PeeplUI scheme (another validator holds the UI slot). Keep load low: -only-testing for your classes, one full Peepl unit run at the end.
- H: `Capture.parseMomentDate` (yesterday, last night, day before yesterday, N days/weeks/months ago, last week, last month, last <weekday>; first sentence only; never a future date) + the trap tests listed in the plan (second-sentence "last year", "next week", month/year boundaries, 1 January).
- I: `Nudges` reads `remindEveryDays` (Models.swift: nil = auto, 0 = never) before closeness; tests for each choice (2 weeks, 1 month, 3 months, 6 months), Never, back to Auto, interaction with snooze. Find's 45-day rule skips Never.
- J: pure function for a KeyDate's next occurrence (KeyDate in Models.swift): today, tomorrow, year wrap, 29 Feb (shown on 28 Feb in non-leap years), optional year; plus Coming up selection (next 14 days, max 5) as a pure function.
Out of scope: ProfileView, ConnectionsView, PeopleStore wiring, any UI, the "last talked only moves forward / snooze clears only if moved" store change. No schema changes.
Report: files, test counts.

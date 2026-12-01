# bug-c4: buttons over the Connections list open the row underneath

Branch: `task/bug-c4` (commit 82c3e0a), based on `ac97778`. App base before any of this work: `85ea7d1`.

## Problem
On `ac97778`, tapping **Add person** on the Connections list (with enough people that a row lies under the button)
opens that row's profile instead of the Add screen. A typed note then saves onto the wrong person.

## Done means
1. Add person, the ask pill, the ask mic, Settings, the view toggle and Sort each do their own thing when rows lie under or
   near them: at rest, after scrolling, and after returning from Add, Find, Settings and a profile.
2. Rows that are faded out of sight (status bar strip, below the ask bar) open nobody. Rows in plain sight open.
3. Opening a profile from the list still shows no hard horizontal edge at the bottom or top during or after the transition
   (record it and look at the frames). Compare with `85ea7d1`, where the bottom edge was hard.
4. The list looks the same at rest and scrolled as on `ac97778`: title and last-row positions, soft fade at both ends.
   Check the empty list, a short list, and dismissing the keyboard.
5. Unit tests (scheme `Peepl`) pass. Run the **whole** UI suite (scheme `PeeplUI`). For each failure, say whether it also
   fails on `85ea7d1`. A test that passes while the app is on the wrong screen is a finding too: open the screenshots /
   recordings of the Add and voice tests and confirm they ran on the Add screen.

## Environment
`cd ios && xcodegen generate`. Simulator `Peepl-M2` (`Peepl-M4` has a stale on-disk store: avoid it for disk-store tests).
UI runs: `-test-timeouts-enabled YES -default-test-execution-time-allowance 180 -maximum-test-execution-time-allowance 420`.
`M5FlowUITests.testProfileTodoTagConnectionsDelete` is reported to hang on the base. ffmpeg: `/opt/homebrew/bin/ffmpeg`.

Report: `.orchestration/reports/bug-c4-validation.md` in `/Users/vincelin/Documents/Peepl`, PASS or FAIL with evidence.
Don't fix code.

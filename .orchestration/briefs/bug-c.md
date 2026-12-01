# Task bug-c: hard bottom edge when opening a profile from the list (iOS)
Owner: lead   Builder: sonnet
Goal: while a profile is growing out of a Connections row, the bottom of the screen shows a dark gradient that stops in a sharp horizontal line above the home indicator (and short of the right edge). It should always reach the screen edges. Screenshot taken mid-transition on an iPhone (402x874 pt): the dark band ends about 34-38 pt above the bottom and ~6 pt short of the right edge.

Lead's hypothesis (verify it, do not assume): `Screens/Shell.swift` `RootView` applies `.scaleEffect` + `.offset` (the "recede" under a profile, driven by `depth`) to the container holding `AskBar`; once transformed, AskBar's `LinearGradient(...).ignoresSafeArea(edges: .bottom)` no longer extends into the safe area, so its edge shows. The same file already fixed a similar problem for `GrowEffect` with `.ignoredByLayout()`.

Requirements
- Reproduce first: record the transition in the Simulator (`xcrun simctl io <device> recordVideo`, extract frames; ffmpeg is at ~/motion-design/bin/ffmpeg) with a UI test or `-PeeplInMemory YES -PeeplSkipOnboarding YES -samples`-style data (see existing UI tests for how to get people). Temporarily slowing the animation to catch it is fine, but revert that.
- Fix the root cause so no hard edge appears at the bottom or right: opening a profile, closing it with Back, and dragging it away from the left edge (hold part way). Check the same for the mindmap tab and for the profile's own composer gradient.
- Keep the recede look (scale 0.96, -30 pt, dim) and Reduce Motion behaviour. AskBar must still ignore the keyboard.
Files you may touch: ios/Peepl/Screens/Shell.swift, ios/Peepl/Components/AskBar.swift, ios/Peepl/Components/Reveal.swift, ios/Peepl/ConnectionsView.swift.
Do not touch: Components/Composer.swift, Components/Waveform.swift, Services/*, Screens/ProfileView.swift unless the evidence shows the bug is there (say so), docs.
Simulator: use device "Peepl-M4" only. Use `-derivedDataPath build` inside your worktree.
Acceptance check: in `ios/`: `xcodegen generate`, build, `-scheme Peepl` unit tests pass; before and after frames mid-transition, which you have looked at, saved to /private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/bug-c/.
If blocked: stop and report. Do not guess at scope changes.

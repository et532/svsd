# Task bug-a: composer layout while recording (iOS)
Owner: lead   Builder: sonnet
Goal: fix the shared SwiftUI composer (`ios/Peepl/Components/Composer.swift`, used by Add, Find and the profile "Add a moment").

User's report (screenshots of an iPhone):
1. Tapping the mic: the stop button's gap to the box edge is ~10 pt on the right but ~3 pt on top and bottom. Wrap the mic / stop (and send) button in a tap area with the SAME padding on top, bottom and right.
2. While talking, the waveform sits only on the right with the text squeezed to its left. Wanted: the text goes ABOVE; the waveform runs along the bottom across the full width (up to the stop button).
3. With a lot of text the box grows tall and the corner radius / padding look wrong; the stop button must sit properly in the bottom-right corner. Corner radius must be concentric: box radius = button radius + padding (40 pt button, 6 pt padding => radius 26).

Requirements
- One padding value for the button's top/right/bottom, one named constant or two that make the radius formula visible; box radius derived from it.
- Idle, typing (1 and 6 lines), recording (empty, 1 line, long text capped at 144 pt and auto-scrolled to newest words), review after Stop (mic + send, NameNote), the `tall` profile variant (keep its ~1.5x height; buttons still bottom-right with the same padding), and the message / primer / mic-off rows above the field must all look right.
- The waveform fills the available width on any phone (bar count from width). `Waveform` is also used in `Screens/Onboarding/OnboardingDemos56.swift`: that screen must still look right (check it; change only if needed).
- Keep behaviour, accessibility labels ("Voice", "Stop", "Send", id "composer"), 44 pt hit areas and Reduce Motion handling.

Files you may touch: ios/Peepl/Components/Composer.swift, ios/Peepl/Components/Waveform.swift, ios/Peepl/Screens/Onboarding/OnboardingDemos56.swift (only if needed), one test file under ios/PeeplTests or ios/PeeplUITests (optional).
Do not touch: Services/Speech.swift, Screens/Shell.swift, Components/AskBar.swift, docs (other agents are changing them).
Simulator: use device "Peepl-M2" only. Launch args `-PeeplInMemory YES -PeeplSkipOnboarding YES -PeeplVoiceScript "<words>"` give a scripted recognizer without a mic (see PeeplUITests/VoiceFlowUITests.swift).
Acceptance check: in `ios/`: `xcodegen generate`, build, `-scheme Peepl` unit tests pass, `-scheme PeeplUI -only-testing:PeeplUITests/VoiceFlowUITests` passes; screenshots of recording (short and long text), review and the profile composer, which you have looked at. Save them to /private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/bug-a/.
Run UI tests with `-test-timeouts-enabled YES -default-test-execution-time-allowance 180 -maximum-test-execution-time-allowance 180`. Use `-derivedDataPath build` inside your worktree.
If blocked: stop and report. Do not guess at scope changes.

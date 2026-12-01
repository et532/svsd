# Validation bug-b3: FAIL

Branch `task/bug-b3` at a744cb9, base `fix/composer-voice-clip` at 85ea7d1. The acceptance check passes and the core goal (nothing lost or doubled across pauses) holds on Mac recordings. Two requirements are not met.

Checks run:
- `xcodegen generate` + `-scheme Peepl` tests on Peepl-W1: PASS, 314 tests, 1 skipped, 0 failures.
- `PeeplUI` `VoiceFlowUITests` on Peepl-W1 (180 s allowances): PASS 3/3. `testSpeechPermissionPrompt` passed without testing anything ("no alert", found=false), and the other two use the scripted recognizer or typing.
- Probe test in a scratch copy (not the branch): confirms problem 1 (`state=review message=nil text=[typed note]`).
- Real `Dictation.swift` compiled on this Mac (swiftc -parse-as-library), `say` recordings. No permission prompt, no download (`assetInstallationRequest` was nil after reserving en_US):
  - 71 s with three 20 s pauses (22 kHz fast, 48 kHz Float32 real time): all four sentences, once each.
  - 114 s with six pauses (fast and real time): all seven parts, once each.
  - 43 s with a 40 s pause: complete. 30 s silence: empty, ends.
  - finish() after 0.1 / 0.5 / 1.5 / 11 / 15 s: stream ends, spoken words kept.
  - Real time: end of stream 0.15 to 0.2 s after finish(), inside the 2 s fallback. No large shrink of the running text.
  - Output matches Apple's own file transcription apart from recognition and punctuation differences.
  - Cancelled consumer, double finish(), feed after finish(): fine.
  - finish() before any audio: the stream never ends (see note A).
- API use read against the iOS 27.2 `Speech.swiftinterface`: calls and order (input.finish, then finalizeAndFinishThroughEndOfInput) are consistent. No analyzer leak seen when finished with no audio (0 of 3 alive). The throwing paths inside `Dictation.init` were not exercised.
- Lint / type check: no iOS linter; the build type-checks. New warning at Speech.swift:46 (non-Sendable `Dictation` captured in a @Sendable closure).
- Web checks not run: no web files changed.

Files touched vs allowed: ok (Composer.swift, Dictation.swift, Speech.swift, SpeechTests.swift). Composer change is only passing the existing text.

Problems:
1. `ios/Peepl/Services/Speech.swift:171-173` (with :131): no "Voice is not working right now" line when recognition fails and the field already had text. `start` sets `text = before`, so `fail()`'s `text.isEmpty` ("nothing heard") is false and it goes silently to review. Happens after typing, and when talking again after Stop. Breaks the failure requirement; on base a typed-then-talk failure showed the line, since the session text was empty. Fix: compare against the text the run started with, and add a test.
2. `ios/Peepl/Components/Composer.swift:66` + `:143-144`, `Speech.swift:126-131`: text typed (or edited in the review note) while the mic is still being set up is lost. `after: text` is captured at the tap; `start` then awaits permission and `Dictation(names:)` (including a model download on first use, Dictation.swift:38, possibly long, with the field still editable and the mic button unchanged). When recording starts, `voice.text` is the old text, and at review `text = voice.text` overwrites what was typed. Breaks "talking again ... after typing adds to the text instead of replacing it". Found by reading the code, not reproduced in the UI. Setup was near-instant before this change.

Notes (not blocking on their own):
- A. `Dictation.finish()` with no audio fed: `finalizeAndFinishThroughEndOfInput` returns but `transcriber.results` never ends, even after `cancelAndFinishNow`, so `texts` never finishes. In the app, Stop then relies on the 2 s fallback (which cancels the consumer); the paths that never call `texts` just release the analyzer. Worth a code comment or handling.
- B. `Speech.swift:25-45`: `AppleSpeechRecognizer.start` is now a nonisolated async function, so it sets up the engine and writes `dictation` off the main thread (it ran on main before), while `stop()` and the onEnd closure use main. No concurrent call found through `VoiceSession` apart from a narrow window with a previous run's onEnd.
- C. If the screen closes during setup, the mic is still switched on and then off again right away (`Speech.swift:160-161`). It does not stay on.
- D. A tap during a long first-use setup does nothing visible, and speech before the Stop button appears is not recorded (the code's `shortcut:` comment covers the missing status).

Not verified: the real `AppleSpeechRecognizer` (audio session, tap, AVAudioEngine) on a Simulator or device, real microphone input, interruptions or route changes (nothing ends the stream if the engine stops by itself), first-use model download, offline behaviour, locales other than en-US.

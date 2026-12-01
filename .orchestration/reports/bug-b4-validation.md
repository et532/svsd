# Validation bug-b4: PASS

Branch `task/bug-b3` at 985d95e, base `fix/composer-voice-clip` at 85ea7d1. Brief `.orchestration/briefs/bug-b3.md`. Focus: the newest commit. Both problems from the earlier verdict are fixed and no regression was found in what could be run. The real microphone path was not run.

Checks run:
- `xcodegen generate` + `-scheme Peepl` tests on Peepl-W1: PASS, 316 tests, 1 skipped, 0 failures. No warnings from Speech.swift, Composer.swift or Dictation.swift (the earlier Sendable warning is gone).
- `PeeplUI` `VoiceFlowUITests` on Peepl-W1 (180 s allowances): PASS 3/3. `testSpeechPermissionPrompt` again tested nothing ("no alert", found=false).
- Temporary UI tests in a scratch copy (ScriptedRecognizer given a setup delay and a forced failure; real Composer and VoiceSession; not committed), all behaved correctly:
  - Text typed during an 8 s setup is kept: field ends "Typed meanwhile. alpha bravo charlie" (confirmed by screenshot).
  - Failure with typed text: the "Voice is not working right now" line shows, text kept, no Stop button.
  - Failure when talking again after a recording: line shows, earlier words kept, no Stop button.
  - Send during setup: no Stop button and no error line afterwards.
  - Close during setup, reopen: clean field, nothing recording.
  - Double tap during setup: words appear once, no error line.
- Stop and the 2 s fallback: unit tests (`testStopMidStream`, `testStopKeepsLastWords`, `testEmptyFinalResultKeepsWords`, `testStopGivesUpWithoutFinalResult`) pass; `stop()` is unchanged. `fail()` during the grace period now cancels the grace task (read).
- Isolation: compiler SIL shows `AppleSpeechRecognizer.start` is `@MainActor`. The built Debug app has no executor check in the audio tap closure.
- `AppleSpeechRecognizer` stop-during-setup (`stops` counter, Speech.swift:27-31, 54): read only. A stale onEnd cannot trip it (identity check at :49).
- `Dictation.swift` is unchanged since a744cb9, so the earlier real-recording checks were not repeated.
- Web checks not run: no web files changed.

Files touched vs allowed: ok (Composer.swift, Dictation.swift, Speech.swift, SpeechTests.swift; newest commit only Speech.swift and SpeechTests.swift).

Problems (none blocking):
1. `ios/Peepl/Services/Speech.swift:37`: because `start` is now `@MainActor`, the `installTap` closure is inferred `@MainActor` too (SIL: "Isolation: global_actor. type: MainActor"), but it runs on the audio thread. No effect in this build (Swift 5 mode, no runtime check). With `-enable-actor-data-race-checks` or the `DynamicActorIsolation` feature (on in Swift 6 mode) the compiler inserts `_checkExpectedExecutor` in it, which would trap on the first mic buffer. Introduced by this commit. Fix: mark the closure `@Sendable`.
2. `ios/PeeplTests/SpeechTests.swift:220`: the assertion was loosened from `stops == 1` to `stops > 0`, and `reset()` now calls `stop()` itself, so the test no longer covers `recognizer.stop()` at Speech.swift:167. Verified: with that call removed, all 18 SpeechTests still pass. Fix: assert `stops == 2`.
3. Minor, from reading `Speech.swift:181` with `Composer.swift:26`: a failed second recording now ends in `.idle` rather than `.review`, so in Add the tappable "Fix the name" note becomes a plain text field. Text is kept.
4. Pre-existing from a744cb9: after Send during a long first-use setup, mic taps on the same composer are ignored until that setup returns (`starting`, Speech.swift:129-132).

Not verified: the real `AppleSpeechRecognizer` on a Simulator or device (audio session, tap, engine, stop during `Dictation` setup), real microphone input, interruptions and route changes, first-use model download, offline behaviour, locales other than en-US, the system permission prompt.

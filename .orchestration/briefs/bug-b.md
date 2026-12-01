# Task bug-b: voice transcript loses everything before a pause (iOS)
Owner: lead   Builder: opus-expert
Goal: talking about a new person keeps only the last few words. The user said a name and a sentence, paused, said "I met him this semester", and only "I met him this semester" survived (it was saved as a profile called "New person"). The whole dictation must be kept, in Add, Find and the profile composer.

Code: ios/Peepl/Services/Speech.swift (`AppleSpeechRecognizer` yields `result.bestTranscription.formattedString`; `VoiceSession` replaces `text` with each value). On-device `SFSpeechRecognizer` (iOS 18+) is known to restart `formattedString` after a pause; confirm the real behaviour rather than assuming (Apple docs / SDK headers; try to reproduce with `say`-generated audio containing long pauses fed to SFSpeechURLRecognitionRequest or a buffer request, on macOS or the Simulator, if permissions allow; say clearly whether you reproduced it).

Requirements
- Fix at the shared recognizer, with the joining logic in a small pure type that unit tests can drive.
- Must be correct for BOTH behaviours: recognizer restarts after a pause (keep earlier text) AND recognizer stays cumulative (never duplicate text). Also: the final result after Stop containing only the last utterance, the final result containing everything, empty results, partials that revise earlier words (including the first word), punctuation / capitalisation changes, repeated sentences, several pauses in a row.
- Do not rely on a single signal if it can be absent (e.g. `speechRecognitionMetadata`); also consider whether the recognition task can end by itself mid-dictation (final result or "no speech" error while the mic is still on) and keep listening if so, if that is a real path.
- Keep the existing behaviour: stop() waits for the last words with the 2 s fallback; closing a screen stops the mic; scripted recognizer used by UI tests still works. Name fixes are applied to the whole text.
- Do not switch to SpeechAnalyzer / SpeechTranscriber; if you conclude it is the only real fix, stop and report why.

Files you may touch: ios/Peepl/Services/Speech.swift (and a new file ios/Peepl/Logic/Transcript.swift if cleaner), ios/PeeplTests/SpeechTests.swift.
Do not touch: Components/*, Screens/*, docs.
Simulator: use device "Peepl-M3" only. Use `-derivedDataPath build` inside your worktree.
Acceptance check: in `ios/`: `xcodegen generate`, then `-scheme Peepl` unit tests all pass, including new tests that fail on the old behaviour.
If blocked: stop and report. Do not guess at scope changes.

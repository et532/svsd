# Validation bug-b: FAIL
Commit checked: 3eff3ca (task/bug-b) against base fix/composer-voice-clip (85ea7d1), in a detached temporary worktree, simulator Peepl-W1.

Checks run:
- `xcodegen generate` + `-scheme Peepl` unit tests: PASS (321 run, 1 skipped, 0 failures).
- `-scheme PeeplUI`, voice tests only (VoiceFlowUITests x3, M5FlowUITests testAskBarMicListensInFind and testMicDeniedMessageShowsOverTypedText): PASS (5/5). Other UI tests not run.
- "New tests fail on the old behaviour": by reading only (old code showed the last result alone; the restart tests expect a join). Not executed.
- Linter / type checker: no iOS linter. Web tsc / eslint / vitest not run (no web files changed). Compiler warnings in Speech.swift (ScriptedRecognizer, lines 124-125) are pre-existing code.
- Throwaway probe (Transcript.swift compiled with swiftc, calling `add` then `endUtterance` on metadata in the same order as Speech.swift:77-80): 22 of 26 sequences lost or duplicated words (probe: /private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/probe-b/main.swift).
- Real SFSpeechRecognizer behaviour (when metadata arrives, whether the final repeats the last utterance, restart errors): NOT verified. No test drives `AppleSpeechRecognizer.listen`.

Files touched vs allowed: ok (Services/Speech.swift, Logic/Transcript.swift, PeeplTests/SpeechTests.swift).

Problems:

1. Duplication after an utterance-ended signal (blocking; Transcript.swift:22-28, 33-35; Speech.swift:80). After `endUtterance`, `live` is empty so `revises` is always true (line 39); the cumulative branch needs strictly more words than `done` (line 22). Any result that repeats or revises what already ended, without adding words, is appended again.
   - metadata "Sam is a designer." then final "Sam is a designer." gives "Sam is a designer. Sam is a designer." (speak, pause, Stop)
   - same with two utterances and a final repeating the second: "... I met him. I met him."
   - cumulative: final containing everything, equal to the last metadata result, doubles the whole dictation: "My friend Sam. I met him. My friend Sam. I met him."
   - cumulative "My friend Pam." (metadata) then "My friend Sam." gives both.
   - same metadata result delivered twice is doubled.
   The brief requires "final result after Stop containing only the last utterance, the final result containing everything" to be correct. testFinalWithOnlyLastUtterance / testFinalWithEverything never repeat an utterance that was just signalled, so they miss it. The old code never duplicated.

2. Shorter revision after a gap of 1 s or more is appended (blocking; Transcript.swift:19, 40). A non-final polish at end of speech that has fewer words counts as a new utterance:
   - "I met Sam in twenty twenty six" then (+1.4 s) "I met Sam in 2026." gives both.
   - "My friend Sam um" then (+1.5 s) "My friend Sam." gives both.
   - "Some ear" then "Samir Lee" gives "Some ear Samir Lee"; "I" then "Hi" gives "I Hi".
   Also with no gap when few words match: "I am Samantha" to "I'm Samantha Lee" (line 41-43), and "twenty twenty six" to "2026", are duplicated.

3. Words lost on restart (blocking; Transcript.swift:22-24, 39-42).
   - With the signal: "He's a designer." (metadata) then "He's a climber too." (first partial, or after the partial "He's") leaves only the second sentence. "Sam." then "I met Sam at the gym." drops "Sam.". "Hi there." then "Hi", "Hi there.", "Hi there. How are you" drops the first "Hi there.". Cause: 60% word overlap with a short `done` is read as cumulative.
   - Without the signal: "Sam is" then (+2 s) "Sam also climbs" drops "Sam is"; "Yes." then "Yes I did" drops "Yes."; "Sam Lee." then (+0.8 s) "He is" drops "Sam Lee."; "I met Sam." then (+0.8 s) "I met" drops "Sam."; an identical sentence delivered whole after a pause is kept once. Some of these are inherently ambiguous without a signal.
   - Word-by-word partials after a signal did work (probe C4), as did the reported-bug shape.

4. Data race introduced by the restart path (Speech.swift:42 vs 64, called from 88). The audio-thread tap reads `self?.request` while `makeRequest`, on the main queue (recognizer callbacks default to it), reassigns it with the tap still running. Unsynchronised strong-reference read/write: possible use-after-free. Before this change `request` was only written before the tap was installed or after it was removed. Audio arriving between the old task ending and the swap also goes to the ended request.

5. Restart has no limit and ignores whether audio is flowing (Speech.swift:86-88). Any error on a task older than 1 s restarts forever and is never surfaced. If the engine stops by itself (interruption, route change; nothing in the app observes these) or the failure is persistent but slow (server recognizer network error, speech service interrupted), the screen stays "recording" with new tasks being created until the user taps Stop. The old code ended in review / an error message.

6. A stale task can start a new task with the mic off (Speech.swift:33, 38-50, 83-88; narrow). `start` sets `stopped = false` before the throwing calls, but `generation` is bumped only in `listen`. If an earlier recording's task never delivered its end (Stop, 2 s fallback; the task is never cancelled) and the next `start` throws at setCategory / setActive / engine.start, the old callback passes both guards and restarts. Found by reading, not reproduced.

Not problems: Stop and screen close set `stopped` before any later callback, so with the exception in 6 they do not start a new task; `self` is captured weakly in the handler and onTermination (no cycle found); name fixes still apply to the whole text; the 2 s fallback and the scripted recognizer are unchanged.

# Validation bug-b (second round): FAIL
Commit checked: c5c2bc1 (task/bug-b) against base fix/composer-voice-clip (85ea7d1), detached temporary worktree, simulator Peepl-W1 (the brief names Peepl-M3; the caller said W1).

Checks run:
- `xcodegen generate` + `-scheme Peepl` unit tests: PASS (323 run, 1 skipped, 0 failures).
- PeeplUI VoiceFlowUITests: PASS (3/3). Also M5FlowUITests testAskBarMicListensInFind and testMicDeniedMessageShowsOverTypedText: PASS (2/2). Other UI tests not run.
- "New tests fail on the old behaviour": by reading only, not executed.
- No iOS linter. Web tsc / eslint / vitest not run (no web files changed).
- Previous round's probe re-run: 23/26 pass. The 3 that fail (C8, C9, C10: no ended signal, new utterance looks like a revision or repeat) are ambiguous from the data alone.
- New probes (Transcript.swift compiled unchanged, add then endUtterance as Speech.swift:77-80), sources in /private/tmp/claude-501/-Users-vincelin-Documents-Peepl/b06cc57a-050a-498e-8965-ec7506683718/scratchpad/probe-b2/ (main.swift, sweep/main.swift).
- Real SFSpeechRecognizer behaviour (metadata timing, restart after pause, what the final holds): NOT verified or reproduced by this validator. The recognizer models in the probes are assumptions. No test drives `AppleSpeechRecognizer.listen`.

Files touched vs allowed: ok (Services/Speech.swift, Logic/Transcript.swift, PeeplTests/SpeechTests.swift).

User's reported bug (earlier words lost after a pause): only partly fixed. Longer first utterances are kept in the simulated sequences; a short opening such as a name is still deleted.

Problems:

1. Words lost: a short earlier utterance is deleted while the next one is being spoken (blocking; Transcript.swift:24-25, 44-45; reached from Speech.swift:75). `covers` compares the whole kept text, including the current utterance `live`, with the new result. When the earlier part is 1 or 2 words, `live` alone supplies the required 80%, so a restarted result is taken as cumulative and `parts` is cleared. With word-by-word partials and unrelated words: a 1-word opening is deleted when the next utterance reaches 4 words, a 2-word opening when it reaches 9 (fewer if words are shared). Happens with the ended signal and without it, and on the task-restart path.
   - "Sam Lee." pause "He is a product designer at Kiln and we met in Austin." gives only the second sentence.
   - "Daniel Park." pause "I met him through my roommate and ..." loses the name.
   - "Okay." / "So." / "New person." pause, long sentence: the opening is lost.
   - With partials arriving 3 words at a time, 4 words are lost too: "His name is Omar." pause "He is a nurse ..." gives "His name is Omar" gone.
   - Simulated dictations, restarting recognizer: 5 of 10 fail with the signal and 5 of 10 without (word-by-word); cumulative: 10 of 10 pass.
   - Sweep of three-sentence dictations, restart + signal, word-by-word: 416 of 6840 lose words, all with a 1 or 2 word first sentence.
   No unit test has a short earlier utterance followed by a longer one (testRestartAfterPauseKeepsEarlierWords opens with 8 words).

2. Without the ended signal, a short utterance is replaced when the next one shares half its letters or words (minor; Transcript.swift:26, 57). "Okay." pause "Maya Chen." gives only "Maya Chen." (letters "ay"). Mostly ambiguous from text and timing ("I met Sam." then "I met him at a party." reads like a revision), but the 0.5 letter threshold also matches unrelated short words. Matters only if the signal can be absent on a restarting recognizer (not verified).

3. Doubling, low likelihood (minor; Transcript.swift:24-32): a cumulative recognizer that sends the ended signal, then revises a word in a short text while adding words, doubles it: "My friend Pam." (signal) then "My friend Sam. I met him." gives both. Unconfirmed that a real recognizer produces this.

Rechecked, no problem found (by reading; `listen` is untested):
- Locking: `request` is read and written only under `lock`; recognizer callbacks use the default main queue. `level` is still written from the audio thread (pre-existing).
- Restart cap: at most 3 new tasks in a row with unchanged text, only if the engine runs and the task lasted over 1 s; then review or the error message. A user silent through all of them ends the session. An engine that stops without any callback leaves "recording" on screen (as before).
- A stale task cannot restart a new recording (generation bumped and task cancelled in `start`).
- Stop and screen close set `stopped` before later callbacks, so no restart; the 2 s final wait, `reset`, scripted recognizer and name fixes are unchanged.

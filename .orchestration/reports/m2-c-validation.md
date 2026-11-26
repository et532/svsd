# Validation m2-c: PASS

- Build: `Peepl` scheme, generic iOS Simulator, BUILD SUCCEEDED (log /private/tmp/claude-501/m2c-build.log). No UI suites run.
- Files changed vs features-v2: only ios/Peepl/Screens/SettingsView.swift (2 commits). No test asserts these strings.
- Voice claim verified: Speech.swift:33 sets `requiresOnDeviceRecognition = rec.supportsOnDeviceRecognition`, so audio is on device when supported and otherwise goes to Apple's servers. AIClient.swift has no transcribe or audio path, so voice is never sent to OpenAI. Note: AppleSpeechRecognizer.swift does not exist; the code lives in Speech.swift.
- Facts claim verified: AIClient.swift:88-91 sends job, lives, from, met, tags, story (600 chars), 2 recent moments (120 chars), never ids. Rank sends everyone, so "everyone in your list" is right.
- Minor, non-blocking: footer's list omits the "met" (where you met) field.

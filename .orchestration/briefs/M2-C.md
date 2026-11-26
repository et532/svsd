# Task m2-c: Settings privacy wording
Owner: lead   Builder: sonnet
Branch: task/m2-c off features-v2, own worktree.
Goal: In ios/Peepl/Screens/SettingsView.swift the OpenAI footer must say OpenAI gets "short facts about everyone in your list" (AIClient.rank / facts really send everyone). Read Services/Speech.swift, AppleSpeechRecognizer.swift and AIClient to find exactly when voice audio can leave the phone (on-device recognition flag? OpenAI transcribe only with the switch on? Apple server recognition fallback?). Make the About line say exactly that in plain words. In your report state what the code does with file:line.
Files you may touch: SettingsView.swift and any test asserting its text. Nothing else.
Machine rules: never read raw xcodebuild output (log to file, grep -E "error:|Executed|failed"); own -derivedDataPath; do NOT run UI test suites (only unit tests of affected text, if any). No em dashes. No push. Commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
Acceptance: builds; text correct. If blocked: stop and report.

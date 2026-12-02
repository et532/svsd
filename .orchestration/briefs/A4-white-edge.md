# Task A4: Remove white edge from cards
Owner: lead   Builder: sonnet
Goal: Cards have NO white ring or shadow in light and dark mode: Connections rows, profile summary/bio card, to-dos, Where tiles, Dates, Remind me, moments, Add result cards. The white edge/shadow stays only on: ask bar, add-person button, text inputs/Composer, Try to cover card, top-left Mindmap/List toggle, Settings button. Cleanest approach: make .glass() / pastel() edge-less by default and add a distinct modifier (e.g. .pastelEdged()) for the special elements, applying it at those call sites.
Files you may touch: ios/Peepl/Theme.swift and call sites (grep .glass( and .pastel( across ios/Peepl; about 50) but only to switch modifier names; no other edits.
Do not touch: Capture.swift, Models.swift, NameNote, mindmap logic.
Acceptance check: build passes; unit tests pass; simulator screenshots light and dark of Connections, a profile, Add result, and the ask bar (still edged).
Validator should also check: list of call sites mapped sensibly; settings button, toggle, ask bar, add button, Composer, cover card still edged.
If blocked: stop and report.
Base branch: fix/add-flow-bugs (create worktree branch task/A4 from it). iOS app in ios/Peepl. After adding Swift files run `xcodegen generate` in ios/. Simulator: iPhone 18 Pro (already booted). Build: xcodebuild -project Peepl.xcodeproj -scheme Peepl -destination "platform=iOS Simulator,name=iPhone 18 Pro" -derivedDataPath build build. Use a separate -derivedDataPath inside your worktree so parallel builders do not clash. Do NOT touch any physical device. Visual items: simulator screenshot only. Commit on your branch. Never push.

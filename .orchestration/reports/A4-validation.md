# A4 validation
Verdict: PASS with gaps (profile and Add result visually unverified)
Branch task/A4 (fc88ea5), 7 files, all on the allowed list (Theme.swift plus modifier switches at call sites); no Capture/Models/NameNote/mindmap changes.
- Build and unit tests (scheme Peepl, own simulator A4-sim, own derivedDataPath): TEST SUCCEEDED.
- Approach: `.glass(r)` is now a plain fill with no edge or shadow; `.pastel(in:)` keeps the edge and shadow. Call sites mapped sensibly:
  - Still edged (pastel): AskBar pill and add button, Composer outer, TopControls toggle, Settings button, MindmapPill/Filters, CoverChecklist card, text fields in the edit sheets, Consent button, onboarding demo pills.
  - Edge-less (glass): Connections rows, Settings section card, profile cards (summary, to-dos, Where, dates, moments, remind me), AddView result card, Find result cards, mutual picker, onboarding demo cards, tip callout, and the Composer's inner text area.
- Screenshots (light and dark) of Connections: rows have no white ring or shadow. Ask bar, add button, view toggle and Settings button keep the edge. Dark mode was set by the app's own setting, because `simctl ui appearance` did not change the app's look.
- NOT verified visually: profile, Add result card, Composer, Try to cover card. I cannot tap in the simulator from here. Checked by code only: ProfileView lines 205/293/335/363/416/437/508/773 and AddView line 204 use `.glass`; Composer outer and CoverChecklist line 45 use `.pastel`.
- Note: the Settings section card (SettingsView:54) lost its edge. It was not on the brief's keep list, so this is consistent.
- Cleanup: temp simulator deleted, plus a leftover A4-sim.

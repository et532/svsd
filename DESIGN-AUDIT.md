# Design audit: native iOS app (`ios/Peepl/`)

2026-11-27, branch `design/ios-audit` (from `features-v2` at `c077a36`).

**How it was checked:** I read every screen and component against `Theme.swift` and the design rules in `CLAUDE.md` (no Liquid Glass, `Theme.pastel` / `.glass()` on every card, Geist through `Theme.font` / `Theme.mono`). I checked contrast with the WCAG formula and took screenshots on the iPhone 17 Simulator (iOS 27.2): onboarding step 1, Connections with sample people, and the empty state. The Mindmap, Add, Find and Profile screens need taps to reach, and the Simulator panel's access prompt wasn't answered, so I reviewed those from code only. The open-design daemon (`http://127.0.0.1:55559`) wasn't running and the `od` CLI isn't installed, so all of this uses the codebase's own tokens.

**Overall:** the app is already consistent. There is no Liquid Glass left, every card uses `.glass()` / `.pastel()`, every text uses Geist (apart from Settings and the crash screen), and most icon buttons have labels. Most problems were small: hex colours repeated outside `Theme`, controls drawn smaller than 44 pt, and a few missing VoiceOver details.

Point estimates use the house scale: how much each one costs the design (‑1 small, ‑3 serious).

---

## Round 2: your decisions (2026-11-27)

You said yes to all 17 proposals (Part 2 items 1–9 plus the feel and behaviour items from Part 3). This is what changed.

| # | Item | What changed |
|---|---|---|
| 1 | Settings in Geist | The list, its headers and footers use Geist, and controls are tinted `night`. The system nav title ("Settings", "Done") is still SF; changing it would need a UIKit appearance override. |
| 2 | Bigger chip buttons | Talked today, Snooze, + tag and the tag ideas are drawn 32 pt with a 44 pt tap area (`ProfileChip(button:)`). Plain tags stay 24 pt. |
| 3 | Mindmap VoiceOver | One element per person. Activating one selects them like a tap, and the name pill then opens the profile. |
| 4 | Undo | The tap area covers the toast's full height. |
| 5 | Empty-state links | Each is 44 pt tall, stacked with no overlap, so they sit a little further apart. |
| 6 | Mindmap pill | One pastel fill, like every other card. |
| 7 | To-do circle | 75% opacity, 3.6:1 contrast. |
| 8 | View switcher | 44 pt buttons; the pill is still 54 pt. |
| 9 | Mutual captions | 11 pt. |
| 10 | Mutuals row | Fades out over the trailing 12%, so it reads as scrollable. |
| 11 | Faster motion | `Motion.smooth` went from 0.4 to 0.3 s (tab switch, expand / collapse, content swaps). Onboarding's Next comes in with the ease-out `Motion.entrance`. |
| 12 | Swipe to close Add / Find | The same left-edge swipe as profiles. |
| 13 | Profile grows from the row | `GrowTransition` + `ProfileLink` (`Components/Reveal.swift`). It works from Connections rows, Reach out, Find results, the mindmap pill and Mutuals. Back shrinks it into the same place; an edge swipe still slides it off. Add's result cards still slide, because that screen replaces itself. Frames: `docs/profile-grow-frames.png`. |
| 14 | Delete person | The confirmation stays, and its text now says you can undo for a few seconds. It is followed by a "Name deleted" toast with **Undo**, which puts back the person, their moments and to-dos, links in both directions, and other people's notes about them (`PeopleStore.undoDelete`, unit-tested). |
| 15 | Tinted neutrals | `bg` `f4f3f6`, `mapGround` `edecf0`, `ground300` `cdcbd1`, tinted toward the ink's lavender. |
| 16 | One blue | `Theme.accent` `2F4FD0` replaces `focus` and `voice`. The palette is written at the top of `Theme.swift`: tinted neutrals, `night` for primary buttons, one blue accent, and lime only for the success toast. |
| 17 | Mindmap tip | The one-time tip now reads "Tap someone to see who they know." and comes before the ask-bar tip, so it shows on the first mindmap visit (`OnboardingState.Tip`; `ONBOARDING.md` updated). |

**Still open:**
- Part 2 items 10 and 11 (nits).
- From Part 3: see-through pastel edges, sliding numbers on "N added", the Find draft field's nested corner radius, and a `.disabled` guard on Add's "New profile".

---

## Part 1: fixed on this branch

These change no pixels, except the Find and mic-primer pills, which grew from 40 to 44 pt.

**Fixed: 22 hardcoded hex colours outside Theme**

The same colours were typed as hex in many files: the lavender shade `3b2a5e` (bottom gradients and onboarding shadows), the pastel fill `faf7ff`, the mindmap ground `ededed`, the `cccccc` "Met …" line, toast lime `d6f23c`, the open-moment blue `4f7cff`, the recording blue `2F4FD0` and the Composer's `eee7fb`. Changing one meant hunting through files. Each is now one token in `Theme.swift` (`shade`, `surface`, `edge`, `mapGround`, `ground300`, `lime`, `accent` (the two blues merged in round 2), `lavender`), and `pastel()` uses them. The only hex values left outside Theme are data (blob colours, aura orbs) and one gradient in the onboarding demo.

(‑2 points)

**Fixed: controls smaller than 44 pt**

| Control | Was | Now |
|---|---|---|
| Ask bar: clear-filter ✕ | 12 pt glyph | 36 × 44 pt, glyph in the same place |
| Ask bar: "← Name" back pill | 34 pt tall | 44 pt tap area, drawn the same |
| Composer: mic, stop, send | 40 × 40 | 44 × 44 tap area, drawn the same |
| Composer: "Allow microphone" / "Type instead" | 40 pt | 44 pt |
| Composer: "Open Settings" link | ~16 pt | 40 pt tap area |
| Profile: voice note play | 32 × 32 | 44 × 44 tap area, drawn the same |
| Profile: "View connections" | ~16 pt | 44 pt tap area |
| Find: Draft a message / Copy Text / Share | 40 pt | 44 pt |
| Empty state: "Try with sample people", "Restore from a backup file" | ~17 pt | 31 pt (see open item 5) |

"Drawn the same" uses a new `View.hitArea(_:_:)` in `Theme.swift`: padding, then `contentShape`, then the same padding taken back off, so the layout doesn't move. A throwaway UI test confirmed it: the button's frame grew from 16 to 30 pt, and a tap 12 pt below the text still hit it.

(‑2 points)

**Fixed: VoiceOver gaps**

- The ✕ on Add / Find said "Back". It now says "Close"; its identifier is still `Back`, so the UI tests don't change (`Screens/Shell.swift`).
- The Mindmap / Connections toggle never said which view was selected. It now has the `.isSelected` trait (`Components/TopControls.swift`).
- Filters now says what it groups by ("Group by City") (`Components/MindmapFilters.swift`).
- The mindmap `Canvas` was invisible to VoiceOver. It now reads "Mindmap of N people" with a hint to use Connections (`Screens/MindmapView.swift:78`). See open item 3 for the full fix.

(‑2 points)

**Fixed: SF Symbols sized with the system font**

Four icons in onboarding used `.font(.system(size:))`, so they didn't grow with Dynamic Type while the text next to them did: the Back chevron (`OnboardingFlow.swift`), the chip checkmark and the privacy row icons (`OnboardingSteps.swift`), and the demo cursor (`OnboardingDemos56.swift`). They now use `Theme.font`, which renders the same at the default size.

(‑1 point)

**Fixed: Connections row with long names / large text**

The row was `.frame(height: 70)` with no line limit on the name. A long name wrapped and got clipped, and large Dynamic Type sizes clipped the subtitle. The name is now one line and the height is `minHeight: 70` (`ConnectionsView.swift`). It looks the same at the default size.

(‑1 point)

---

## Part 2: open, needs your call

These change how something looks, so they're proposals, ranked most important first. **Items 1–9 are done (see Round 2). 10 and 11 are still open.**

**1. Settings is the one screen not in Geist**

`SettingsView` is a system `List`, so its rows, headers and footers use SF Pro. Two footers also hardcode `.font(.footnote)` / `.foregroundStyle(.secondary)`. CLAUDE.md says Geist is "used everywhere". In the app it's the only screen with a different typeface.

**Fix Required:** in `ios/Peepl/Screens/SettingsView.swift`:

```swift
List { … }
    .font(Theme.font(16))            // rows
// the two loose footnotes (lines 54 and 79):
.font(Theme.font(13)).foregroundStyle(Theme.inkMuted)
```

Headers and footers may still need `Theme.mono(11)` set on the `Text` inside `header:` / `footer:` to match the Profile section labels. Check this with a screenshot.

(‑2 points)

**2. Profile chips are 24 pt tall and used as buttons**

`ProfileChip` (`Screens/ProfileView.swift:606`) is `padding(.vertical, 5)`, about 24 pt. The same chip is the button for **Talked today** and **Snooze 30 days** (`pill()`, line 163), **+ tag** (line 247) and the tag suggestions (line 255). The chips sit in a wrapping row, so an invisible tap area would overlap the row below.

**Fix Required:** give the chips that act as buttons a taller size, and keep plain tags at 24 pt:

```swift
struct ProfileChip: View {
    let text: String
    var ghost = false
    var button = false
    var body: some View {
        Text(text).font(Theme.font(12, .medium)).foregroundStyle(Theme.inkMuted)
            .padding(.horizontal, 10).padding(.vertical, button ? 9 : 5)   // 32 pt drawn, plus hitArea(0, 6) = 44
            …
    }
}
```

(‑2 points)

**3. The mindmap can't be explored with VoiceOver**

The graph is drawn in a `Canvas`, so VoiceOver now hears one summary (fixed above), but can't reach a person, which is the main thing the screen is for. The Connections tab is a working fallback, which is why this isn't higher.

**Fix Required:** expose the visible people as accessibility children, in reading order:

```swift
Canvas { … }
    .accessibilityElement(children: .contain)
    .accessibilityChildren {
        ForEach(people) { p in
            Rectangle().accessibilityLabel(p.name).accessibilityValue(p.subtitle)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { select(p.id) }
        }
    }
```

(‑2 points)

**4. Undo in the toast is about 20 pt tall**

`Screens/Shell.swift:181`. The toast is 44 pt, but only the word "Undo" is tappable, and it is on screen for a few seconds only, so a missed tap means losing the delete.

**Fix Required:** make the whole right part of the toast the button: `Button(action: undo) { Text("Undo").padding(.vertical, 12).padding(.horizontal, 8).contentShape(.rect) }.padding(.vertical, -12)`, or drop the toast's vertical padding and give the button `frame(minHeight: 44)`.

(‑1 point)

**5. Empty-state text buttons are 31 pt apart**

`ConnectionsView.swift:127-133`. "Try with sample people" and "Restore from a backup file" sit 31 pt apart (centre to centre), so neither can have a 44 pt target without overlapping the other. They're at 31 pt now.

**Fix Required:** set `VStack(spacing: 10)` → `16` for these two, then `hitArea(16, 14)`, or put them side by side.

(‑1 point)

**6. Mind-map pill has two fills stacked**

`Components/MindmapPill.swift:22-23` draws `.background(.white.opacity(0.8))` and then `.pastel(in: Capsule())`, which adds a second `faf7ff` fill behind it. It's the only pastel surface with two fills, so it looks whiter than every other card.

**Fix Required:** use the one surface: `.pastel(in: Capsule(), tint: .white.opacity(0.8))` (keeps today's look) or plain `.pastel(in: Capsule())` (matches everything else).

(‑1 point)

**7. To-do ring is below 3:1 contrast**

`Screens/ProfileView.swift:633`: the empty circle is `inkMuted` at 60%, 2.75:1 on the card. That's under the 3:1 WCAG asks for controls. Done rows at 45% opacity are 2.96:1 (disabled-looking on purpose, which is fine).

**Fix Required:** `Theme.inkMuted.opacity(0.75)`, which gives 3.6:1.

(‑1 point)

**8. View switcher buttons are 42 pt**

`Components/TopControls.swift:32`. The buttons are 42 pt (from the web's 42 px blob in a 54 px pill). That's 2 pt short, and the pill's padding fills most of the gap.

**Fix Required:** `.frame(width: 44, height: 44)` and `.padding(5)` keeps the pill at 54 pt. The blob grows by 2 pt.

(‑1 point)

**9. Mutual captions at 10 pt**

`Screens/ProfileView.swift:351`. 10 pt is the smallest text in the app, under the 11 pt Apple recommends. It only shows when a mutual has a note.

**Fix Required:** `Theme.font(11)`.

(‑1 point)

**10. Grey chevrons are faint**

`.foregroundStyle(.tertiary)` on the Connections row (`ConnectionsView.swift:103`) and Find result (`FindView.swift:201`) chevrons gives about 2.1:1. They're decorative (the whole row is the button), so this is a nit. `Theme.inkMuted.opacity(0.6)` would match the to-do and moment chevrons.

(‑0 points, nit)

**11. Crash screen uses system fonts**

`PeeplApp.swift:24-26`: "Peepl can't open your people right now" uses `.title3` / `.caption`. It only shows when the store fails to open, so system fonts may be deliberate (it shouldn't depend on bundled files). Leave as is unless you want it on-brand.

(‑0 points, nit)

---

## Part 3: polish checklist

Each tip from the "feels expensive" checklist, checked against the app. Web-only CSS tips are left out.

**Fixed on this branch (from this list)**

- **Bottom gradients went grey in the middle.** The ask bar and profile gradients ran from `.clear` (see-through *black*) to the lavender shade, so the middle was muddy. They now fade from the shade at 0% to 45% (`Components/AskBar.swift:42`, `Screens/ProfileView.swift:88`).
- **No haptic on view / group switches.** Haptics already come with to-dos, chips and saves. The Mindmap / Connections toggle and the Group by menu now give a `.selection` tick (`Components/TopControls.swift:20`, `Components/MindmapFilters.swift`).
- **44 pt hit areas.** See Part 1.

**Type**

| Tip | Result | Where |
|---|---|---|
| Tabular numbers where digits change | Pass | The only changing number is "N added" in Add, which is already Geist Mono (`Screens/AddView.swift:155`). Other numbers are fixed once shown. |
| Balanced headings, no widows in hero text | Pass | Onboarding step 1 breaks well on the iPhone 17 (screenshot). SwiftUI has no `text-wrap: balance`; check the longest headings on the iPhone 17e. |
| Icon weight matches the text next to it | Pass | Chevrons are semibold beside medium text; ask bar / tab icons are regular beside regular. |
| Readable line length | Pass | iPhone only (`TARGETED_DEVICE_FAMILY: "1"`), single column, 16 to 24 pt margins. |
| Good x-height at small sizes | Gap | Geist is fine, but 10 pt mutual captions are too small (open item 9). |

**Colour and surfaces**

| Tip | Result | Where |
|---|---|---|
| Tinted neutrals, not pure greys | Gap (proposal) | Text inks are tinted (`16121c`, `5b5361`), but the grounds are pure grey: `bg` `f4f4f4`, `mapGround` `ededed`, `ground300` `cccccc` (`Theme.swift:13,22`). These came from the Figma, so tinting them (e.g. `f4f3f6`) is your call. |
| See-through borders / dividers | Gap (proposal) | `Divider()` is already see-through. The pastel edge is a solid `e6def5` (`Theme.swift:19`); `Theme.shade.opacity(0.12)` would look almost the same and adapt to any ground. |
| One accent, only on the key element | Gap (proposal) | The dark `night` pill is the main accent, plus three more: lime (toast), `focus` blue (open moment) and `voice` blue (recording). Each is in one place, but the two blues could be one token. |
| Dark mode: depth from lighter surfaces | Not applicable | There is no dark palette. |
| Gradients blend without going grey | Fixed (above) | The aura orbs are blurred colour on grey, which is fine. |

**Layout**

| Tip | Result | Where |
|---|---|---|
| Nested radius = outer − padding, `.continuous` | Mostly pass | SwiftUI's `RoundedRectangle` / `.rect(cornerRadius:)` are `.continuous` by default. One mismatch: the draft field in a Find card is radius 16 inside a radius-20 card with 16 pt padding (`Screens/FindView.swift:224`). The rule gives 4, which would look odd, so leave it, or use 12 with 8 pt padding. |
| Optical centring | Pass | Icon buttons use fixed square frames; no off-centre glyphs in the screenshots. |
| Most important thing is biggest | Pass | Screen titles at 28 to 32 pt, names 16 to 20 pt medium, the add button is the largest control. |
| Single column | Pass | |
| Key info pinned | Pass | The profile banner collapses into a bar that keeps the name; the ask bar is fixed. |
| Fade the edges of horizontal scrollers | Gap (proposal) | The Mutuals row (`Screens/ProfileView.swift:334`) clips hard at the card edge. Proposal: `.mask(LinearGradient(stops: [.init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))`. |
| Safe areas | Pass | Backgrounds run under them; controls stay inside. |
| No layout shift while loading | Pass, one note | Add and Find show shimmer cards the same size as the result. Find swaps the quick answer for the model-upgraded one, which can reorder cards; that's intended ("show cached, then refresh"). |

**Motion**

| Tip | Result | Where |
|---|---|---|
| UI animations under 300 ms | Gap (proposal) | `Motion.snap` is 0.28 s, but `smooth` (0.4 s, tab switch, expand / collapse), `pop` (0.45 s spring) and `layer` (0.5 s) are longer (`Motion.swift:4-7`). The circle reveal is deliberate hero motion. Proposal: `smooth` 0.3 s for frequent actions (tab switch, moment expand), keep the rest. |
| Ease-out for entering | Gap (proposal) | `Motion.ease` is ease-in-out and is used for things appearing, e.g. onboarding's Next button (`Screens/Onboarding/OnboardingFlow.swift:58`). `Motion.entrance` (decelerate) already exists; use it there. |
| Interruptible (springs) | Pass | Most tokens are springs (`snappy`, `smooth`, `spring`). |
| Starts from where it was triggered | Pass | The circle reveal grows from the tapped button and closes into the ✕. |
| Shared-element transitions | Gap (proposal) | A profile slides in from the right (`Screens/Shell.swift:164`) and the avatar doesn't carry over from the row. A `matchedGeometryEffect` on the avatar or `.navigationTransition(.zoom)` would join them. This changes behaviour, so it's your call. |
| Stagger list items | Pass | `.appear(i)` on lists, profile sections and Find cards; Connections staggers only on first load. |
| Numbers slide | Gap (proposal) | "N added" could use `.contentTransition(.numericText())`, but the count isn't changed inside an animation, so this needs `withAnimation` in `finishNew` too (logic, so not touched). |
| Icon swaps blend | Pass | Voice-note play / pause uses `.symbolEffect(.replace)`; the Composer's mic / stop / send scale and fade. |
| Inertia and snapping | Pass | The mindmap glides; the profile banner snaps (`SnapBanner`). |
| Frequent actions animate less | Pass, see the 300 ms item | Row presses are 0.18 s; the tab switch is the one frequent action that's slow. |

**Interaction**

| Tip | Result | Where |
|---|---|---|
| 44 pt hit areas, extra area past the visible element | Fixed / open | See Part 1, and open items 2, 4, 5 and 8. |
| Hick / Miller (few choices, chunked) | Pass | Three example cards in Find, five sort options, sections on the profile. |
| Respond within 400 ms | Pass | Presses respond at once (`PressStyle`); Find shows a "thinking" state straight away. |
| Messy input, clean output | Pass | Free-form notes become structured profiles; names are outlined so they can be fixed. |
| iOS conventions | Pass, one gap | System menus, sheets, context menus and edge swipe are all used. The gap: Add / Find close only with the ✕, with no swipe (`Screens/Shell.swift:308` limits the edge swipe to profiles). |
| Natural mapping | Pass | |
| Looks tappable before it's touched | Gap (proposal) | Mindmap dots don't look tappable until you try one. The first-run tips cover Add but not the map; a one-time "Tap someone" tip on the first mindmap visit would help. |
| Haptics with visuals | Pass (fixed above) | |
| Progressive disclosure | Pass | Moments are collapsed, tag ideas show only while adding, onboarding comes in steps. |

**"Feels expensive"**

| Tip | Result | Where |
|---|---|---|
| Optimistic updates | Pass | Everything is local SwiftData; changes show at once. |
| Undo toasts instead of confirmations | Gap (proposal) | Tags, to-dos, moments and mutuals use `Nav.deleteWithUndo`. **Deleting a person** still uses a "This can't be undone" dialog (`Screens/ProfileView.swift:113`). It's the biggest delete, so keep the dialog or add Undo; your call. |
| Skeletons while loading | Pass | Add and Find shimmer cards. |
| Blurred image placeholders | Not applicable | Avatars are bundled images and load at once. |
| Cached results, then refresh | Pass | Find shows the rules / embedding answer first, then the model-upgraded one. |
| Swipe-to-dismiss, interactive back | Pass / gap | Sheets swipe down, and the profile has an interactive edge swipe. Add / Find don't (see iOS conventions above). |
| One-time-code autofill | Not applicable | |
| No double submits | Pass | Composer send clears the field, so a second tap finds no Send button. "Neither, add a new profile", "Add to their profile" and moment saves change screen at once. "New profile" (`Screens/AddView.swift:99`) starts a `Task`; it runs straight away on the main actor, so a double tap is very unlikely. A `.disabled` while saving would close it fully. |
| An empty state on every screen | Pass | Connections and Mindmap (`EmptyPeople`), Find with no match ("Closest, but not quite"), and a profile with no to-dos (the "Add something to do" row). |

**Forms**

| Tip | Result | Where |
|---|---|---|
| Fastest option on top | Pass | "Add someone" is the dark primary in the empty state; Add shows the matching existing person first. |
| Recognise input early | Pass | Names, company, school and places are outlined as you type or talk. |
| Validate on leaving a field | Pass | Inline tag / to-do fields save when you leave them; Edit only disables Save (`canSave`), with no errors per keystroke. |

---

## Not checked

- Mindmap, Add, Find, Profile and the sheets on a running Simulator (they need taps; see "How it was checked").
- A real device: haptics, the circle reveal and touch feel.
- Dark mode: the app has no dark palette (all tokens are light). That's a product decision, not a bug.

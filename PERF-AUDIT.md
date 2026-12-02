# Peepl performance audit (2026-12-02)

**How measured:** `ios/PeeplTests/PerfTests.swift` (run: `xcodebuild test ... -only-testing:PeeplTests/PerfTests`, look for `PERF` lines) on the iPhone 18 Pro **Simulator, Debug build, 201 sample people**. Simulator + Debug numbers are 2-5x slower than a phone in Release, so read them as ratios, not as what the user feels. No Instruments / on-device trace was run (not available here); anything marked *estimated* is from reading code. Web: `npm run build` size output + `tsc` / `eslint` only.

## Fixed (before → after, same machine)

| # | Where | Finding | Before | After |
|---|---|---|---|---|
| 1 | Connections, `ConnectionsView.swift` body | `dueIds` / `people` / `coming` were computed properties read **inside the row `ForEach`**, so every realized row re-ran `Nudges.due` over all people (each person: DateFormatter built + two date parses + Calendar math). Any state change (sort, snooze, scroll-triggered refresh) re-ran it per row. | 29 ms per `Nudges.due`; per-row pattern for 201 rows 6.3 s (a screenful of ~12 rows ≈ 350 ms per refresh) | now computed once per body; `Nudges.due` 1.3 ms (22x). Whole 201-row pattern if it were still per row: 0.3 s |
| 2 | `Nudges.daysSince`, `Capture.today`, `MindmapMath.auraDepth` | A new `DateFormatter` per call (also 200x per mindmap sync). Now one shared `Capture.dayFormatter`; `daysSince` is plain civil-day arithmetic (checked against Calendar over 12 000 consecutive days, `testDaysSinceMatchesCalendar`). | see #1 | see #1 |
| 3 | Add box, `NameFixes.swift` | `outlines()` runs on **every keystroke**; for each saved person it compiled a new `NSRegularExpression` (`has(first, in:)`). Name regexes are now cached; the two fixed patterns are static. | 76 ms per keystroke (200 people) | 4.4 ms (17x) |
| 4 | Mindmap draw, `MindmapView.swift` | per-link per-frame array + `compactMap` + `max` allocation to find a "newest" plopping person, although `born` is empty almost always. Skipped when empty. | not separately timed (allocation per link per frame, ~hundreds per frame) | no allocation in the steady state |

Unit scheme `Peepl`: 332 tests, 0 failures, 1 skipped (same skip as before).

## Measured and fine (no action)

- Mindmap layout `frame()`: avg 1.6 ms while the force layout spreads (400 frames, worst 2.5 ms), 0.15 ms settled or panning, including 200 `drawnPosition` calls. `sync` is 3 ms, mostly the signature string join, and runs once per data change. The CPU side of the mindmap is not the problem. **GPU / Canvas draw cost was not measured** (the app has `-mindmapFPS YES` which prints fps and draw ms; run it on a device).
- Blob avatars: `Blobs.image` is cached, 201 avatar lookups 0.7 ms. `Person.subtitle` 0.4 ms per 201.
- Find runs off the main thread (`Task.detached` in `FindView.ask`). `PersonInfo.init` x200 is 6 ms on main when Find sends a question: fine.

## Fixed in round 2 (user accepted all; checked by screenshot on the Simulator, not timed)

- **Find warm-up:** `FindView` loads the search model and shipped vectors in a background task when it opens (was inside the first question).
- **Aura grain: reverted.** Drawing the grain as a separate static image layer looked like harsh black-and-white static on a real iPhone (fine on the Simulator), so `AuraBackground` is back to drawing the grain inside its canvas. Not retried.
- **Profile / Add card blurs:** the `blur(radius: 23)` circles became `SoftCircle` (`Components/SoftCircle.swift`), one gaussian-edged radial gradient each, no filter. The banner looks the same on screen.
- Unit scheme: 332 tests, 0 failures.

## Not fixed: ranked by impact vs effort (items 1-3 below are now done, see above)

1. **First Find: model + vector load (estimated, not measured).** `MiniLM.init` dequantizes ~22 MB of int8 weights to fp32 and `Semantic.shippedVectors` decodes a 2.2 MB JSON of base64 vectors, both lazily inside the first search's detached task. Fix: warm both from a background task when Find opens (web has `preloadModels`). Low effort, medium impact on first question latency. Needs a device measurement first.
2. **`AuraBackground` redraws a full-screen tiled grain every frame (30 fps)** (`Components/AuraBackground.swift:12`), and stays mounted under Add / Find / profile layers (`Shell.swift:152`). Fix: draw the grain once as a static layer under the animated orb canvas; pause the timeline while an opaque layer covers it (resume jump is the risk: orbs drift slowly, but check it). Low-medium effort, impact unknown without Instruments (a render probe via `ImageRenderer` gave unusable numbers and was dropped).
3. **Profile open / close and banner (`Reveal.swift`, `ProfileView.swift` `HeroPin`, `Recede`).** Three `blur(radius: 23)` circles in the hero (`ProfileView.swift:743`) are rasterized offscreen while the page scrolls and the banner morphs. Fix: replace by radial gradients like the mindmap orbs did (no blur filter). Medium effort, visual change must be checked. Estimated; not traced.
4. **Mindmap per-frame lookups:** string-keyed dictionary reads (`radii`, `depth`, `m.dots`, `born`) per node and per link per frame; `ctx.draw(Text)` per node once initials show. Could index by node position. Medium effort; only matters past a few hundred people; CPU side is already 0.15 ms.
5. **`MindmapView.body` rebuilds big arrays for `onChange`** (`people.map(\.id) + flatMap(\.knows) ...`) on every body pass (selection, pause flips). Cheap now (3 ms for 200) but grows linearly; could compare a store-provided revision counter instead.
6. **`ProfileView.mutuals`** does `everyone.first {…}` per mutual (O(m·n), small). `Connections` rebuilds the `.animation(value: people.map(\.id))` array each body: fine at 200, worth a revision key at thousands.
7. **Launch:** `Seed.loadIfEmpty` fetches and decodes `seed.json` (565 KB) once per install on main; negligible after that. Not measured.
8. **Web (not changed; the web app is the spec, not the shipped product):** main bundle 671 kB / 227 kB gzip includes all seed people (`seedA/seedB`) though the app starts empty; `import()` them only for `?samples` / `?mock`. 18 blob JPGs (~20 kB each) are `eager` globbed (`Avatar.tsx:6`). The 27 MB `ort-wasm` is lazy in the worker (fine). `eslint` shows 3 warnings, no errors. Existing fixes in CLAUDE.md (gradient discs, ml worker, embedding cache) were not redone.

## Needs a device
Scroll smoothness of Connections (the 56 pt `.mask`, 70 pt cards with a shadow-less fill), profile grow transition frame rate, dark mode, voice latency. Run the unit probes in Release on a phone, and Instruments' SwiftUI + Animation Hitches templates for #2 and #3 before changing them.

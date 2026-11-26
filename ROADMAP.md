# Peepl roadmap

Written 2026-11-26 from `PLAN.md`, `DECISIONS.md`, `ONBOARDING.md` and checks of the code. `PLAN.md` has the detail; this is the order of work.

**Who:** *You* = needs your accounts, money, phone or a decision. *Claude* = can be built or checked here.
**Size:** S = under an hour, M = about a session, L = several sessions (rough).

## Where things stand

- The iOS app has list, profile, Add (typed and voice), Find, mindmap, onboarding, nudges, backup and on-device AI, tested on the Simulator.
- You have run it on your iPhone with a free account. That install expires **December 2**.
- OpenAI does not work from the iPhone: no paid Apple program, and `APPLE_APP_ID` is not set on Vercel.
- Four commits are not pushed, and two doc edits are not committed.

## 0. Do now

| # | Task | Who | Size |
|---|---|---|---|
| 0.1 | **Bug:** the Settings text still says OpenAI gets "a few facts about candidate people". It now gets facts about everyone (`SettingsView.swift`). | Claude | S |
| 0.2 | Re-run the UI tests (not run since the Find, consent and AI changes). | Claude | S |
| 0.3 | Check the OpenAI project has a monthly spending limit. | You | S |
| 0.4 | If the `APP_TOKEN_SECRET` on Vercel is the one that was printed in the terminal, replace it. Cancel the unfinished `APPLE_APP_ID` prompt. | You | S |
| 0.5 | Close the Supabase hole: `supabase/migrations/0001_init.sql` lets anyone with the public key **read** every table. If a Supabase project exists, drop those policies or delete it. (I don't know whether one is live.) | You + Claude | S |
| 0.6 | The repo `et532/svsd` is **public**. Decide whether the video, the branding PDF and the planning files should be, then push. | You | S |

## 1. Product gaps (before anyone else uses it)

| # | Task | Who | Size |
|---|---|---|---|
| 1.1 | Version the saved-data format (SwiftData has no versioned schema), so later changes can't lose anyone's people. | Claude | S |
| 1.2 | **Edit a person:** name, job, from, met, lives now, story. There is no way to fix a wrong detail today. | Claude | M |
| 1.3 | Edit or remove tags, to-dos and moments (today you can only add or tick off). | Claude | M |
| 1.4 | Link two people you already have as mutuals, and unlink them, from the profile. | Claude | S |

## 2. Test on your iPhone

| # | Check | Who |
|---|---|---|
| 2.1 | Voice: real microphone, Apple's speech recognition, permission denied, the profile mic. | You |
| 2.2 | Motion: profile banner, circular reveal, haptics, mindmap plop, onboarding steps 2 to 6. | You |
| 2.3 | On-device AI with Apple Intelligence on and off; Find speed (2 s target, only measured on the Simulator). | You |
| 2.4 | Nudges pick the right people and reset after a new moment. | You |
| 2.5 | Back up, send the file to yourself, restore on a second device. | You |
| 2.6 | Largest text size, VoiceOver, Reduce Motion. | You |
| 2.7 | Mindmap with a large list: a 2 to 4 s freeze on tab switch and a dense City grouping were open early on; recheck. | You + Claude |
| 2.8 | Enter 20 to 30 real people and note everything that annoys you. Fix those first. | You |

## 3. Decisions that gate release

| Decision | What depends on it |
|---|---|
| **Join the Apple Developer Program** ($99 a year in the US) | TestFlight, App Store, crash reports, OpenAI on the phone |
| **Does OpenAI stay in the first release?** You decided yes (default off) on 2026-11-22. Keeping it adds all of section 4; deferring it removes most of that work. | Release date and effort |

## 4. OpenAI for public use (only if it ships)

| # | Task | Who | Size |
|---|---|---|---|
| 4.1 | Set `APPLE_APP_ID` with the paid Team ID, redeploy, prove App Attest on a real phone. | You + Claude | M |
| 4.2 | Use the `production` App Attest entitlement for release (it says `development`) and check the server accepts it. | Claude | S |
| 4.3 | Sign in with Apple, account deletion (`PLAN.md` 11 B). Not built. | Claude + You | L |
| 4.4 | Backend for accounts and consent records, per-user daily limits (`PLAN.md` 11 A, C, D). Not built. Today's limits are per server instance. | Claude + You | L |
| 4.5 | One real search with your full list: time, cost, and the "could only check X of Y" message. No cap means cost grows with the list. | You + Claude | S |

## 5. Release

| # | Task | Who | Size |
|---|---|---|---|
| 5.1 | Fix the Settings "About" line: voice can leave the phone where on-device recognition isn't supported. | Claude | S |
| 5.2 | App Store privacy answers match the privacy page, consent screen and privacy manifest. | You + Claude | S |
| 5.3 | Layered Liquid Glass app icon; wordmark spacing. | You + Claude | M |
| 5.4 | Check the name "Peepl" is available; listing text, age rating, support link. | You | S |
| 5.5 | Screenshots and preview video; recapture the launch film from the current app. | You + Claude | M |
| 5.6 | TestFlight with friends, fix what they find, watch crash reports. | You + Claude | L |
| 5.7 | Submit for App Review. | You | S |

## Cleanup (any time)

- `PLAN.md` status is dated 2026-11-16 and still mentions Liquid Glass. `CLAUDE.md` says the web story limit is not redeployed (it was, 2026-11-25).
- The web app still sends OpenAI at most 12 people. Fine if the web stays a demo.

## Not planned (decided)

Android, cross-device sync or any cloud copy of people, iOS Contacts import, push notifications.

# Jackpoint — native SwiftUI implementation plan

Updated: 2026-11-15. Scope: `lottosimulator-ios`, preserving its Swift Package, `LottoCore`, `AppModel`, existing local data keys, and read-only results flow. The older `PLAN.md` describes an Expo and backend proposal; this is the working plan for the native app.

## Current baseline

| Area | Present in the SwiftUI app | Gap to close |
| --- | --- | --- |
| Navigation and appearance | Five native tabs, shared screen/card styles, system tab bar safe area, light/dark selection | Device check for tab overlap and Dynamic Type; tune navy, white, electric-blue palette and compact spacing |
| Home and schedules | Next-draw countdowns, three latest results, nine normal game schedules in Philippine time | Today's draw timeline, clearer scheduled-versus-confirmed wording; fix countdown date label to explicitly format in Philippine time |
| Results | Read-only Supabase fetch, local latest-result cache, stale/error/empty/loading states, 30-row per-game history, jackpot and winners when supplied | Explicit official-verification field and provenance, source freshness per result, history paging/filtering, correction handling |
| Lucky Pick | Valid random numbers for all nine games, local save, equal-odds explanation | Optional copy/share and draw tagging |
| Saved | Grouped by game, dated and undated picks, match counts and highlighted balls, local persistence, delete | Group ticket lines together and distinguish preliminary/unverified matches more clearly; review small-screen layout |
| Simulator | Separate screen and locally stored random runs, explicit practice-only text | Limit game choices to those normally scheduled on a selected Philippine day; keep simulated outcomes visually separate from real results |
| Alerts and scanning | Optional local reminders/result alerts, background refresh request, camera/photo OCR plus manual review | Real-device validation; notification delivery remains dependent on iOS background scheduling |
| Brand and store | Blue theme and existing icon asset | App/display name, `jackpoint.` wordmark, tagline, subtitle metadata, notification copy, About copy, simple small-size icon |
| Statistics | Historical rows available from the result service | Historical statistics UI and calculations with nonpredictive language |

## Phase 1 — Identity and UI foundation

1. Apply Jackpoint naming across display name, visible headings, About, camera permission, and notifications. Use the wordmark `jackpoint.` and tagline `Every Draw. One Place.` where they fit; reserve `Lotto Results & Guide` for App Store subtitle metadata.
2. Refine existing `Brand`, `Screen`, cards, and result/pick rows for the navy, white, and electric-blue palette. Keep semantic colors and contrast in dark mode. Replace the current detailed icon with a simpler Jackpoint mark after checking it at small size.
3. Confirm the native tab bar respects safe areas on a device, including the last Saved row, keyboard, dark mode, and large text. Fix any observed overlap in the shared layout.
4. Keep one concise non-affiliation/source disclosure in About and contextual provenance on results. Remove repetitive full disclaimers from each tab without removing required attribution.

**Done when:** All customer-facing naming is Jackpoint; the five existing tabs and saved data still work; no card is covered by the tab bar; result provenance remains visible.

## Phase 2 — Results trust and reliability

1. Extend the draw/source contract to carry source identity, retrieval time, and a verification status independent of `source_status`. `preliminary` and third-party publication must never be displayed as officially verified. A verified label requires an actual PCSO reconciliation process, not a non-pending feed flag.
2. Show result-specific source, update time, and stale/offline state. Preserve cached results on partial failures and label their age. Handle corrections without silently presenting an old match as current.
3. Make history loading and pagination explicit and cover missing, malformed, provisional, duplicate, and corrected results in `LottoCore` tests.

**Dependency:** Agree on the backend's verification and provenance fields before changing the app's API model. Until then, display third-party results as unverified.

## Phase 3 — Core companion flows

1. Add today's draw timeline to Home using `DrawSchedule` and Philippine time; distinguish normal schedule from confirmed draw status.
2. Group Saved rows by ticket/draw within each game, while keeping undated Lucky Picks readable. Show matching as informational, with preliminary results called out.
3. Add a selected Philippine day to the simulator and offer only games scheduled for that day. Keep simulation history and numbers clearly labeled as simulated.
4. Add copy/share and optional draw date to Lucky Pick if they improve the flow without changing existing saved-pick decoding.

**Done when:** Existing saved picks decode, dated lines compare only with their intended draw, and simulated results cannot be mistaken for published ones.

## Phase 4 — History and optional features

1. Add historical statistics from fetched result data with sample size and date range. State that past results do not predict future draws.
2. Validate existing on-device scanning and local notifications on a real iPhone before expanding them. Keep manual entry available if scanning is unsupported or inaccurate.
3. Consider remote push or richer scanning only after the data contract, privacy needs, and actual user demand are clear. No wager, payment, or ticket-purchase flow.

## Change boundaries and verification

- Make targeted edits in the current architecture. Preserve `picks.v1`, `latest.v2`, `ticketDraws.v1`, and `sim.v1` data or provide an explicit migration before changing them.
- A backend replacement, app rewrite, or persistence migration is a major change requiring review of a concrete design and explicit approval first.
- Run `scripts/test-core.sh` and `scripts/xbuild.sh` when WSL/xtool access is available; then check tab safe areas, dark mode, Dynamic Type, scanning, and notification behavior on device. On this inspection, WSL returned `Wsl/E_ACCESSDENIED`, so the current build and tests could not be rerun.
- The repository currently has no commits; treat the present files as the baseline and record changes carefully.

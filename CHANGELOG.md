# Changelog

## Game Detail, Settings, Favorites, Lockable Picks & Visual Ball Picker — 2026-12-18

### Added
- **Game Detail screen (`GuideViews.swift`):** Tapping any game in **Home**, **Draws**, or **Results** opens `GameDetailView` with a favorite star toggle, live next-draw countdown, latest result card, quick Lucky Pick generator, and 30-draw history.
- **Settings & Appearance (`SettingsView.swift`):** Accessible from the Home toolbar; adds System / Light / Dark theme picker (`@AppStorage("appearance")`), favorite game pinning, notification toggle, and JSON backup export (`ShareLink` + Copy).
- **Favorite games (`AppModel.swift`):** Starred games persist locally and pin to the top of Home, Draws, Results, and Saved.
- **Copy & Share (`Draw.swift`, `Game.swift`, `GuideViews.swift`, `PickViews.swift`):** One-tap Copy and native `ShareLink` on every `DrawResultCard` and `LuckyPickView`.
- **Lucky Pick upgrades (`Game.swift`, `PickViews.swift`):** Tap any ball to lock/unlock favorite numbers across regenerations (`Game.luckyPick(locked:)`), plus a **Track for next draw** toggle to attach the upcoming draw date/time for result alerts.
- **Grouped multi-line tickets (`SavedPick.swift`, `PickViews.swift`):** Scanned or typed tickets sharing a `ticket: UUID` now group cleanly together in **Saved** with swipe-to-delete for the whole ticket.
- **Interactive Ball Picker (`TicketViews.swift`):** Added `BallPickerSheet` so users can tap a visual number grid (pool or ordered digit games) when reviewing or entering ticket lines.
- **Tests (`CoreTests.swift`):** Added unit tests for locked Lucky Picks, `Draw.shareText`, and `SavedPick.groupedByTicket` (34/34 tests passing).

## UI Polish, Today-first Home & Showcase README — 2026-12-13

### Changed
- **Visual design polish (`Theme.swift`):** Tactile subtle lighting gradient on lottery number balls, continuous 20 pt rounded cards with crisp hairline borders, shared `GroupedCard` container, and reusable `StatusPill` badges.
- **Today-first Home (`GuideViews.swift`):** PHT date header with game count, gradient **Next draw today** hero card with live countdown, grouped **Today's draws** list with status pills and compact jackpots, and compact **Today's / Latest results**.
- **Draws & Results (`GuideViews.swift`):** Grouped **Drawing today** / **Other days** schedule rows with countdown pills, metadata pill layout (`ViewThatFits`) on result cards, inline `History` + game picker header, and grouped history rows.
- **Lucky Pick, Saved & Tickets (`PickViews.swift`, `TicketViews.swift`):** Cleaner Lucky Pick card with format pill and Draw Simulator entry card, haptic feedback on simulated draws, consistent `StatusPill` badges, descriptive ticket-entry rows, and higher-contrast camera scan controls.
- **Showcase README (`README.md`):** Rewritten to reflect the current SwiftUI / Supabase / on-device OCR architecture, supported PCSO games, app structure, and xtool workflow.
- **Build script (`scripts/xbuild.sh`):** Uses `xtool dev build` for fast, clean compile-only runs.

## Tickets, matching and result alerts — 2026-11-15

### Added
- **Add ticket** (Saved → +): scan with the camera (VisionKit), choose a photo or screenshot, or type the lines in.
  Text is read on the phone with Vision. The picture is not saved or uploaded.
- **Review before saving:** game, draw date (Philippine time), draw time for 2D and 3D, and editable lines,
  each marked valid or invalid. Save is blocked until every line is valid. The recognized text is shown for reference.
- `TicketParser` (LottoCore): finds the game, the draw date (a "DRAW" row wins over the purchase date) and the
  number lines. It skips dates, times and prices, and keeps leading zeros and order for digit games.
- `SavedPick` moved to LottoCore with optional `drawDate`, `drawTime`, `ticket` and `source` fields.
  Picks saved before this update decode unchanged (tested). If saved picks ever fail to decode, the raw
  data is copied to `picks.v1.unreadable` instead of being lost.
- **Matching against the right draw:** dated tickets compare only with their own draw. Picks without a date
  compare with the latest draw, as before. Matched balls are green. The status is one of: "Draw on …",
  "Waiting for the result to be published" (not shown as a loss), "n of 6 match", or "preliminary".
- Results for older ticket draws are fetched by day (`draw_date=eq.`) and cached.
- Saved is grouped by game and shows a count for each game.
- **Result alerts** (Saved → Result alerts, optional): a local reminder is scheduled for 30 min after each
  ticket's draw, which is always delivered on time. A second alert with the numbers and your best match
  count is sent when a refresh finds the result. Background refresh (`BGAppRefreshTask`) asks to run
  20 min after the draw, but iOS decides when it actually runs. No server and no push notifications.
- Info.plist: camera usage text, `fetch` background mode, and the task identifier.

### Verified
- `scripts/test-core.sh`: 31/31 pass (parser, saved-pick migration, matching by draw date and time).
- `scripts/xbuild.sh`: Build complete, no warnings.
- **Not verified on a device:** camera scanning, text recognition on a real ticket, notifications, background refresh.

## Phase 0 + 1 — 2026-11-15 (LOTTO_APP_POLISH_PLAN.md)

### Phase 0: baseline and fixtures
- Baseline before changes: 13 LottoCore tests passing in WSL (`scripts/test-core.sh`).
- `Game.isValid(_:)`: count, range, and distinctness for pool games; repeats allowed for digit games.
- `ResultsAPI.decode` no longer fails the whole reply on one bad row. Rows that don't decode, have an
  unknown game, or break their game's rules are dropped. Duplicate draws keep the most recently retrieved row.
- `FeedFixtureTests`: no data, normal, date gap, duplicate, changed jackpot, provisional, malformed rows,
  and rule validation. 21 tests now pass.

### Phase 1: foundational UX
- Shared `Screen` layout for Home, Draws, Lucky Pick, Results: 20 pt gutter, 16 pt card spacing,
  compact large title (`.inlineLarge`, less top whitespace), and system safe area instead of a spacer.
- Native tab bar now minimizes while scrolling down (`tabBarMinimizeBehavior(.onScrollDown)`).
- Results refresh fetches all nine games in parallel, so the worst-case wait is one 15 s timeout instead of
  nine. A game that fails keeps its cached row and the screen is marked stale. No cached data is dropped.
- Loading, error, and empty states: first-load spinner, "Results unavailable" with Try again, Try again on
  the stale banner, and loading, empty, and retry states for Results history.
- Number balls scale with Dynamic Type and wrap to rows of three when a row doesn't fit.
- Lucky Pick buttons stack at large text sizes and use the large control size (44 pt or larger).
- `Brand.accent` is a blue that is lightened in dark mode, used for tint and countdown text. Ball colors are unchanged.
- VoiceOver: each result card is read as one element, and countdowns are marked as updating frequently.

### Verified
- `scripts/test-core.sh` (WSL, Linux): 21/21 pass.
- `scripts/xbuild.sh` (xtool iOS cross-compile): Build complete, no warnings.
- **Not verified on a device yet:** tab bar overlap, Dynamic Type at accessibility sizes, dark mode, VoiceOver.

<p align="center">
  <img src="AppIcon.png" alt="Lotto Guide App Icon" width="112" height="112" />
</p>

<h1 align="center">Lotto Guide for iOS</h1>

<p align="center">
  A clean, native SwiftUI companion app for Philippine (PCSO) lottery draws —<br />
  today's schedules, near-live results, on-device ticket OCR, and offline-first saved picks.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white" alt="Swift 6.0" />
  <img src="https://img.shields.io/badge/UI-SwiftUI-0A84FF?logo=apple&logoColor=white" alt="SwiftUI" />
  <img src="https://img.shields.io/badge/Dependencies-0-1A8C45" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Built%20with-xtool-111827" alt="Built with xtool" />
</p>

---

## Highlights

- **Today-first Home & Game Detail hubs** — Shows today's Philippine Time (PHT) date, a live countdown hero card, every game drawing today with status pills and jackpots, favorite game pinning, and tappable per-game detail screens with 30-draw history.
- **Near-live results & sharing** — Fetches all 9 PCSO games in parallel from a read-only Supabase feed, caches the last good snapshot for offline viewing, flags early unconfirmed digit draws as **Preliminary**, and supports one-tap **Copy** and native **ShareLink**.
- **On-device ticket scanner & visual Ball Picker** — Scan printed tickets with the live camera (`VisionKit`), pick a photo/screenshot (`PhotosUI` + `Vision`), or tap numbers in an interactive ball grid (`BallPickerSheet`). All OCR runs locally on the iPhone; photos are never saved or uploaded.
- **Automatic ticket checking & grouped tickets** — Saved picks and multi-line tickets group together automatically, highlight matching balls in green when results publish, and support optional local notifications (`UserNotifications`), `BGAppRefreshTask` checks, and JSON backup export.
- **Lucky Pick with number locking & Draw Simulator** — Cryptographically random number generator (`SystemRandomNumberGenerator`) where you can tap balls to lock favorite numbers, save directly for the next draw, copy/share picks, and practice in the local Draw Simulator.
- **Theme settings & zero bloat** — System/Light/Dark appearance switcher, favorite game pinning, no accounts, no money, no ads, no analytics, and **zero third-party Swift packages**.

---

## App Structure

| Tab | What it does |
| --- | --- |
| **Home** | Next draw countdown, all lotto draws available today with status pills, and today's/latest results. |
| **Draws** | Games grouped into **Drawing today** and **Other days**, with PHT schedules and live countdowns. |
| **Lucky Pick** | Game-aware random number generator, one-tap save, and the local **Draw Simulator**. |
| **Results** | Latest draw cards with jackpot/winner pills, plus a 30-draw history browser per game. |
| **Saved** | Camera/photo/manual ticket entry, automatic match highlighting, and result alert controls. |

---

## Supported Games

| Game | Format | Normal Schedule (PHT) |
| --- | --- | --- |
| **Ultra Lotto 6/58** | 6 distinct (1–58) | Tue, Fri, Sun · 9 PM |
| **Grand Lotto 6/55** | 6 distinct (1–55) | Mon, Wed, Sat · 9 PM |
| **Super Lotto 6/49** | 6 distinct (1–49) | Tue, Thu, Sun · 9 PM |
| **Mega Lotto 6/45** | 6 distinct (1–45) | Mon, Wed, Fri · 9 PM |
| **Lotto 6/42** | 6 distinct (1–42) | Tue, Thu, Sat · 9 PM |
| **6D Lotto** | 6 digits (0–9, ordered) | Tue, Thu, Sat · 9 PM |
| **4D Lotto** | 4 digits (0–9, ordered) | Mon, Wed, Fri · 9 PM |
| **3D Lotto (Swertres)** | 3 digits (0–9, ordered) | Daily · 2 PM, 5 PM, 9 PM |
| **2D Lotto (EZ2)** | 2 numbers (1–31, ordered) | Daily · 2 PM, 5 PM, 9 PM |

---

## Architecture & Tech Stack

Built as a two-target Swift Package Manager project with **zero external dependencies**:

```text
Package.swift
├── Sources/LottoCore/       # Foundation-only core (compiles & tests on Linux/WSL)
│   ├── Game.swift           # Game definitions, validation, lucky pick, match logic
│   ├── DrawSchedule.swift   # Asia/Manila schedules, today's games, countdown formatting
│   ├── Draw.swift           # Codable draw models & read-only Supabase PostgREST client
│   ├── SavedPick.swift      # Saved pick/ticket status matching & persistence models
│   ├── TicketParser.swift   # Heuristic OCR text parser for PCSO ticket layouts
│   └── PesoText.swift       # Whole and compact Philippine peso formatting
├── Sources/LottoSim/        # Native SwiftUI iOS app
│   ├── LottoSimApp.swift    # Entry point, 5-tab navigation, BGAppRefreshTask hook
│   ├── AppModel.swift       # @Observable @MainActor state, parallel refresh, alerts
│   ├── GuideViews.swift     # Home, Draws, Results, GameDetailView, About screens
│   ├── SettingsView.swift   # Theme appearance, favorite games, alerts, JSON backup export
│   ├── PickViews.swift      # Lockable Lucky Pick, grouped Saved tickets, Draw Simulator
│   ├── TicketViews.swift    # VisionKit camera scan, Vision OCR, review form & BallPickerSheet
│   └── Theme.swift          # Accessible brand palette, tactile balls, grouped cards
├── Tests/LottoCoreTests/    # 34 Swift Testing tests covering rules, schedules, OCR & API
└── scripts/                 # WSL build, test, and device install helpers
```

### Apple Frameworks
- `SwiftUI` & `Observation` (`@Observable`, `TimelineView`, `.sensoryFeedback`, `.tabBarMinimizeBehavior`)
- `Vision`, `VisionKit` (`DataScannerViewController`), and `PhotosUI` (`PhotosPicker`)
- `BackgroundTasks` (`BGAppRefreshTaskRequest`) & `UserNotifications`
- `Swift Testing` (`@Suite`, `@Test`, `#expect`)

---

## Development & Testing

This project is developed and built on Windows/WSL Ubuntu using [xtool](https://github.com/xtool-org/xtool) and Swift 6.

### Run unit tests (Linux / WSL)
`LottoCore` has no UIKit/SwiftUI dependency and runs natively on Linux:

```bash
./scripts/test-core.sh
# or directly:
LOTTOCORE_ONLY=1 swift test
```

### Build & install to an iPhone (`xtool`)

```bash
./scripts/xbuild.sh            # Compile iOS app bundle
./scripts/xbuild.sh --install  # Build and install to a connected iPhone
./scripts/reinstall.sh         # Reinstall the already-built xtool/LottoSim.app
```

---

## Disclaimer

Lotto Guide is an independent companion app. It is **not affiliated with or endorsed by PCSO**, does not sell tickets or accept bets, and does not predict winning numbers. Draw results are sourced from a third-party near-live feed ([Lotto Tayo](https://lottotayo.ph)); official PCSO announcements always prevail.

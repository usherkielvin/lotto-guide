# Lotto Simulator for iOS

A native SwiftUI version of the Lotto Simulator player app, built on Windows with WSL and
[xtool](https://github.com/xtool-org/xtool). It talks to the same Spring Boot backend as the Expo app
(`../lottosimulator-backend`, port 8099).

## Features

| Tab | What it does |
|---|---|
| Sign in | Sign in, create an account, or use the demo account. Set the server address here. |
| Play | Jackpot carousel, a live countdown to the next draw, a number board, Lucky Pick, a stake stepper, and Place bet. Bets are accepted 7:00 AM to 9:00 PM Philippine time, the same window the server enforces. |
| Tickets | Active tickets with a countdown to their draw, and settled history. Matched numbers are green. Claim your winnings here. |
| Results | The latest official draw for each game, with all past draws and winner counts. |
| Profile | Stats, lucky numbers, deposit and withdraw (₱50 minimum), transaction history, payout rates, light/dark appearance, server address, and sign out. |

The admin panel, edit profile, change password and Face ID are not in this version.

## Layout

```
Package.swift          LottoCore (Foundation only) + LottoSim (SwiftUI app)
xtool.yml              bundle ID and Info.plist path for xtool
Info.plist             display name, local network permission, HTTP allowed for the LAN backend
Sources/LottoCore/     API models, game rules and payouts, draw schedule, peso text, request building
Sources/LottoSim/      SwiftUI screens and AppModel (session, server, balance, networking)
Tests/LottoCoreTests/  Swift Testing tests for LottoCore, which run on Linux
scripts/               xbuild.sh (xtool build/install) and test-core.sh (Linux tests)
```

The game rules in `LottoCore` mirror the backend's `BetService`: how many numbers each game takes, the number
range, the minimum stake and the payout multipliers. The tests check them against the seeded games.

## Build and run

From WSL Ubuntu, in this folder:

```bash
scripts/test-core.sh          # LottoCore tests on Linux
scripts/xbuild.sh             # compile with xtool; "Build complete!" means success
scripts/xbuild.sh --install   # build and install on a connected iPhone (needs the Windows USB relay)
```

This uses the same xtool setup, Apple ID and USB relay as the ASHCOL app (`D:\ASHCOLDEV\IOS`).

## Connecting to the backend

1. Start MySQL and the backend: `cd ../lottosimulator-backend && mvnw spring-boot:run`.
2. Put the phone and the PC on the same network.
3. In the app, tap **Server** on the sign-in screen (or in Profile). Enter the PC's IP address and port 8099,
   then tap **Test connection**.

The default address is `192.168.137.1:8099`. That is the PC when the phone is on the Windows mobile hotspot, and
it is the same default the Expo app uses. The first time the app connects, iOS asks for local network access.
Allow it.

The seeded accounts are `admin` and `demo-player`, both with the password `password`. You can also tap
**Try the demo account**.

# Go

Bare-minimum iPhone app for playing Go. Rules and the embedded KataGo engine run completely offline on the device. No server, no network, no OGS connection.

## What it does

- Choose Against AI or Two players
- Against AI, choose any KataGo strength mode on the setup menu:
  - **Human rank** (dropdown): `20k` through `9d` (`rank_20k` .. `rank_9d`)
  - **Pre-AlphaZero rank** (dropdown): `20k` through `9d` (`preaz_20k` .. `preaz_9d`)
  - **Pro year** (dropdown): `1800` through `2023` (`proyear_1800` .. `proyear_2023`)
  - **Visits & randomness**: full engine sliders for **Visits** (`1`–`200`), **Move randomness** (`0%`–`100%`), and **Time limit** (`0.5s`–`10.0s`), plus optional quick-fill buttons (`12k`, `8k`, `4k`, `1d`)
- The menu remembers the last mode, strength choice, and board size on the device
- Choose 9x9 or 19x19
- Against AI, you play Black
- Two players take turns on the same phone, Black first
- Legal moves, captures, positional superko, suicide illegal, pass
- Game ends when both pass, or if KataGo resigns
- Area scoring with 7.5 komi. Capture dead stones before both players pass.

## Requirements

- macOS with Xcode (iOS 17+ deployment target)
- No Homebrew, CocoaPods, SwiftPM downloads, or paid Apple Developer membership needed — KataGo v1.19.0 (Eigen CPU backend), Eigen 3.4.0 headers, and both neural networks are bundled in this repo

## Build and run in the Simulator

```bash
cd /path/to/this/repo
xcodebuild -project GoBeginner.xcodeproj -scheme GoBeginner -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 16' -derivedDataPath build CODE_SIGNING_ALLOWED=NO
```

If that simulator name is missing, list devices:

```bash
xcrun simctl list devices available
```

Then boot a simulator, install, and launch:

```bash
xcrun simctl boot <UDID>
xcrun simctl install <UDID> build/Build/Products/Debug-iphonesimulator/GoBeginner.app
xcrun simctl launch <UDID> local.liams.go.beginner
```

## Build and install on an iPhone (e.g. iPhone 14)

1. Open `GoBeginner.xcodeproj` in Xcode on a Mac.
2. Select the `GoBeginner` target -> **Signing & Capabilities** -> pick your Apple ID / Personal Team (free Apple account works; change Bundle Identifier if `local.liams.go.beginner` is taken on your team).
3. Connect the iPhone over USB (with Developer Mode enabled in iOS Settings -> Privacy & Security -> Developer Mode), choose the iPhone as the run destination, and press **Run**.
4. On first install with a free Personal Team, trust the developer certificate on the iPhone under **Settings -> General -> VPN & Device Management**.

## Tests on the Mac

```bash
./Tools/run-tests.sh
```

## Offline engine & bundled models

The app does not use the network. Both the Go rules and KataGo run locally on the phone:

- **Engine**: Upstream KataGo v1.19.0 compiled into the `KataGoEngine` static library target using the Eigen CPU backend (`USE_EIGEN_BACKEND=1`, `-O3`, ARM64 NEON SIMD on iPhone, 2 search threads tuned for iPhone 14's 2 performance cores).
- **Main model**: `GoBeginner/Resources/kata1-b6c96-s175395328-d26788732.txt.gz` (~4.8 MB, 6-block / 96-channel convnet, ~1M params). Powers **Visits & randomness** play and handles fast MCTS visits + pass/resign judgment in human-style modes.
- **Human SL model**: `GoBeginner/Resources/b18c384nbt-humanv0.bin.gz` (~94.5 MiB / 99.1 MB, official KataGo v1.15.0 Human SL network — the only official model supporting `rank_`, `preaz_`, and `proyear_`). Loaded lazily only when a human-style mode is chosen and kept to 1 root evaluation per move so 9x9 and 19x19 stay responsive on an iPhone 14 (6 GB RAM). Released automatically when switching back to **Visits & randomness**.
- **Rules sync**: KataGo runs with Chinese area scoring, positional superko, illegal suicide, `friendlyPassOk = false` (captures dead stones before passing), and 7.5 komi.

## Opponents

- **Human rank (`rank_20k` .. `rank_9d`)** and **Pre-AlphaZero rank (`preaz_20k` .. `preaz_9d`)**: Uses `b18c384nbt-humanv0` for human-like move selection with `b6c96` search for pass/resign (`24` visits for `20k`–`8d`; `80` visits with `humanSLChosenMovePiklLambda = 0.08` for `9d`).
- **Pro year (`proyear_1800` .. `proyear_2023`)**: Uses `b18c384nbt-humanv0` blended with `80`-playout `b6c96` search (`humanSLChosenMovePiklLambda = 0.08`) to imitate historical and modern professional styles while keeping tactical strength.
- **Visits & randomness**: Uses the fast `b6c96` model directly with user-chosen **Visits** (`1`–`200`), **Move randomness** (`0%`–`100%`, smoothly scaling KataGo's `rootPolicyTemperature`, `chosenMoveTemperature`, `wideRootNoise`, and LCB), and **Time limit** (`0.5s`–`10.0s`). Optional `12k`, `8k`, `4k`, `1d` buttons fill convenient starting points without restricting the sliders.

Two players share one phone. Black moves first. Each tap or Pass belongs to the side whose turn it is. There is no AI move in that mode.

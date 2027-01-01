# Go

Bare-minimum iPhone app for playing Go. Rules and the embedded KataGo engine run completely offline on the device. No server, no network, no OGS connection.

## What it does

- Choose Against AI or Two players
- Against AI, choose `12k`, `8k`, `4k`, or `1d` (all powered by KataGo)
- The menu remembers the last mode, difficulty, and board size on the device. A saved `25k`, `20k`, or `15k` falls back to `12k`
- Choose 9x9 or 19x19
- Against AI, you play Black
- Two players take turns on the same phone, Black first
- Legal moves, captures, positional superko, suicide illegal, pass
- Game ends when both pass, or if KataGo resigns
- Area scoring with 7.5 komi. Capture dead stones before both players pass.

## Requirements

- macOS with Xcode (iOS 17+ deployment target)
- No Homebrew, CocoaPods, SwiftPM downloads, or paid Apple Developer membership needed — KataGo v1.19.0 (Eigen CPU backend), Eigen 3.4.0 headers, and the neural network model are bundled in this repo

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

## Offline engine & model

The app does not use the network. Both the Go rules and KataGo run locally on the phone:

- **Engine**: Upstream KataGo v1.19.0 compiled into the `KataGoEngine` static library target using the Eigen CPU backend (`USE_EIGEN_BACKEND=1`, `-O3`, ARM64 NEON SIMD on iPhone, 2 search threads tuned for iPhone 14's 2 performance cores).
- **Bundled model**: `GoBeginner/Resources/kata1-b6c96-s175395328-d26788732.txt.gz` (~4.8 MB, 6-block / 96-channel KataGo convnet, ~1M parameters). Keeps app size small, RAM usage low, and replies fast on both 9x9 and 19x19.
- **Rules sync**: KataGo runs with Chinese area scoring, positional superko, illegal suicide, `friendlyPassOk = false` (captures dead stones before passing), and 7.5 komi.

## Opponents (KataGo skill levels)

All four menu ranks run the bundled KataGo model locally and differ in KataGo search depth and policy/move-selection temperature:

- **`12k`**: `maxVisits = 1` (single neural-net policy evaluation), `rootPolicyTemperature = 1.50` (`1.60` early), `chosenMoveTemperature = 0.95` (`1.10` early), LCB off. Plays plausible Go moves with kyu-style inaccuracies and no tree search.
- **`8k`**: `maxVisits = 1`, `rootPolicyTemperature = 1.25` (`1.35` early), `chosenMoveTemperature = 0.70` (`0.85` early), LCB off. Tighter neural-net policy sampling than `12k`.
- **`4k`**: `maxVisits = 8`, `rootPolicyTemperature = 1.15` (`1.20` early), `wideRootNoise = 0.05`, `chosenMoveTemperature = 0.45` (`0.65` early), LCB off. Shallow MCTS reading with moderate move diversity.
- **`1d`**: `maxVisits = 48` (capped at `maxTime = 2.0s`), `rootPolicyTemperature = 1.0`, `wideRootNoise = 0.0`, `chosenMoveTemperature = 0.10` (`0.25` early), `chosenMoveSubtract = 0.5`, `chosenMovePrune = 1.0`, LCB enabled. Crisp tactical KataGo MCTS search.

These ranks are approximate calibrations (verified monotonically `12k < 8k < 4k < 1d` in self-play matches) rather than formal human-rated ranks.

Two players share one phone. Black moves first. Each tap or Pass belongs to the side whose turn it is. There is no AI move in that mode.

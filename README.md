# Go

Bare-minimum iPhone app for playing Go. Rules and AI run on the device. No server, no network, no OGS connection.

## What it does

- Choose Against AI or Two players
- Against AI, choose 12k, 8k, 4k, or 1d
- The menu remembers the last mode, difficulty, and board size on the device. A saved 25k, 20k, or 15k falls back to 12k
- Choose 9x9 or 19x19
- Against AI, you play Black
- Two players take turns on the same phone, Black first
- Legal moves, captures, simple ko, suicide illegal, pass
- Game ends when both pass, or if the AI resigns
- Area scoring with 7.5 komi. Capture dead stones before both players pass.

## Requirements

- macOS with Xcode
- iOS Simulator (no paid Apple Developer membership needed)

## Build and run in the Simulator

```bash
cd /path/to/this/repo
xcodebuild -project GoBeginner.xcodeproj -scheme GoBeginner -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 27.2' -derivedDataPath build CODE_SIGNING_ALLOWED=NO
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

Or open `GoBeginner.xcodeproj` in Xcode, pick an iPhone simulator, and press Run.

## Rules tests on the Mac

```bash
swiftc -parse-as-library \
  GoBeginner/Engine/*.swift \
  GoBeginner/AI/*.swift \
  Tools/RulesTests.swift \
  -o /tmp/go-rules-tests
/tmp/go-rules-tests
```

## Offline

The app does not use the network. The Go rules and the opponent both run locally.

## Opponents

All levels run on the device.

These ranks are estimates. The levels have not been rated against human players.

- 12k is the easiest level. It takes captures and saves groups in atari, then checks whether the opponent can capture on the reply.
- 8k, 4k, and 1d try candidate moves, play short games from each one with the 12k player, and keep the move with the best average result. Higher ranks try more candidates or more sample games. These ranks are provisional.

Two players share one phone. Black moves first. Each tap or Pass belongs to the side whose turn it is. There is no AI move in that mode.

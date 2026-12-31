# Go vs amybot-beginner

Bare-minimum iPhone app for playing Go against a local 25k-style opponent. Rules and AI run on the device. No server, no network, no OGS connection.

## What it does

- Choose 9x9 or 19x19
- Play Black against `amybot-beginner` (25k)
- Legal moves, captures, simple ko, suicide illegal, pass
- Game ends when both pass, or if the AI resigns
- Area scoring with 7.5 komi. Capture dead stones before both players pass.

Only one AI level is included. `OpponentLevel` is the place to add more later.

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

## The opponent

OGS `amybot-beginner` is a closed TensorFlow bot by siimphh. Its profile says it plays beginner games, around 28 kyu on a good day. OGS displays 25k because that is the lowest shown rank. The author has said the bot is calibrated by reading depth, and that `amybot-beginner` also injects noise into its evaluations. Public comments describe missed atari, weak life and death, lost groups, and fairly aggressive resignation. There is no public source for the original engine.

This app does not copy that network. The local opponent is a weak heuristic player meant to feel like that beginner level: shallow tactics, noisy move choice, sometimes missed saves and captures, and resignation when a crude count looks lost. More levels can be added through `OpponentLevel`.

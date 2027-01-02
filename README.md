# Go

A minimal, fully offline Go app for iPhone, Android, and the browser, powered by [KataGo](https://github.com/lightvector/KataGo). No account, online service, or internet connection required.

## Features

- **Boards:** 9x9 and 19x19
- **Modes:** Play Black against KataGo, or two players sharing the device
- **AI strength options:**
  - **Human rank:** `20k` through `9d`
  - **Pre-AlphaZero rank:** `20k` through `9d`
  - **Pro year:** `1800` through `2023`
  - **Visits & randomness:** Adjust visits (`1`–`200`), move randomness (`0%`–`100%`), and time limit (`0.5s`–`10.0s`), with quick presets (`12k`, `8k`, `4k`, `1d`)
- **Rules:** Chinese area scoring with 7.5 komi, captures, positional superko, no suicide, pass/resign (capture dead stones before both players pass)
- **Menu memory:** Remembers your last mode, strength, and board size
- **Game memory:** Saves the game in progress after every move so it survives closing the app or restarting the device; leaving for the menu discards it

## Bundled Engine & Models

Everything needed to play offline is included in this repo:

- **Engine:** KataGo v1.19.0 (Eigen CPU backend)
- **Main model:** `kata1-b6c96-s175395328-d26788732.txt.gz` (~4.8 MB) — used for custom search and fast pass/resign search
- **Human model:** `b18c384nbt-humanv0.bin.gz` (~94.5 MB) — loaded on demand for human rank, pre-AlphaZero, and pro year styles

## Android

The Android app is in `android/`. It is written in Kotlin and Jetpack Compose, and needs Android 8.0 or later on a 64-bit device. It compiles the same KataGo sources and C bridge as the iOS app and packages the same model files.

You need JDK 17 or later and the Android SDK. Gradle downloads any missing SDK packages once their licenses are accepted. Point it at your SDK with `ANDROID_HOME` or with `sdk.dir` in `android/local.properties`, then:

```sh
cd android
./gradlew assembleRelease           # app/build/outputs/apk/release/app-release.apk
./gradlew testDebugUnitTest         # rules, game session and menu tests
./gradlew connectedDebugAndroidTest # KataGo tests on a connected device or emulator
```

The `Build APK` workflow signs its APKs with the release key held in the repository secrets `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`, so each one can be installed as an update to the last. Local builds use your debug key unless `ANDROID_KEYSTORE` (the path to the release keystore) and `ANDROID_KEYSTORE_PASSWORD` are set. Android won't install a build signed with one key over a build signed with another.

## Web

The web app is in `web/`. It is plain HTML, CSS and JavaScript with no npm dependencies. KataGo is compiled to WebAssembly from the same sources and C bridge as the other apps, so it runs entirely in the browser.

You need Node.js, CMake, Ninja and [Emscripten](https://emscripten.org/docs/getting_started/downloads.html). Then:

```sh
cd web
npm run build # compiles KataGo; only needed once, or after the engine changes
npm start     # http://localhost:8000
npm test      # rules, game session, storage, server and KataGo tests
```

Set `PORT` to use another port. The server only accepts connections from your own computer. Opening `index.html` directly won't work, because the engine's threads need headers that the server sends.

# Go

A minimal, fully offline iPhone Go app powered by [KataGo](https://github.com/lightvector/KataGo). No account, server, or internet connection required.

## Features

- **Boards:** 9x9 and 19x19
- **Modes:** Play Black against KataGo, or two players sharing the phone
- **AI strength options:**
  - **Human rank:** `20k` through `9d`
  - **Pre-AlphaZero rank:** `20k` through `9d`
  - **Pro year:** `1800` through `2023`
  - **Visits & randomness:** Adjust visits (`1`–`200`), move randomness (`0%`–`100%`), and time limit (`0.5s`–`10.0s`), with quick presets (`12k`, `8k`, `4k`, `1d`)
- **Rules:** Chinese area scoring with 7.5 komi, captures, positional superko, no suicide, pass/resign (capture dead stones before both players pass)
- **Menu memory:** Remembers your last mode, strength, and board size

## Bundled Engine & Models

Everything needed to play offline is included in this repo:

- **Engine:** KataGo v1.19.0 (Eigen CPU backend)
- **Main model:** `kata1-b6c96-s175395328-d26788732.txt.gz` (~4.8 MB) — used for custom search and fast pass/resign search
- **Human model:** `b18c384nbt-humanv0.bin.gz` (~94.5 MB) — loaded on demand for human rank, pre-AlphaZero, and pro year styles

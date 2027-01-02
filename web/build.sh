#!/usr/bin/env bash
set -euo pipefail

# Compile KataGo to WebAssembly in web/engine. Needs Emscripten, CMake and Ninja.

cd "$(dirname "$0")"
emcmake cmake -S native -B build -G Ninja
cmake --build build --target engine

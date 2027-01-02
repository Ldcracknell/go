#!/usr/bin/env bash
set -euo pipefail

# Build and run the Swift rules + KataGo opponent tests on macOS.
# Usage: ./Tools/run-tests.sh

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${TMPDIR:-/tmp}/go-beginner-tests"
mkdir -p "$BUILD_DIR/obj"

echo "Compiling KataGoEngine (Eigen CPU, -O3)..."
OBJS=()
while IFS= read -r src; do
  base="$(basename "$src" .cpp)"
  obj="$BUILD_DIR/obj/${base}.o"
  if [[ ! -f "$obj" || "$src" -nt "$obj" ]]; then
    clang++ -std=gnu++17 -O3 -DNDEBUG=1 -DUSE_EIGEN_BACKEND=1 -DNO_GIT_REVISION=1 -DNO_LIBZIP=1 \
      -Wno-unknown-warning-option -Wno-deprecated-literal-operator -Wno-cast-align -Wno-shorten-64-to-32 \
      -I"$ROOT/ThirdParty/katago" \
      -I"$ROOT/ThirdParty/katago/external" \
      -I"$ROOT/ThirdParty/katago/external/filesystem-1.5.8/include" \
      -I"$ROOT/ThirdParty/katago/external/nlohmann_json" \
      -I"$ROOT/ThirdParty/eigen" \
      -I"$ROOT/ThirdParty/katago-bridge" \
      -c "$src" -o "$obj"
  fi
  OBJS+=("$obj")
done < <(find "$ROOT/ThirdParty/katago" "$ROOT/ThirdParty/katago-bridge" -name '*.cpp' | sort)

ar rcs "$BUILD_DIR/libKataGoEngine.a" "${OBJS[@]}"

echo "Compiling and running Tools/RulesTests.swift..."
swiftc -parse-as-library \
  -import-objc-header "$ROOT/GoBeginner/GoBeginner-Bridging-Header.h" \
  -I "$ROOT/ThirdParty/katago-bridge" \
  "$ROOT/GoBeginner/Engine/"*.swift \
  "$ROOT/GoBeginner/AI/"*.swift \
  "$ROOT/GoBeginner/GameMemory.swift" \
  "$ROOT/GoBeginner/GameSession.swift" \
  "$ROOT/Tools/RulesTests.swift" \
  "$BUILD_DIR/libKataGoEngine.a" \
  -Xlinker -lz -Xlinker -lc++ \
  -o "$BUILD_DIR/go-rules-tests"

cd "$ROOT"
"$BUILD_DIR/go-rules-tests"

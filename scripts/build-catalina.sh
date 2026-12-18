#!/bin/bash
# Build DeskBar with swiftc directly, without SwiftPM.
#
# Why: with only the Command Line Tools installed (no full Xcode), SwiftPM 5.3
# aborts with `xcrun: error: unable to find utility "xctest"` before compiling
# anything. Calling the compiler directly needs nothing beyond the CLT.
#
# Output: .build/release/DeskBar, the same path scripts/package.sh expects.
#
# Usage:  bash scripts/build-catalina.sh          (optimized release build)
#         bash scripts/build-catalina.sh debug    (faster compile, for fixing errors)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

MODE="${1:-release}"
OUT_DIR=".build/release"
mkdir -p "$OUT_DIR"

SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
ARCH="$(uname -m)"

if [[ "$MODE" == "debug" ]]; then
  OPT_FLAGS=(-Onone -g)
else
  OPT_FLAGS=(-O -whole-module-optimization)
fi

# Collect sources without relying on bash 4 globstar (macOS ships bash 3.2).
SOURCES=()
while IFS= read -r file; do
  SOURCES+=("$file")
done < <(find Sources/DeskBar -name '*.swift' | sort)

echo "Compiling ${#SOURCES[@]} Swift files ($MODE, $ARCH, SDK: $SDK_PATH)..."

swiftc \
  -module-name DeskBar \
  -target "$ARCH-apple-macosx10.15" \
  -sdk "$SDK_PATH" \
  "${OPT_FLAGS[@]}" \
  -o "$OUT_DIR/DeskBar" \
  "${SOURCES[@]}"

echo "Build complete: $OUT_DIR/DeskBar"

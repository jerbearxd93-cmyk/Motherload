#!/usr/bin/env bash
#
# Headless regression checks for the transactional state path.
#
# Compiles the real GameViewModel, GameModels and SaveData for macOS with
# stand-in audio and haptic engines, then runs the buying, breach, bonus and
# reload checks. Needs only the Xcode command line tools; no simulator or UI.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/build/state-checks"
mkdir -p "$BUILD_DIR"
BINARY="$BUILD_DIR/state-checks"

xcrun swiftc \
  -O \
  "$ROOT/Motherload/Model/SaveData.swift" \
  "$ROOT/Motherload/Model/GameModels.swift" \
  "$ROOT/Motherload/ViewModel/GameViewModel.swift" \
  "$ROOT/scripts/state-checks/Stubs.swift" \
  "$ROOT/scripts/state-checks/Checks.swift" \
  "$ROOT/scripts/state-checks/main.swift" \
  -framework Combine \
  -framework CoreGraphics \
  -o "$BINARY"

"$BINARY"

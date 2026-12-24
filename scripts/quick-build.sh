#!/usr/bin/env bash
# Incremental simulator build (app + widget), without booting a simulator.
# Usage: scripts/quick-build.sh [--clean]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/ios-common.sh
# shellcheck disable=SC1091
source "$ROOT/scripts/lib/ios-common.sh"
cd "$ROOT"

CLEAN=0
for arg in "$@"; do
  case "$arg" in
    --clean) CLEAN=1 ;;
    -h|--help)
      printf 'Usage: %s [--clean]\n' "$0"
      exit 0
      ;;
    *) finflow_die "unknown argument: $arg" ;;
  esac
done

finflow_configure_xcode
DERIVED_DATA="${FINFLOW_DERIVED_DATA:-$ROOT/.derived-data/simulator}"
finflow_clean_derived_data "$DERIVED_DATA" "$CLEAN"
mkdir -p "$DERIVED_DATA"

ARCH="$(uname -m)"
printf 'Building FinFlow for iOS Simulator (%s, Debug)...\n' "$ARCH"
xcodebuild \
  -project FinFlow.xcodeproj \
  -scheme FinFlow \
  -configuration Debug \
  -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS="$ARCH" \
  ONLY_ACTIVE_ARCH=YES \
  CODE_SIGNING_ALLOWED=NO \
  -quiet \
  build

printf 'PASS: FinFlow app and widget compiled for iOS Simulator (%s)\n' "$ARCH"

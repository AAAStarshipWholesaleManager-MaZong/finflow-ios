#!/usr/bin/env bash
# Incremental unit-test run on the newest available iPhone simulator.
# Usage: scripts/unit-test.sh [--clean]
# Optional environment:
#   FINFLOW_SIMULATOR_UDID / FINFLOW_SIMULATOR_NAME
#   FINFLOW_RESULT_BUNDLE=/absolute/path/UnitTests.xcresult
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
UDID="$(finflow_simulator_udid)"
printf 'Simulator UDID: %s\n' "$UDID"
finflow_boot_simulator "$UDID"

DERIVED_DATA="${FINFLOW_DERIVED_DATA:-$ROOT/.derived-data/simulator}"
finflow_clean_derived_data "$DERIVED_DATA" "$CLEAN"
mkdir -p "$DERIVED_DATA"

RESULT_BUNDLE="${FINFLOW_RESULT_BUNDLE:-}"
if [[ -n "$RESULT_BUNDLE" ]]; then
  rm -rf "$RESULT_BUNDLE"
  printf 'Running FinFlowTests...\n'
  xcodebuild \
    -project FinFlow.xcodeproj \
    -scheme FinFlow \
    -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    -resultBundlePath "$RESULT_BUNDLE" \
    CODE_SIGNING_ALLOWED=NO \
    -only-testing:FinFlowTests \
    test
else
  printf 'Running FinFlowTests...\n'
  xcodebuild \
    -project FinFlow.xcodeproj \
    -scheme FinFlow \
    -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    CODE_SIGNING_ALLOWED=NO \
    -only-testing:FinFlowTests \
    test
fi

printf 'PASS: FinFlowTests\n'

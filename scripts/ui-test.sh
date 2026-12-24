#!/usr/bin/env bash
# Incremental UI-test run on the newest available iPhone simulator.
# Usage: scripts/ui-test.sh [--clean] [TestMethod | FinFlowUITests/...]
# With no test selector, all five FinFlowUITests are executed.
# Optional environment:
#   FINFLOW_SIMULATOR_UDID / FINFLOW_SIMULATOR_NAME
#   FINFLOW_RESULT_BUNDLE=/absolute/path/UITests.xcresult
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/ios-common.sh
# shellcheck disable=SC1091
source "$ROOT/scripts/lib/ios-common.sh"
cd "$ROOT"

CLEAN=0
TEST_SELECTOR="FinFlowUITests"
for arg in "$@"; do
  case "$arg" in
    --clean) CLEAN=1 ;;
    -h|--help)
      printf 'Usage: %s [--clean] [TestMethod | FinFlowUITests/...]\n' "$0"
      exit 0
      ;;
    -*)
      finflow_die "unknown option: $arg"
      ;;
    *)
      [[ "$TEST_SELECTOR" == "FinFlowUITests" ]] || finflow_die "only one test selector is supported"
      TEST_SELECTOR="$arg"
      ;;
  esac
done

case "$TEST_SELECTOR" in
  FinFlowUITests|FinFlowUITests/*) ;;
  *) TEST_SELECTOR="FinFlowUITests/FinFlowUITests/$TEST_SELECTOR" ;;
esac

finflow_configure_xcode
UDID="$(finflow_simulator_udid)"
printf 'Simulator UDID: %s\n' "$UDID"
printf 'Test selector: %s\n' "$TEST_SELECTOR"
finflow_boot_simulator "$UDID"

DERIVED_DATA="${FINFLOW_DERIVED_DATA:-$ROOT/.derived-data/simulator}"
finflow_clean_derived_data "$DERIVED_DATA" "$CLEAN"
mkdir -p "$DERIVED_DATA"

RESULT_BUNDLE="${FINFLOW_RESULT_BUNDLE:-}"
if [[ -n "$RESULT_BUNDLE" ]]; then
  rm -rf "$RESULT_BUNDLE"
  printf 'Running XCUITest session...\n'
  xcodebuild \
    -project FinFlow.xcodeproj \
    -scheme FinFlow \
    -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    -resultBundlePath "$RESULT_BUNDLE" \
    CODE_SIGNING_ALLOWED=NO \
    -only-testing:"$TEST_SELECTOR" \
    test
else
  printf 'Running XCUITest session...\n'
  xcodebuild \
    -project FinFlow.xcodeproj \
    -scheme FinFlow \
    -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    CODE_SIGNING_ALLOWED=NO \
    -only-testing:"$TEST_SELECTOR" \
    test
fi

printf 'PASS: %s\n' "$TEST_SELECTOR"

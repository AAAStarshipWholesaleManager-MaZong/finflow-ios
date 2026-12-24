#!/usr/bin/env bash
# Run FinFlow's incremental build scripts on a dedicated Mac over SSH.
# Works from Git Bash/macOS/Linux; the Mac needs Xcode 26+, Git and Remote Login.
#
# Settings are read from scripts/remote.env.local (ignored by git) or the file
# named by FINFLOW_REMOTE_ENV. See scripts/remote.env.example.
#
# Usage: scripts/remote-ios.sh <quick|unit|ui|archive|bootstrap|help> [args...]
#   quick     incremental simulator build
#   unit      run FinFlowTests (optional: --clean)
#   ui        run optional test selector, e.g. testAddExpenseFromCentreButtonUpdatesHomeBalance
#   archive   build unsigned Release IPA and copy it to ci-artifacts/remote/
#   bootstrap clone/update the checkout on the Mac and print toolchain checks
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: scripts/remote-ios.sh <quick|unit|ui|archive|bootstrap|help> [args...]

  quick [--clean]        incremental simulator build
  unit [--clean]         run FinFlowTests
  ui [--clean] [test]    run all UI tests, or one test method
  archive [--clean]      build unsigned Release IPA and copy it locally
  bootstrap              clone/update the Mac checkout and check Xcode/simulators

Configure scripts/remote.env.local from scripts/remote.env.example first.
The Mac needs Xcode 26+ and Remote Login enabled. SSH access must be key-based.
EOF
}

ACTION="${1:-help}"
if [[ $# -gt 0 ]]; then
  shift
fi
if [[ "$ACTION" == "help" || "$ACTION" == "-h" || "$ACTION" == "--help" ]]; then
  usage
  exit 0
fi

load_env_file() {
  local file="$1" line key value first last
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -z "$line" || "$line" == \#* ]] && continue
    [[ "$line" == *=* ]] || die "invalid line in $file: $line"
    key="${line%%=*}"
    value="${line#*=}"
    [[ "$key" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || die "invalid key in $file: $key"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    if [[ ${#value} -ge 2 ]]; then
      first="${value:0:1}"
      last="${value: -1}"
      case "$first$last" in
        '""'|"''") value="${value:1:$((${#value} - 2))}" ;;
      esac
    fi
    export "$key=$value"
  done < "$file"
}

ENV_FILE="${FINFLOW_REMOTE_ENV:-$ROOT/scripts/remote.env.local}"
if [[ -f "$ENV_FILE" ]]; then
  load_env_file "$ENV_FILE"
fi

HOST="${FINFLOW_MAC_HOST:-}"
REMOTE_USER="${FINFLOW_MAC_USER:-}"
PORT="${FINFLOW_MAC_PORT:-22}"
REPO="${FINFLOW_REMOTE_REPO:-}"
BRANCH="${FINFLOW_REMOTE_BRANCH:-main}"
KEY="${FINFLOW_MAC_SSH_KEY:-}"
GIT_URL="${FINFLOW_REMOTE_GIT_URL:-}"

[[ -n "$HOST" ]] || die "FINFLOW_MAC_HOST is not set (copy scripts/remote.env.example to scripts/remote.env.local)"
[[ -n "$REMOTE_USER" ]] || die "FINFLOW_MAC_USER is not set"
[[ -n "$REPO" ]] || die "FINFLOW_REMOTE_REPO is not set"
[[ "$PORT" =~ ^[0-9]+$ ]] || die "FINFLOW_MAC_PORT must be numeric"
[[ "$KEY" != *$'\n'* ]] || die "FINFLOW_MAC_SSH_KEY contains a newline"
if [[ -n "$KEY" ]]; then
  # shellcheck disable=SC2088
  case "$KEY" in
    "~/"*) KEY="$HOME/${KEY#??}" ;;
  esac
  [[ -f "$KEY" ]] || die "SSH key not found: $KEY"
fi
command -v ssh >/dev/null 2>&1 || die "ssh is not available"
command -v scp >/dev/null 2>&1 || die "scp is not available"

case "$ACTION" in
  quick) SCRIPT="scripts/quick-build.sh" ;;
  unit) SCRIPT="scripts/unit-test.sh" ;;
  ui) SCRIPT="scripts/ui-test.sh" ;;
  archive) SCRIPT="scripts/archive-release.sh" ;;
  bootstrap) SCRIPT="" ;;
  *)
    usage >&2
    die "unknown action: $ACTION"
    ;;
esac

sq() {
  printf '%q' "$1"
}

SSH_ARGS=(
  -o BatchMode=yes
  -o StrictHostKeyChecking=accept-new
  -o ConnectTimeout=20
  -p "$PORT"
)
SCP_ARGS=(
  -o BatchMode=yes
  -o StrictHostKeyChecking=accept-new
  -o ConnectTimeout=20
  -P "$PORT"
)
if [[ -n "$KEY" ]]; then
  SSH_ARGS+=(-i "$KEY")
  SCP_ARGS+=(-i "$KEY")
fi
TARGET="$REMOTE_USER@$HOST"

REPO_Q="$(sq "$REPO")"
BRANCH_Q="$(sq "$BRANCH")"
ORIGIN_BRANCH_Q="$(sq "origin/$BRANCH")"

# The Mac checkout is a disposable build clone: refuse tracked edits, then
# fast-forward it to the exact remote branch before running the script.
REPO_UPDATE="set -euo pipefail; if [ ! -d $REPO_Q/.git ]; then echo 'error: remote checkout not found; run scripts/remote-ios.sh bootstrap' >&2; exit 2; fi; cd $REPO_Q; git fetch --prune origin; if [ -n \"\$(git status --porcelain --untracked-files=no)\" ]; then echo 'error: remote checkout has uncommitted tracked changes' >&2; exit 3; fi; git checkout -q $BRANCH_Q 2>/dev/null || git checkout -q -b $BRANCH_Q $ORIGIN_BRANCH_Q; git reset --hard $ORIGIN_BRANCH_Q"

ENV_ASSIGN=""
add_env() {
  local name="$1" value="${2:-}"
  if [[ -n "$value" ]]; then
    ENV_ASSIGN="${ENV_ASSIGN}${name}=$(sq "$value") "
  fi
}
add_env FINFLOW_XCODE_APP "${FINFLOW_XCODE_APP:-}"
add_env FINFLOW_SIMULATOR_NAME "${FINFLOW_SIMULATOR_NAME:-}"
add_env FINFLOW_SIMULATOR_UDID "${FINFLOW_SIMULATOR_UDID:-}"
add_env FINFLOW_DERIVED_DATA "${FINFLOW_DERIVED_DATA:-}"
add_env FINFLOW_RESULT_BUNDLE "${FINFLOW_RESULT_BUNDLE:-}"
add_env FINFLOW_BUILD_NUMBER "${FINFLOW_BUILD_NUMBER:-}"
add_env FINFLOW_MARKETING_VERSION "${FINFLOW_MARKETING_VERSION:-}"
add_env FINFLOW_ARCHIVE_OUTPUT "${FINFLOW_ARCHIVE_OUTPUT:-}"
add_env FINFLOW_ARCHIVE_DERIVED_DATA "${FINFLOW_ARCHIVE_DERIVED_DATA:-}"
add_env FINFLOW_CLEAN "${FINFLOW_CLEAN:-}"

if [[ "$ACTION" == "bootstrap" ]]; then
  if [[ -z "$GIT_URL" ]]; then
    GIT_URL="$(git -C "$ROOT" remote get-url origin 2>/dev/null || true)"
  fi
  [[ -n "$GIT_URL" ]] || die "cannot determine Git clone URL; set FINFLOW_REMOTE_GIT_URL"
  GIT_URL_Q="$(sq "$GIT_URL")"
  REPO_PARENT_Q="$(sq "$(dirname "$REPO")")"
  REMOTE_COMMAND="set -euo pipefail; command -v git >/dev/null 2>&1 || { echo 'error: git is not installed on the Mac' >&2; exit 1; }; command -v xcodebuild >/dev/null 2>&1 || { echo 'error: Xcode 26+ is not installed on the Mac' >&2; exit 1; }; command -v python3 >/dev/null 2>&1 || { echo 'error: python3 is not installed on the Mac (install Xcode command line tools)' >&2; exit 1; }; xcodebuild -version; xcrun simctl list runtimes; xcrun simctl list devices available | grep -q iPhone || { echo 'error: no iPhone simulator is installed' >&2; exit 1; }; if [ ! -d $REPO_Q/.git ]; then mkdir -p $REPO_PARENT_Q; git clone --branch $BRANCH_Q --single-branch $GIT_URL_Q $REPO_Q; fi; $REPO_UPDATE; echo 'Bootstrap complete.'"
else
  ARGS_STR=""
  for arg in "$@"; do
    ARGS_STR="${ARGS_STR} $(sq "$arg")"
  done
  if [[ -n "$ENV_ASSIGN" ]]; then
    REMOTE_COMMAND="$REPO_UPDATE; exec env ${ENV_ASSIGN}bash $(sq "$SCRIPT")${ARGS_STR}"
  else
    REMOTE_COMMAND="$REPO_UPDATE; exec bash $(sq "$SCRIPT")${ARGS_STR}"
  fi
fi

# Force bash on the remote side; macOS login shells may be zsh.
REMOTE_SCRIPT="$REMOTE_COMMAND"
REMOTE_COMMAND="exec bash -c $(sq "$REMOTE_SCRIPT")"

LOG_DIR="${FINFLOW_REMOTE_LOG_DIR:-$ROOT/ci-artifacts/remote-logs}"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/${ACTION}-$(date -u +%Y%m%d-%H%M%S).log"

printf 'Remote Mac: %s (port %s)\n' "$TARGET" "$PORT"
printf 'Branch: %s\n' "$BRANCH"
printf 'Log: %s\n' "$LOG_FILE"

set +e
# shellcheck disable=SC2029
ssh "${SSH_ARGS[@]}" "$TARGET" "$REMOTE_COMMAND" 2>&1 | tee "$LOG_FILE"
STATUS=${PIPESTATUS[0]}
set -e

if [[ "$STATUS" -ne 0 ]]; then
  printf 'Remote command failed with exit code %s. See %s\n' "$STATUS" "$LOG_FILE" >&2
  exit "$STATUS"
fi

if [[ "$ACTION" == "archive" ]]; then
  ARTIFACT="$(sed -n 's/^FINFLOW_ARTIFACT=//p' "$LOG_FILE" | tail -1 | tr -d '\r')"
  if [[ -z "$ARTIFACT" ]]; then
    printf 'warning: archive succeeded but no FINFLOW_ARTIFACT marker was found\n' >&2
    exit 1
  fi
  LOCAL_DIR="$ROOT/ci-artifacts/remote"
  mkdir -p "$LOCAL_DIR"
  scp "${SCP_ARGS[@]}" "$TARGET:$ARTIFACT" "$LOCAL_DIR/"
  LOCAL_IPA="$LOCAL_DIR/$(basename "$ARTIFACT")"
  printf 'IPA: %s\n' "$LOCAL_IPA"
  printf 'SHA-256: %s\n' "$(shasum -a 256 "$LOCAL_IPA" | awk '{print $1}')"
fi

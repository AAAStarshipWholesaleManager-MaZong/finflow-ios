# Shared helpers for FinFlow's macOS build scripts. Requires bash 3.2+.

finflow_die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

finflow_configure_xcode() {
  if [[ -n "${FINFLOW_XCODE_APP:-}" ]]; then
    [[ -d "$FINFLOW_XCODE_APP/Contents/Developer" ]] \
      || finflow_die "FINFLOW_XCODE_APP is not an Xcode application: $FINFLOW_XCODE_APP"
    export DEVELOPER_DIR="$FINFLOW_XCODE_APP/Contents/Developer"
  elif [[ -z "${DEVELOPER_DIR:-}" ]]; then
    local newest=""
    # shellcheck disable=SC2012
    newest="$(ls -d /Applications/Xcode_2[0-9]*.app 2>/dev/null | sort | tail -1 || true)"
    if [[ -n "$newest" ]]; then
      export DEVELOPER_DIR="$newest/Contents/Developer"
    fi
  fi

  command -v xcodebuild >/dev/null 2>&1 \
    || finflow_die "xcodebuild not found; install Xcode 26+ or set FINFLOW_XCODE_APP/DEVELOPER_DIR"
  command -v xcrun >/dev/null 2>&1 \
    || finflow_die "xcrun not found; install Xcode command line tools"

  local version build major
  version="$(xcodebuild -version | awk 'NR==1 {print $2}')"
  build="$(xcodebuild -version | awk '/Build version/ {print $3}')"
  major="${version%%.*}"
  if [[ -z "$major" || ! "$major" =~ ^[0-9]+$ || "$major" -lt 26 ]]; then
    finflow_die "Xcode 26 or newer is required (found ${version:-unknown}); set FINFLOW_XCODE_APP"
  fi
  printf 'Xcode %s (%s)\n' "$version" "$build"
}

finflow_simulator_udid() {
  if [[ -n "${FINFLOW_SIMULATOR_UDID:-}" ]]; then
    printf '%s\n' "$FINFLOW_SIMULATOR_UDID"
    return 0
  fi

  command -v python3 >/dev/null 2>&1 \
    || finflow_die "python3 is required to select an iOS Simulator"
  python3 - "${FINFLOW_SIMULATOR_NAME:-iPhone 17 Pro}" <<'PY'
import json
import re
import subprocess
import sys

preferred_name = sys.argv[1]
data = json.loads(subprocess.check_output(
    ["xcrun", "simctl", "list", "devices", "available", "-j"]
))


def runtime_version(runtime):
    match = re.search(r"iOS-([0-9][0-9-]*)$", runtime)
    if not match:
        return None
    return tuple(int(part) for part in match.group(1).split("-") if part)


candidates = []
for runtime, devices in data.get("devices", {}).items():
    version = runtime_version(runtime)
    if version is None:
        continue
    for device in devices:
        if device.get("isAvailable", True) and device.get("name", "").startswith("iPhone"):
            candidates.append((version, device))

if not candidates:
    sys.exit("No available iPhone simulator. Install an iOS Simulator runtime in Xcode.")

newest = max(version for version, _ in candidates)
newest_devices = [device for version, device in candidates if version == newest]
preferred = [d for d in newest_devices if d.get("name") == preferred_name]
booted_preferred = [d for d in preferred if d.get("state") == "Booted"]
booted_any = [d for d in newest_devices if d.get("state") == "Booted"]

if booted_preferred:
    chosen = booted_preferred[0]
elif preferred:
    chosen = preferred[0]
elif booted_any:
    chosen = booted_any[0]
else:
    chosen = newest_devices[0]

print("iOS %s / %s / %s" % (
    ".".join(str(part) for part in newest),
    chosen["name"],
    chosen["udid"],
), file=sys.stderr)
print(chosen["udid"])
PY
}

finflow_boot_simulator() {
  local udid="$1"
  xcrun simctl boot "$udid" >/dev/null 2>&1 || true
  xcrun simctl bootstatus "$udid" -b
}

finflow_clean_derived_data() {
  local path="$1"
  if [[ "${FINFLOW_CLEAN:-0}" == "1" || "${2:-0}" == "1" ]]; then
    printf 'Cleaning derived data: %s\n' "$path"
    rm -rf "$path"
  fi
}

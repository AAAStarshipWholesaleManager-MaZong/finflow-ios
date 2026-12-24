#!/usr/bin/env bash
# Build an unsigned Release archive and package a real arm64 device IPA.
# The app and widget are ad-hoc signed with their App Group entitlements,
# matching the GitHub Release artifact (re-sign locally before installing).
# Usage: scripts/archive-release.sh [--clean]
# Optional environment:
#   FINFLOW_BUILD_NUMBER (default: UTC YYYYMMDDHHMM)
#   FINFLOW_MARKETING_VERSION (default: 1.0)
#   FINFLOW_ARCHIVE_OUTPUT (default: <repo>/ci-artifacts/remote)
#   FINFLOW_ARCHIVE_DERIVED_DATA (default: <repo>/.derived-data/archive)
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

VERSION="${FINFLOW_MARKETING_VERSION:-1.0}"
BUILD_NUMBER="${FINFLOW_BUILD_NUMBER:-$(date -u +%Y%m%d%H%M)}"
[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] \
  || finflow_die "FINFLOW_MARKETING_VERSION must look like 1.0 or 1.2.3"
[[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] \
  || finflow_die "FINFLOW_BUILD_NUMBER must contain digits only"

STAMP="$(date -u +%Y%m%d-%H%M%S)"
OUT_ROOT="${FINFLOW_ARCHIVE_OUTPUT:-$ROOT/ci-artifacts/remote}"
OUT_DIR="$OUT_ROOT/FinFlow-${VERSION}-${BUILD_NUMBER}-${STAMP}"
ARCHIVE="$OUT_DIR/FinFlow.xcarchive"
DERIVED_DATA="${FINFLOW_ARCHIVE_DERIVED_DATA:-$ROOT/.derived-data/archive}"
IPA_NAME="FinFlow-Release-UNSIGNED-${VERSION}-${BUILD_NUMBER}.ipa"
IPA_PATH="$OUT_DIR/$IPA_NAME"
STAGE="$OUT_DIR/ipa-stage"
VERIFY_DIR="$OUT_DIR/verify"

finflow_clean_derived_data "$DERIVED_DATA" "$CLEAN"
mkdir -p "$OUT_DIR" "$DERIVED_DATA"

printf 'Archiving FinFlow %s (%s) for iPhone...\n' "$VERSION" "$BUILD_NUMBER"
xcodebuild \
  -project FinFlow.xcodeproj \
  -scheme FinFlow \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  MARKETING_VERSION="$VERSION" \
  -quiet \
  archive

APP="$ARCHIVE/Products/Applications/FinFlow.app"
WIDGET="$APP/PlugIns/FinFlowWidgets.appex"
[[ -d "$APP" ]] || finflow_die "archive is missing FinFlow.app"
[[ -d "$WIDGET" ]] || finflow_die "archive is missing FinFlowWidgets.appex"

codesign --force --sign - --timestamp=none \
  --entitlements "$ROOT/FinFlowWidgets/FinFlowWidgets.entitlements" "$WIDGET"
codesign --force --sign - --timestamp=none \
  --entitlements "$ROOT/FinFlow/Resources/FinFlow.entitlements" "$APP"

rm -rf "$STAGE" "$VERIFY_DIR"
mkdir -p "$STAGE/Payload"
cp -R "$APP" "$STAGE/Payload/"
(
  cd "$STAGE"
  zip -qry "$IPA_PATH" Payload
)

# Verify the packaged IPA, not just the archive on disk.
mkdir -p "$VERIFY_DIR"
unzip -q "$IPA_PATH" -d "$VERIFY_DIR"
APP="$VERIFY_DIR/Payload/FinFlow.app"
WIDGET="$APP/PlugIns/FinFlowWidgets.appex"
[[ -d "$APP" ]] || finflow_die "IPA is missing FinFlow.app"
[[ -d "$WIDGET" ]] || finflow_die "IPA is missing FinFlowWidgets.appex"

BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")"
SHORT_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist")"
BUILD_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Info.plist")"
MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$APP/Info.plist")"
ARCHS="$(lipo -archs "$APP/FinFlow")"
SDK_NAME="$(/usr/libexec/PlistBuddy -c 'Print :DTSDKName' "$APP/Info.plist" 2>/dev/null || echo unknown)"
WIDGET_BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$WIDGET/Info.plist")"
WIDGET_EXTENSION="$(/usr/libexec/PlistBuddy -c 'Print :NSExtension:NSExtensionPointIdentifier' "$WIDGET/Info.plist")"

[[ "$BUNDLE" == "com.finflow.app" ]] || finflow_die "unexpected app bundle id: $BUNDLE"
[[ "$WIDGET_BUNDLE" == "com.finflow.app.widgets" ]] \
  || finflow_die "unexpected widget bundle id: $WIDGET_BUNDLE"
[[ "$WIDGET_EXTENSION" == "com.apple.widgetkit-extension" ]] \
  || finflow_die "unexpected widget extension point: $WIDGET_EXTENSION"
[[ "$SHORT_VERSION" == "$VERSION" ]] \
  || finflow_die "version mismatch: expected $VERSION, got $SHORT_VERSION"
[[ "$BUILD_VERSION" == "$BUILD_NUMBER" ]] \
  || finflow_die "build mismatch: expected $BUILD_NUMBER, got $BUILD_VERSION"
[[ "$MIN_OS" == "17.0" ]] || finflow_die "unexpected minimum OS: $MIN_OS"
[[ "$ARCHS" == "arm64" ]] || finflow_die "unexpected device architecture: $ARCHS"
[[ ! -e "$APP/embedded.mobileprovision" ]] \
  || finflow_die "unsigned IPA unexpectedly contains a provisioning profile"

codesign --verify --strict "$APP"
codesign --verify --strict "$WIDGET"
for TARGET in "$APP" "$WIDGET"; do
  TARGET_ENTITLEMENTS="$(codesign -d --entitlements :- "$TARGET" 2>&1 || true)"
  case "$TARGET_ENTITLEMENTS" in
    *group.com.finflow.shared*) ;;
    *) finflow_die "App Group entitlement missing from $TARGET" ;;
  esac
done

SHA256="$(shasum -a 256 "$IPA_PATH" | awk '{print $1}')"
COMMIT="$(git rev-parse HEAD 2>/dev/null || echo unknown)"
{
  echo "FinFlow Release IPA verification"
  echo "generated_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "commit=$COMMIT"
  echo "file=$IPA_NAME"
  echo "sha256=$SHA256"
  echo "bundle_id=$BUNDLE"
  echo "widget_bundle_id=$WIDGET_BUNDLE"
  echo "widget_extension=$WIDGET_EXTENSION"
  echo "app_group=group.com.finflow.shared"
  echo "short_version=$SHORT_VERSION"
  echo "build_version=$BUILD_VERSION"
  echo "minimum_os=$MIN_OS"
  echo "architectures=$ARCHS"
  echo "sdk=$SDK_NAME"
  echo "signing=UNSIGNED (ad-hoc App Group entitlements embedded; re-sign before device install)"
} | tee "$OUT_DIR/release-metadata.txt"

rm -rf "$STAGE" "$VERIFY_DIR"

printf 'Release archive: %s\n' "$ARCHIVE"
printf 'FINFLOW_ARTIFACT=%s\n' "$IPA_PATH"
printf 'FINFLOW_METADATA=%s\n' "$OUT_DIR/release-metadata.txt"

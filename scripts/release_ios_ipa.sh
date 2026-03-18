#!/usr/bin/env bash
set -euo pipefail

log() {
  echo "[release-ios] $1"
}

require_command() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Missing required command: $cmd" >&2
    exit 1
  fi
}

usage() {
  cat <<'EOF'
Build signed iOS archive and export IPA.

Usage:
  ./scripts/release_ios_ipa.sh \
    --team-id <APPLE_TEAM_ID> \
    --bundle-id <BUNDLE_ID> \
    [--method app-store|ad-hoc|enterprise|development] \
    [--build-name <x.y.z>] \
    [--build-number <n>] \
    [--export-dir <dir>] \
    [--clean]

Examples:
  ./scripts/release_ios_ipa.sh --team-id ABC123DEF4 --bundle-id com.xonovo.wallet
  ./scripts/release_ios_ipa.sh --team-id ABC123DEF4 --bundle-id com.xonovo.wallet --method ad-hoc --build-number 42

Notes:
  - Must run on macOS with Xcode + CocoaPods + Flutter installed.
  - Script uses automatic signing with DEVELOPMENT_TEAM and PRODUCT_BUNDLE_IDENTIFIER overrides.
EOF
}

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER_BIN="${FLUTTER_BIN:-flutter}"

TEAM_ID=""
BUNDLE_ID=""
METHOD="app-store"
BUILD_NAME=""
BUILD_NUMBER=""
EXPORT_DIR="$ROOT_DIR/build/ios/ipa"
DO_CLEAN="false"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --team-id)
      TEAM_ID="${2:-}"
      shift 2
      ;;
    --bundle-id)
      BUNDLE_ID="${2:-}"
      shift 2
      ;;
    --method)
      METHOD="${2:-}"
      shift 2
      ;;
    --build-name)
      BUILD_NAME="${2:-}"
      shift 2
      ;;
    --build-number)
      BUILD_NUMBER="${2:-}"
      shift 2
      ;;
    --export-dir)
      EXPORT_DIR="${2:-}"
      shift 2
      ;;
    --clean)
      DO_CLEAN="true"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage
      exit 1
      ;;
  esac
done

if [[ -z "$TEAM_ID" || -z "$BUNDLE_ID" ]]; then
  echo "Both --team-id and --bundle-id are required." >&2
  usage
  exit 1
fi

case "$METHOD" in
  app-store|ad-hoc|enterprise|development) ;;
  *)
    echo "Invalid --method: $METHOD" >&2
    echo "Allowed: app-store | ad-hoc | enterprise | development" >&2
    exit 1
    ;;
esac

ARCHIVE_PATH="$ROOT_DIR/build/ios/archive/Runner.xcarchive"
EXPORT_OPTIONS_PLIST="$ROOT_DIR/build/ios/export_options_${METHOD}.plist"
TIMESTAMP="$(date +"%Y%m%d_%H%M%S")"
MANIFEST="$EXPORT_DIR/release_manifest_${TIMESTAMP}.txt"

require_command "$FLUTTER_BIN"
require_command xcodebuild

if [ ! -d "$ROOT_DIR/ios" ]; then
  echo "iOS project not found: $ROOT_DIR/ios" >&2
  exit 1
fi

mkdir -p "$ROOT_DIR/build/ios" "$EXPORT_DIR"

cat > "$EXPORT_OPTIONS_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>${METHOD}</string>
  <key>signingStyle</key>
  <string>automatic</string>
  <key>teamID</key>
  <string>${TEAM_ID}</string>
  <key>stripSwiftSymbols</key>
  <true/>
  <key>uploadSymbols</key>
  <true/>
  <key>compileBitcode</key>
  <false/>
  <key>thinning</key>
  <string>&lt;none&gt;</string>
</dict>
</plist>
EOF

log "root: $ROOT_DIR"
log "method: $METHOD"
log "bundle: $BUNDLE_ID"
log "team: $TEAM_ID"
log "archive: $ARCHIVE_PATH"
log "export: $EXPORT_DIR"
log "export options: $EXPORT_OPTIONS_PLIST"
log "manifest: $MANIFEST"

if [[ "$DO_CLEAN" == "true" ]]; then
  log "flutter clean"
  "$FLUTTER_BIN" clean
fi

log "flutter pub get"
"$FLUTTER_BIN" pub get

BUILD_IOS_ARGS=(build ios --release --no-codesign)
if [[ -n "$BUILD_NAME" ]]; then
  BUILD_IOS_ARGS+=(--build-name "$BUILD_NAME")
fi
if [[ -n "$BUILD_NUMBER" ]]; then
  BUILD_IOS_ARGS+=(--build-number "$BUILD_NUMBER")
fi
log "flutter ${BUILD_IOS_ARGS[*]}"
"$FLUTTER_BIN" "${BUILD_IOS_ARGS[@]}"

pushd "$ROOT_DIR/ios" > /dev/null
log "xcodebuild archive"
xcodebuild \
  -workspace Runner.xcworkspace \
  -scheme Runner \
  -configuration Release \
  -archivePath "$ARCHIVE_PATH" \
  -destination "generic/platform=iOS" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  -allowProvisioningUpdates \
  archive

log "xcodebuild exportArchive"
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$EXPORT_OPTIONS_PLIST" \
  -allowProvisioningUpdates
popd > /dev/null

log "Export completed"
log "artifacts:"
ls -la "$EXPORT_DIR"

if command -v shasum >/dev/null 2>&1; then
  : > "$MANIFEST"
  echo "Release time: $TIMESTAMP" >> "$MANIFEST"
  echo "TeamID: $TEAM_ID" >> "$MANIFEST"
  echo "BundleID: $BUNDLE_ID" >> "$MANIFEST"
  echo "Method: $METHOD" >> "$MANIFEST"
  echo "Export options: $EXPORT_OPTIONS_PLIST" >> "$MANIFEST"
  echo "Archive: $ARCHIVE_PATH" >> "$MANIFEST"
  echo "Build name: $BUILD_NAME" >> "$MANIFEST"
  echo "Build number: $BUILD_NUMBER" >> "$MANIFEST"
  echo "Artifacts:" >> "$MANIFEST"

  while IFS= read -r -d '' ipa_file; do
    sha="$(shasum -a 256 "$ipa_file" | awk '{print $1}')"
    echo "  $(basename "$ipa_file") SHA256=$sha" | tee -a "$MANIFEST"
    log "sha256: $(basename "$ipa_file") $sha"
  done < <(find "$EXPORT_DIR" -maxdepth 1 -type f -name "*.ipa" -print0)
fi

log "manifest written: $MANIFEST"

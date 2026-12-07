#!/usr/bin/env bash
# Build TileKitApp + tilekitd into a menu-bar .app bundle (ad-hoc signed).
#
# Usage:
#   ./scripts/make-app.sh           # debug → ~/Applications/TileKit.app
#   ./scripts/make-app.sh release
#   TILEKIT_APP_DIR=/tmp/TileKit.app ./scripts/make-app.sh release
#
# After first launch: System Settings → Privacy & Security → Accessibility
# (and Input Monitoring for global hotkeys) → enable TileKit → Quit & Relaunch.
# If Gatekeeper blocks a downloaded zip: xattr -cr /path/to/TileKit.app
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG="${1:-debug}"
SWIFT_ARGS=()
if [[ "$CONFIG" == "--release" || "$CONFIG" == "release" ]]; then
  SWIFT_ARGS=(-c release)
else
  CONFIG=debug
fi

swift build "${SWIFT_ARGS[@]+"${SWIFT_ARGS[@]}"}" --product TileKitApp
swift build "${SWIFT_ARGS[@]+"${SWIFT_ARGS[@]}"}" --product tilekitd
BIN="$(swift build "${SWIFT_ARGS[@]+"${SWIFT_ARGS[@]}"}" --show-bin-path)"

APP_DIR="${TILEKIT_APP_DIR:-$HOME/Applications/TileKit.app}"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN/TileKitApp" "$APP_DIR/Contents/MacOS/TileKit"
cp "$BIN/tilekitd" "$APP_DIR/Contents/MacOS/tilekitd"
chmod +x "$APP_DIR/Contents/MacOS/TileKit" "$APP_DIR/Contents/MacOS/tilekitd"

VERSION="$(sed -n 's/.*static let string = "\([^"]*\)".*/\1/p' Sources/TileKit/Version.swift | head -1)"
[[ -n "$VERSION" ]] || VERSION="0.0.0"

/bin/cat > "$APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleExecutable</key>
	<string>TileKit</string>
	<key>CFBundleIdentifier</key>
	<string>local.tilekit.app</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>TileKit</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>${VERSION}</string>
	<key>CFBundleVersion</key>
	<string>${VERSION}</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>LSUIElement</key>
	<true/>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSAccessibilityUsageDescription</key>
	<string>TileKit needs Accessibility to tile and resize windows on Spaces you opt into.</string>
</dict>
</plist>
PLIST

BUNDLE_ID="local.tilekit.app"
# Ad-hoc: stable bundle id so one Accessibility row covers UI + daemon.
# After every rebuild, Quit & Relaunch so TCC re-binds to the new cdhash.
codesign --force --sign - -i "$BUNDLE_ID" "$APP_DIR/Contents/MacOS/TileKit"
codesign --force --sign - -i "$BUNDLE_ID" "$APP_DIR/Contents/MacOS/tilekitd"
codesign --force --deep --sign - -i "$BUNDLE_ID" "$APP_DIR"
xattr -cr "$APP_DIR" 2>/dev/null || true

echo "Installed $APP_DIR"
echo "Launch: open \"$APP_DIR\""
echo "Hotkey: Control-Option-T"
echo "Accessibility: enable TileKit, then Quit & Relaunch (required after each rebuild)."

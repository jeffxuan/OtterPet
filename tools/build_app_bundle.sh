#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT/build/OtterPet.app"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

cd "$ROOT"
swift build

NODE_BIN="/Users/jeff.jiang/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/bin/node"
NODE_MODULES="/Users/jeff.jiang/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules"
if [ -x "$NODE_BIN" ] && [ -d "$NODE_MODULES" ]; then
  NODE_PATH="$NODE_MODULES" "$NODE_BIN" tools/generate_app_icon.js >/dev/null
  iconutil -c icns "$ROOT/assets/app/icon/OtterPet.iconset" -o "$ROOT/Sources/OtterPet/Resources/OtterPetIcon.icns"
fi

rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RESOURCES"

cp "$ROOT/.build/debug/OtterPet" "$MACOS/OtterPet"
cp "$ROOT/Sources/OtterPet/Resources/otter-noto.png" "$RESOURCES/otter-noto.png"
cp "$ROOT/Sources/OtterPet/Resources/OtterPetIcon.icns" "$RESOURCES/OtterPetIcon.icns"
cp "$ROOT/Sources/OtterPet/Resources/OtterPetIcon.png" "$RESOURCES/OtterPetIcon.png"
if [ -d "$ROOT/.build/debug/OtterPet_OtterPet.bundle" ]; then
  BUNDLE_DIR="$CONTENTS/OtterPet_OtterPet.bundle"
  mkdir -p "$BUNDLE_DIR/Contents/Resources"
  cp "$ROOT/.build/debug/OtterPet_OtterPet.bundle/Resources/"* "$BUNDLE_DIR/Contents/Resources/"
  cat > "$BUNDLE_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key>
  <string>local.otterpet.desktop.resources</string>
  <key>CFBundleName</key>
  <string>OtterPetResources</string>
  <key>CFBundlePackageType</key>
  <string>BNDL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
</dict>
</plist>
PLIST
fi

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>OtterPet</string>
  <key>CFBundleIdentifier</key>
  <string>local.otterpet.desktop</string>
  <key>CFBundleName</key>
  <string>OtterPet</string>
  <key>CFBundleDisplayName</key>
  <string>Otter Pet</string>
  <key>CFBundleIconFile</key>
  <string>OtterPetIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>15.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSAppleEventsUsageDescription</key>
  <string>Otter Pet needs automation access to control Apple Music playback when you ask it to play, pause, or skip music.</string>
  <key>NSUserNotificationUsageDescription</key>
  <string>Otter Pet sends a notification when a document task finishes.</string>
</dict>
</plist>
PLIST

if [ -d "$CONTENTS/OtterPet_OtterPet.bundle" ]; then
  codesign --force --sign - "$CONTENTS/OtterPet_OtterPet.bundle"
fi
codesign --force --sign - "$MACOS/OtterPet"
codesign --force --sign - "$APP_DIR"

echo "$APP_DIR"

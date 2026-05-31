#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${1:-$ROOT/build/OtterPet.app}"
NETEASE_APP="/Applications/NeteaseMusic.app"
YEELIGHT_HELPER="$HOME/.codex/skills/yeelight-pro-box/scripts/ypb.mjs"

if [ ! -d "$APP" ]; then
  echo "missing app: $APP" >&2
  exit 1
fi

if [ ! -d "$NETEASE_APP" ]; then
  echo "missing NeteaseMusic.app" >&2
  exit 1
fi

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$NETEASE_APP/Contents/Info.plist")"
if [ "$BUNDLE_ID" != "com.netease.163music" ]; then
  echo "unexpected Netease bundle id: $BUNDLE_ID" >&2
  exit 1
fi
echo "ok netease bundle id $BUNDLE_ID"

if ! /usr/libexec/PlistBuddy -c 'Print :CFBundleURLTypes:0:CFBundleURLSchemes:0' "$NETEASE_APP/Contents/Info.plist" | grep -qx 'orpheus'; then
  echo "missing orpheus URL scheme" >&2
  exit 1
fi
echo "ok netease orpheus scheme"

if ! codesign --verify --deep --strict --verbose=2 "$APP" >/tmp/otterpet-codesign.log 2>&1; then
  cat /tmp/otterpet-codesign.log >&2
  exit 1
fi
echo "ok app codesign"

if [ ! -x "$APP/Contents/MacOS/OtterPet" ]; then
  echo "missing executable" >&2
  exit 1
fi
echo "ok app executable"

if [ ! -f "$YEELIGHT_HELPER" ]; then
  echo "missing Yeelight helper: $YEELIGHT_HELPER" >&2
  exit 1
fi
echo "ok yeelight helper"

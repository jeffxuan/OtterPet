#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT/build/OtterPet.app"
DIST_DIR="$ROOT/dist"
VERSION="${1:-0.1.0}"
ZIP_PATH="$DIST_DIR/OtterPet-$VERSION-macOS.zip"

cd "$ROOT"
bash tools/build_app_bundle.sh

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"
COPYFILE_DISABLE=1 ditto -c -k --norsrc --keepParent "$APP_DIR" "$ZIP_PATH"

shasum -a 256 "$ZIP_PATH" > "$ZIP_PATH.sha256"

echo "$ZIP_PATH"
echo "$ZIP_PATH.sha256"

#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PET_SRC="$ROOT/pets/noto-otter"
PET_DST="${CODEX_HOME:-$HOME/.codex}/pets/noto-otter"

if [ ! -f "$PET_SRC/pet.json" ] || [ ! -f "$PET_SRC/spritesheet.webp" ]; then
  echo "Run tools/generate_pet_package.js first." >&2
  exit 1
fi

mkdir -p "$PET_DST"
cp "$PET_SRC/pet.json" "$PET_DST/pet.json"
cp "$PET_SRC/spritesheet.webp" "$PET_DST/spritesheet.webp"
echo "$PET_DST"


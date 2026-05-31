#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
swift "$ROOT/tools/verify_music_intents.swift"


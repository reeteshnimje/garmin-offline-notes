#!/bin/zsh

# Build a signed debug .prg for the fr265 simulator / sideloading.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SDK_BIN="${CIQ_SDK_BIN:-$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.2.0-2026-06-09-92a1605b2/bin}"
KEY_PATH="${1:-$HOME/Documents/developer_key}"
OUTPUT_PATH="${2:-$ROOT_DIR/bin/OfflineNotes.prg}"

if [[ ! -x "$SDK_BIN/monkeyc" ]]; then
  echo "Garmin SDK not found at: $SDK_BIN" >&2
  exit 1
fi

if [[ ! -f "$KEY_PATH" ]]; then
  echo "Developer key not found at: $KEY_PATH" >&2
  exit 1
fi

/bin/mkdir -p "$(dirname "$OUTPUT_PATH")"

"$SDK_BIN/monkeyc" \
  -f "$ROOT_DIR/monkey.jungle" \
  -d fr265 \
  -y "$KEY_PATH" \
  -o "$OUTPUT_PATH" \
  -w

echo "Built: $OUTPUT_PATH"

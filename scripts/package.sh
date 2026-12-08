#!/bin/zsh

# Build the signed release .iq package for Connect IQ Store submission.
# The .iq contains release binaries for every product in manifest.xml
# (currently fr265). Upload it via the developer dashboard:
#   https://apps.garmin.com/developer/dashboard

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SDK_BIN="${CIQ_SDK_BIN:-$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.2.0-2026-06-09-92a1605b2/bin}"
KEY_PATH="${1:-$HOME/Documents/developer_key}"
OUTPUT_PATH="${2:-$ROOT_DIR/bin/OfflineNotes.iq}"

if [[ ! -x "$SDK_BIN/monkeyc" ]]; then
  echo "Garmin SDK not found at: $SDK_BIN" >&2
  exit 1
fi

if [[ ! -f "$KEY_PATH" ]]; then
  echo "Developer key not found at: $KEY_PATH" >&2
  exit 1
fi

/bin/mkdir -p "$(dirname "$OUTPUT_PATH")"

# -e exports a release .iq package (all compatible products) instead of a
# single-device .prg debug build. Unit-test code is excluded automatically.
"$SDK_BIN/monkeyc" \
  -e \
  -f "$ROOT_DIR/monkey.jungle" \
  -o "$OUTPUT_PATH" \
  -y "$KEY_PATH" \
  -w

echo "Packaged: $OUTPUT_PATH"

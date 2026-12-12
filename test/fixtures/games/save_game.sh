#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <game_id>" >&2
    exit 1
fi

GAME_ID="$1"
OUTPUT_DIR="./"
OUTPUT_FILE="${OUTPUT_DIR}/${GAME_ID}.json"
TMP_FILE="${OUTPUT_FILE}.tmp"
URL="https://lichess.org/game/export/${GAME_ID}?evals=1&clocks=1&moves=1"

# Create the output directory if it does not exist
mkdir -p "$OUTPUT_DIR"

# Download the raw JSON using the Accept header
if curl --silent --show-error --fail \
    -H "Accept: application/json" \
    "$URL" \
    -o "$TMP_FILE"; then
    mv "$TMP_FILE" "$OUTPUT_FILE"
    echo "✅ JSON saved to: $OUTPUT_FILE"
else
    rm -f "$TMP_FILE"
    echo "❌ Failed to download game: $URL" >&2
    exit 1
fi

#!/usr/bin/env bash
# Renders the Play Store graphics from the SVG sources in assets/icon/.
#
# Usage: tool/render_graphics.sh
# Needs rsvg-convert and ImageMagick (convert).
#
# - icon.png: 512x512, 32-bit PNG (Play hi-res icon, full-bleed square).
# - featureGraphic.png: 1024x500, 24-bit PNG without alpha, per language.
# To change the feature graphic text, edit design/make_feature_graphic.py
# and run it first (it needs Inter and fontTools).
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

render_icon() {
  rsvg-convert -w 512 -h 512 "$root/assets/icon/icon.svg" -o "$tmp/icon.png"
  convert "$tmp/icon.png" -alpha on PNG32:"$1"
}

render_feature() {
  rsvg-convert -w 1024 -h 500 "$root/design/feature_graphic_$1.svg" -o "$tmp/feature.png"
  convert "$tmp/feature.png" -background '#1E3A2F' -alpha remove -alpha off PNG24:"$2"
}

for pair in "en:en-US" "es:es-ES"; do
  lang="${pair%%:*}"
  locale="${pair#*:}"
  out="$root/fastlane/metadata/android/$locale/images"
  mkdir -p "$out"
  render_icon "$out/icon.png"
  render_feature "$lang" "$out/featureGraphic.png"
  echo "rendered $out"
done

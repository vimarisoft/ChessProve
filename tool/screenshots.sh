#!/usr/bin/env bash
# Guided screenshot capture for the store listing and the README.
#
# Usage: tool/screenshots.sh <es|en> <phone|tablet>
#
# Run it once per language and device, with one emulator running (or set
# ANDROID_SERIAL to pick one). For each screen it asks you to open it in the
# app, then captures it into the fastlane folder of that language.
# It forces dark mode and a clean status bar (demo mode) while it runs.
set -euo pipefail

lang="${1:-}"
device="${2:-}"

case "$lang" in
  es) locale="es-ES" ;;
  en) locale="en-US" ;;
  *) echo "Usage: $0 <es|en> <phone|tablet>"; exit 1 ;;
esac

case "$device" in
  phone)
    folder="phoneScreenshots"
    screens=(
      "01_home|Home"
      "02_import|Import screen, with a placeholder user name typed (do not import)"
      "03_games|Games list"
      "04_review_list|Blunder Review, list"
      "05_review_detail|Blunder Review, detail of one blunder"
      "06_blunder_trainer|Blunder Trainer, an exercise"
      "07_habit_trainer|Habit Trainer"
      "08_stats|Statistics, first screen"
    )
    ;;
  tablet)
    folder="tenInchScreenshots"
    screens=(
      "09_review_master_detail|Blunder Review, list and detail side by side"
      "10_stats_2|Statistics, second screen"
    )
    ;;
  *) echo "Usage: $0 <es|en> <phone|tablet>"; exit 1 ;;
esac

out="fastlane/metadata/android/$locale/images/$folder"
mkdir -p "$out"

demo() {
  adb shell am broadcast -a com.android.systemui.demo "$@" >/dev/null
}

start_clean_ui() {
  adb shell cmd uimode night yes >/dev/null
  adb shell settings put global sysui_demo_allowed 1
  demo -e command enter
  demo -e command clock -e hhmm 1200
  demo -e command battery -e level 100 -e plugged false
  demo -e command network -e wifi show -e level 4
  demo -e command network -e mobile hide
  demo -e command notifications -e visible false
}

# Restores the status bar and lets the emulator pick the theme again.
stop_clean_ui() {
  demo -e command exit || true
  adb shell cmd uimode night auto >/dev/null || true
}

adb get-state >/dev/null
trap stop_clean_ui EXIT
start_clean_ui

echo "Capturing $device screenshots for $locale into $out"
echo "Enter = capture, s = skip, q = quit"

for entry in "${screens[@]}"; do
  name="${entry%%|*}"
  description="${entry#*|}"
  read -r -p "[$name] Open: $description > " answer
  case "$answer" in
    q) break ;;
    s) continue ;;
  esac
  adb exec-out screencap -p > "$out/$name.png"
  echo "  saved $out/$name.png"
done
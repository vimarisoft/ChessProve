#!/usr/bin/env bash
# Builds the signed release bundle and APKs. The keystore password is checked
# before the long build, and the outputs are verified afterwards (no Lichess
# token inside, signed with the upload key). Files to publish go to dist/.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

PROPERTIES=android/key.properties
VERSION=$(sed -n 's/^version: *\([^+ ]*\).*/\1/p' pubspec.yaml)
AAB=build/app/outputs/bundle/release/app-release.aab
APK_DIR=build/app/outputs/flutter-apk
APK_ABIS=(arm64-v8a armeabi-v7a)

fail() { echo "ERROR: $*" >&2; exit 1; }
property() { sed -n "s/^$1=//p" "$PROPERTIES" | head -n 1; }
normalize() { tr -d ': ' | tr 'A-F' 'a-f'; }

find_apksigner() {
  command -v apksigner && return 0
  local sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
  if [ -z "$sdk" ]; then
    sdk=$(flutter config --machine 2>/dev/null \
      | sed -n 's/.*"android-sdk": *"\([^"]*\)".*/\1/p')
  fi
  [ -n "$sdk" ] || sdk="$HOME/Android/Sdk"
  ls "$sdk"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -n 1 || true
}

# Fails if a Lichess token is found inside an APK or AAB.
check_no_token() {
  local file=$1 dir matches
  dir=$(mktemp -d)
  unzip -q "$file" -d "$dir"
  matches=$(grep -raoE '(^|[^A-Za-z0-9])lip_[A-Za-z0-9]{16,}' "$dir" \
    | head -n 3 || true)
  rm -rf "$dir"
  [ -z "$matches" ] || fail "Possible Lichess token in $file: $matches"
}

check_apk_signature() {
  local apk=$1 digest
  "$APKSIGNER" verify "$apk" || fail "Invalid signature: $apk"
  digest=$("$APKSIGNER" verify --print-certs "$apk" \
    | sed -n 's/^Signer #1 certificate SHA-256 digest: //p' | head -n 1)
  [ "$digest" = "$EXPECTED" ] || fail "$apk is not signed with the upload key"
}

check_aab_signature() {
  local digest
  jarsigner -verify "$AAB" >/dev/null || fail "Invalid signature: $AAB"
  digest=$(keytool -J-Duser.language=en -printcert -jarfile "$AAB" \
    | sed -n 's/^[[:space:]]*SHA256:[[:space:]]*//p' | head -n 1 | normalize)
  [ "$digest" = "$EXPECTED" ] || fail "$AAB is not signed with the upload key"
}

# --- Checks before the long build ------------------------------------------
[ -f "$PROPERTIES" ] || fail "$PROPERTIES not found"
STORE_FILE=$(property storeFile)
KEY_ALIAS=$(property keyAlias)
# Relative paths are resolved from android/app, as Gradle does.
case "$STORE_FILE" in /*) ;; *) STORE_FILE="android/app/$STORE_FILE" ;; esac
[ -f "$STORE_FILE" ] || fail "Keystore not found: $STORE_FILE"

APKSIGNER=$(find_apksigner)
[ -n "$APKSIGNER" ] || fail "apksigner not found (set ANDROID_HOME)"

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "WARNING: uncommitted changes in the working tree." >&2
fi
[ "$(git describe --tags --exact-match 2>/dev/null)" = "v$VERSION" ] \
  || echo "WARNING: HEAD is not tagged v$VERSION." >&2

for attempt in 1 2 3; do
  read -rsp "Keystore password: " CHESSPROVE_STORE_PASSWORD
  echo
  export CHESSPROVE_STORE_PASSWORD
  if keytool -list -keystore "$STORE_FILE" -storetype PKCS12 \
      -alias "$KEY_ALIAS" -storepass:env CHESSPROVE_STORE_PASSWORD \
      >/dev/null 2>&1; then
    break
  fi
  echo "Wrong password." >&2
  [ "$attempt" -lt 3 ] || exit 1
done

# SHA-256 fingerprint of the upload certificate, to compare with the outputs.
EXPECTED=$(keytool -J-Duser.language=en -list -v -keystore "$STORE_FILE" \
  -storetype PKCS12 -alias "$KEY_ALIAS" \
  -storepass:env CHESSPROVE_STORE_PASSWORD \
  | sed -n 's/^[[:space:]]*SHA256:[[:space:]]*//p' | head -n 1 | normalize)
[ -n "$EXPECTED" ] || fail "Could not read the certificate fingerprint"

# --- Build ------------------------------------------------------------------
flutter build appbundle --release
flutter build apk --release --split-per-abi \
  --target-platform android-arm64,android-arm

# --- Verify and collect -----------------------------------------------------
check_aab_signature
check_no_token "$AAB"

rm -rf dist
mkdir dist
cp "$AAB" "dist/chessprove-$VERSION.aab"
for abi in "${APK_ABIS[@]}"; do
  apk="$APK_DIR/app-$abi-release.apk"
  check_apk_signature "$apk"
  check_no_token "$apk"
  cp "$apk" "dist/chessprove-$VERSION-$abi.apk"
done
(cd dist && sha256sum ./*.apk > SHA256SUMS.txt)

echo "OK: signatures and token check passed. Files in dist/:"
ls -1 dist
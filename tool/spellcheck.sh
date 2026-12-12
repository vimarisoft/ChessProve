#!/usr/bin/env bash
# Runs cspell with the words, ignore paths and overrides stored in
# .vscode/settings.json, so the editor, the pre-commit hook and CI agree.
# Usage: tool/spellcheck.sh [file...]   (no arguments: every tracked file)
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

CONFIG=".cspell.generated.json"
trap 'rm -f "$CONFIG"' EXIT

# Local tooling, ignored by git; installed only once.
[ -d node_modules/cspell ] || npm install --no-save --no-package-lock --silent \
  cspell @cspell/dict-es-es json5

# settings.json is JSONC, so it is parsed with json5.
node -e '
  const fs = require("fs");
  const s = require("json5").parse(fs.readFileSync(".vscode/settings.json", "utf8"));
  const config = {
    version: "0.2",
    import: ["@cspell/dict-es-es/cspell-ext.json"],
    language: s["cSpell.language"] ?? "en",
    words: s["cSpell.words"] ?? [],
    ignorePaths: s["cSpell.ignorePaths"] ?? [],
    overrides: s["cSpell.overrides"] ?? [],
  };
  if (config.words.length === 0) throw new Error("No cSpell.words found");
  fs.writeFileSync(process.argv[1], JSON.stringify(config, null, 2));
' "$CONFIG"

CSPELL=(node_modules/.bin/cspell --no-progress --no-summary --no-must-find-files
  --config "$CONFIG")

if [ "$#" -gt 0 ]; then
  printf '%s\0' "$@" | xargs -0 "${CSPELL[@]}"
else
  git ls-files -z | xargs -0 "${CSPELL[@]}"
fi
#!/bin/sh
# Parse every .ei file of an eider-lang checkout or an Eider toolchain; fail on any ERROR or
# MISSING node.
#
#   scripts/check-eider-lang.sh [DIR]
#
# DIR is an eider-lang checkout or a toolchain directory. Without it, the toolchain `eider`
# would use (eider-lang's docs/site/tooling/eider.md): $EIDER_TOOLCHAIN, else `eider toolchain
# show --json` (the installed toolchain for this grammar's series, else eider's default: its
# core/ and std/, and compiler/ in the releases that ship it); else exit 2, saying to install
# eider.
#
# This is the guard that keeps the grammar in step with the language: eider-lang's
# scripts/check-tools.sh (a leg of its scripts/verify.sh) runs it on that checkout, so a
# syntax change that the grammar doesn't parse fails there.
#
# Skipped: target/, .claude/ (agent worktrees), deps/, vendor/ and node_modules/, and the
# files that are meant not to parse, by eider-lang's naming conventions (no compiler needed):
#
#   compiler/tests/lex/, compiler/tests/parse/   the lexer's and parser's error fixtures
#   compiler/tests/lex_ok/                        token streams for the lexer, not programs
#   a first line `// expect: E0001|E0302|E0402`  compile-fail cases whose error is the
#                                                 front end's (a syntax error, `inout` in a
#                                                 type, `null`)
#   bad_parse.ei                                  helper modules that don't parse, imported
#                                                 by those cases
#   compiler/tests/check/multi/X.ei               when its recorded diagnostics
#                                                 (tests/expected/.../X.check.json) have E0001
#
# The tree-sitter CLI: `tree-sitter` on PATH, else this repo's node_modules/.bin (npm
# install), else `npx tree-sitter-cli` from the npm cache (offline). Exits 0 when every
# file parses cleanly, 1 when one doesn't (listing them), 2 when the checkout or the CLI is
# missing. VERBOSE=1 lists the skipped files.
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
dir=${1:-${EIDER_TOOLCHAIN:-}}
if [ -z "$dir" ]; then
  command -v eider >/dev/null 2>&1 || {
    echo "check-eider-lang: no directory given, no EIDER_TOOLCHAIN and no \`eider\` on the PATH: install eider (gh release download --repo eider-lang/eider-lang --pattern install.sh && sh install.sh --toolchain), or pass an eider-lang checkout" >&2
    exit 2
  }
  shown=$(cd "$here" && eider toolchain show --json 2>/dev/null)
  dir=$(printf '%s\n' "$shown" | sed -n 's/^{.*"path":"\([^"]*\)".*/\1/p')
  [ -n "$dir" ] || {
    echo "check-eider-lang: eider found no toolchain: $(printf '%s\n' "$shown" | sed -n 's/^{"error":"\(.*\)"}$/\1/p' | sed 's/\\"/"/g')" >&2
    exit 2
  }
fi
eider=$(cd "$dir" 2>/dev/null && pwd -P) || {
  echo "check-eider-lang: no directory $dir" >&2
  exit 2
}
[ -f "$eider/core/prelude.ei" ] || { echo "check-eider-lang: $eider is neither an eider-lang checkout nor an Eider toolchain (no core/prelude.ei)" >&2; exit 2; }
# the keywords and primitive types are the compiler's (scripts/gen-lexicon.sh)
if [ -f "$eider/compiler/intern.ei" ]; then
  sh "$here/scripts/gen-lexicon.sh" --check "$eider" || exit 1
fi

if command -v tree-sitter >/dev/null 2>&1 && tree-sitter --version >/dev/null 2>&1; then
  ts=tree-sitter
elif [ -x "$here/node_modules/.bin/tree-sitter" ] && "$here/node_modules/.bin/tree-sitter" --version >/dev/null 2>&1; then
  ts=$here/node_modules/.bin/tree-sitter
elif command -v npx >/dev/null 2>&1 && npx --offline --yes tree-sitter-cli@0.27.1 --version >/dev/null 2>&1; then
  ts="npx --offline --yes tree-sitter-cli@0.27.1"
else
  echo "check-eider-lang: no tree-sitter CLI (npm install in $here, or put tree-sitter on PATH)" >&2
  exit 2
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

find "$eider" \( -path "$eider/target" -o -path "$eider/.claude" -o -name deps -o -name vendor \
  -o -name node_modules -o -name .git \) -prune -o -name '*.ei' -type f -print | sort > "$tmp/all"

: > "$tmp/skip"
while read -r f; do
  rel=${f#"$eider"/}
  case "$rel" in
    compiler/tests/lex/*|compiler/tests/parse/*|compiler/tests/lex_ok/*) echo "$f" >> "$tmp/skip"; continue ;;
  esac
  case "$(basename "$f")" in
    bad_parse.ei) echo "$f" >> "$tmp/skip"; continue ;;
  esac
  if head -1 "$f" | grep -qE '^// expect: *E0(001|302|402)\b'; then
    echo "$f" >> "$tmp/skip"
    continue
  fi
  case "$rel" in
    compiler/tests/check/multi/*.ei)
      j="$eider/tests/expected/${rel%.ei}.check.json"
      if [ -f "$j" ] && grep -q '"E0001"' "$j"; then echo "$f" >> "$tmp/skip"; fi ;;
  esac
done < "$tmp/all"
comm -23 "$tmp/all" "$tmp/skip" > "$tmp/files"

# --quiet prints one line per file with a problem: "<path>  Parse: ... (ERROR [r, c] - ...)"
(cd "$here" && $ts parse -p "$here" --paths "$tmp/files" --quiet > "$tmp/out" 2> "$tmp/err")
code=$?
grep -E '\((ERROR|MISSING)' "$tmp/out" | sed -E 's/[[:space:]]+Parse:.*\((ERROR|MISSING)/\t(\1/' > "$tmp/bad"
if [ ! -s "$tmp/bad" ] && [ "$code" != 0 ] && [ "$code" != 1 ]; then
  echo "check-eider-lang: tree-sitter parse failed (exit $code):" >&2
  grep -v 'parser directories\|init-config\|configuration file\|language grammars' "$tmp/err" | head -20 >&2
  exit 2
fi

nfiles=$(wc -l < "$tmp/files")
nskip=$(wc -l < "$tmp/skip")
nbad=$(wc -l < "$tmp/bad")
if [ "${VERBOSE:-}" = 1 ]; then
  sed "s|^$eider/|  skipped |" "$tmp/skip"
fi
if [ "$nbad" -gt 0 ]; then
  echo "FAIL tree-sitter-eider: $nbad of $nfiles files in $eider have ERROR or MISSING nodes ($nskip meant not to parse were skipped):"
  sed "s|^$eider/|  |" "$tmp/bad"
  exit 1
fi
echo "ok   tree-sitter-eider: $nfiles files in $eider parse without ERROR or MISSING nodes ($nskip meant not to parse were skipped)"

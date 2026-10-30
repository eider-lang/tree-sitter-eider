#!/bin/sh
# Parse every .ei file of an eider-lang checkout and report ERROR/MISSING nodes.
#
# Usage: scripts/check-repo.sh [EIDER_LANG_DIR]   (default: ../eider-lang)
#
# Files are split into "valid" and "invalid" (the compiler's lex/parse error fixtures).
# The oracle is the compiler itself: `eiderc parse FILE` (from $EIDERC, or
# EIDER_LANG_DIR/target/eiderc when it has been built). Without it, a file counts as invalid
# when it lives in compiler/tests/{lex,parse}/ or starts with an `// expect:` line naming a
# front-end error (E0001, E0302, E0402).
#
# Exits 1 when any valid file has an ERROR or MISSING node. Invalid files are only counted
# (a grammar that flags them too is the better grammar, but it's not required).
# Set VERBOSE=1 to list every invalid file and whether the grammar flagged it.
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
eider=$(cd "${1:-$here/../eider-lang}" && pwd) || exit 2
ts="npx --prefix $here tree-sitter"
eiderc=${EIDERC:-$eider/target/eiderc}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

find "$eider" -name '*.ei' -not -path "$eider/target/*" -not -path "$eider/.claude/*" \
  -not -path '*/deps/*' | sort > "$tmp/all"

# tree-sitter prints one summary line per file with a problem: "<path> Parse: ... (ERROR ...)"
(cd "$here" && $ts parse -p "$here" --paths "$tmp/all" --quiet 2>/dev/null) |
  grep -E '\((ERROR|MISSING)' | awk '{print $1}' | sort -u > "$tmp/flagged"

: > "$tmp/invalid"
if [ -x "$eiderc" ]; then
  oracle="eiderc parse ($eiderc)"
  while read -r f; do
    "$eiderc" parse "$f" >/dev/null 2>&1 || echo "$f" >> "$tmp/invalid"
  done < "$tmp/all"
else
  oracle="path/expect-line heuristic (no eiderc)"
  while read -r f; do
    case "$f" in
      "$eider"/compiler/tests/lex/*|"$eider"/compiler/tests/parse/*) echo "$f" >> "$tmp/invalid"; continue ;;
    esac
    head -1 "$f" | grep -qE '^// expect: *E0(001|302|402)' && echo "$f" >> "$tmp/invalid"
  done < "$tmp/all"
fi
sort -u -o "$tmp/invalid" "$tmp/invalid"
comm -23 "$tmp/all" "$tmp/invalid" > "$tmp/valid"

total=$(wc -l < "$tmp/all")
nvalid=$(wc -l < "$tmp/valid")
ninvalid=$(wc -l < "$tmp/invalid")
comm -12 "$tmp/valid" "$tmp/flagged" > "$tmp/valid_bad"
comm -12 "$tmp/invalid" "$tmp/flagged" > "$tmp/invalid_flagged"
nbad=$(wc -l < "$tmp/valid_bad")
nflag=$(wc -l < "$tmp/invalid_flagged")

echo "eider-lang: $eider"
echo "oracle:     $oracle"
echo "files:      $total"
echo "valid:      $nvalid, error-free: $((nvalid - nbad)), with ERROR/MISSING: $nbad"
echo "invalid:    $ninvalid (compiler rejects them), flagged by the grammar: $nflag"
if [ "${VERBOSE:-}" = 1 ]; then
  while read -r f; do
    if grep -qxF "$f" "$tmp/flagged"; then echo "  flagged     ${f#$eider/}"; else echo "  not flagged ${f#$eider/}"; fi
  done < "$tmp/invalid"
fi
if [ "$nbad" -gt 0 ]; then
  echo "valid files with errors:"
  sed "s|^$eider/|  |" "$tmp/valid_bad"
  exit 1
fi

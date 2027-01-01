#!/bin/sh
# The conformance check: every .ei file of an eider-lang checkout that the compiler's own
# parser accepts must parse here without an ERROR or MISSING node (eider-lang #208).
#
#   scripts/check-repo.sh [EIDER_LANG_DIR]
#
# The grammar's rules are written by hand (the compiler's parser is recursive descent, so
# there is nothing to generate them from). This check is what keeps them in step with the
# compiler: a construct the compiler parses and the grammar does not fails here.
#
# EIDER_LANG_DIR: the argument, else $EIDER_LANG, else ../eider-lang next to this repository.
# With no argument and no checkout found, the check is skipped: it says so and exits 0
# (`npm test` runs it that way). A directory that is given but is no checkout is exit 2.
#
# Files: std/, core/, compiler/*.ei, compiler/tests/, packages/, examples/ and tests/
# (not target/, deps/, vendor/, node_modules/ or .claude/ inside them).
#
# Left out, because they are meant not to parse:
#   - a file whose first line is `// expect: E00NN ...` (E0001..E0099 are the syntax errors);
#   - a file the compiler's parser rejects: `eiderc parse FILE` exits non-zero. The compiler
#     is $EIDERC, else EIDER_LANG_DIR/target/eiderc. This script never builds it.
# Without a compiler, the fixtures are found by eider-lang's conventions instead
# (compiler/tests/{lex,parse,lex_ok}/, bad_parse.ei, a first line `// expect: E0302|E0402`),
# and the result says that the compiler was not asked.
#
# A file the compiler rejects that is not marked as a syntax-error test is listed as a note:
# with a compiler older than the checkout's source, new syntax lands there and goes unchecked.
#
# Exit: 0 every accepted file parses cleanly (or the check was skipped), 1 some do not (they
# are listed with the first bad node), 2 no checkout at the given path, no tree-sitter CLI,
# or the CLI stopped before it had parsed every file.
# VERBOSE=1 also lists the files left out and whether the grammar flags them too.
set -u
here=$(cd "$(dirname "$0")/.." && pwd)

if [ $# -gt 0 ]; then
  dir=$1
elif [ -n "${EIDER_LANG:-}" ]; then
  dir=$EIDER_LANG
elif [ -f "$here/../eider-lang/core/prelude.ei" ]; then
  dir=$here/../eider-lang
else
  echo "skip: conformance check: no eider-lang checkout (pass its path, set EIDER_LANG, or clone it to $(dirname "$here")/eider-lang)"
  exit 0
fi
eider=$(cd "$dir" 2>/dev/null && pwd -P) || { echo "check-repo: no directory $dir" >&2; exit 2; }
[ -f "$eider/core/prelude.ei" ] && [ -d "$eider/compiler" ] || {
  echo "check-repo: $eider is not an eider-lang checkout (no core/prelude.ei and compiler/)" >&2
  exit 2
}

# The CLI's own binary when npm installed it: the `tree-sitter` wrapper of node_modules/.bin
# exits 0 when the binary is killed, which would hide a parser that hangs or crashes.
if [ -x "$here/node_modules/tree-sitter-cli/tree-sitter" ]; then
  ts=$here/node_modules/tree-sitter-cli/tree-sitter
elif command -v tree-sitter >/dev/null 2>&1 && tree-sitter --version >/dev/null 2>&1; then
  ts=tree-sitter
elif command -v npx >/dev/null 2>&1 && npx --offline --yes tree-sitter-cli@0.27.1 --version >/dev/null 2>&1; then
  ts="npx --offline --yes tree-sitter-cli@0.27.1"
else
  echo "check-repo: no tree-sitter CLI (npm install in $here, or put tree-sitter on PATH)" >&2
  exit 2
fi

eiderc=${EIDERC:-$eider/target/eiderc}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

{
  find "$eider/compiler" -maxdepth 1 -name '*.ei' -type f -print
  for d in std core compiler/tests packages examples tests; do
    [ -d "$eider/$d" ] || continue
    find "$eider/$d" \( -name target -o -name deps -o -name vendor -o -name node_modules \
      -o -name .claude -o -name .git \) -prune -o -name '*.ei' -type f -print
  done
} | sort -u > "$tmp/all"

# marked: syntax-error tests by their first line. rejected: what the compiler's parser refuses.
: > "$tmp/marked"
: > "$tmp/rejected"
while read -r f; do
  if head -1 "$f" | grep -qE '^// expect: *E00[0-9][0-9]([^0-9]|$)'; then
    echo "$f" >> "$tmp/marked"
  fi
done < "$tmp/all"
if [ -x "$eiderc" ]; then
  parser="eiderc parse ($eiderc, $("$eiderc" --version 2>/dev/null | head -1))"
  comm -23 "$tmp/all" "$tmp/marked" > "$tmp/ask"
  while read -r f; do
    "$eiderc" parse "$f" >/dev/null 2>&1 </dev/null || echo "$f" >> "$tmp/rejected"
  done < "$tmp/ask"
else
  parser="none (no compiler at $eiderc): fixtures by path and first line only"
  while read -r f; do
    case "${f#"$eider"/}" in
      compiler/tests/lex/*|compiler/tests/parse/*|compiler/tests/lex_ok/*|*/bad_parse.ei)
        echo "$f" >> "$tmp/rejected"; continue ;;
    esac
    if head -1 "$f" | grep -qE '^// expect: *E0(302|402)([^0-9]|$)'; then echo "$f" >> "$tmp/rejected"; fi
  done < "$tmp/all"
fi
sort -u "$tmp/marked" "$tmp/rejected" > "$tmp/skip"
comm -23 "$tmp/all" "$tmp/skip" > "$tmp/files"
nfiles=$(wc -l < "$tmp/files" | tr -d ' ')
[ "$nfiles" -gt 0 ] || { echo "check-repo: no .ei files to parse in $eider" >&2; exit 2; }

# --quiet prints one line per file with a problem: "<path>  Parse: ... (ERROR [r, c] - ...)";
# --stat ends with "Total parses: N; ...", which shows that the CLI got through every file.
(cd "$here" && $ts parse -p "$here" --paths "$tmp/files" --quiet --stat > "$tmp/out" 2> "$tmp/err")
code=$?
parsed=$(sed -n 's/^Total parses: \([0-9][0-9]*\);.*/\1/p' "$tmp/out" | tail -1)
if [ "${parsed:-0}" != "$nfiles" ]; then
  echo "check-repo: tree-sitter parse stopped early (exit $code): ${parsed:-0} of $nfiles files parsed" >&2
  last=$(grep -E 'Parse:' "$tmp/out" | tail -1 | awk '{print $1}')
  [ -z "$last" ] || echo "  the last file it reported: $last (a file after it may hang or crash the parser)" >&2
  grep -v 'parser directories\|init-config\|configuration file\|language grammars' "$tmp/err" | head -20 >&2
  exit 2
fi
grep -E '\((ERROR|MISSING)' "$tmp/out" | sed -E 's/[[:space:]]+Parse:.*\((ERROR|MISSING)/\t(\1/' | sort > "$tmp/bad"
nbad=$(wc -l < "$tmp/bad" | tr -d ' ')

nmarked=$(wc -l < "$tmp/marked" | tr -d ' ')
nrej=$(wc -l < "$tmp/rejected" | tr -d ' ')
# rejected files that nothing marks as a syntax-error test
grep -vE '/compiler/tests/(lex|parse|lex_ok)/|/bad_parse\.ei$' "$tmp/rejected" > "$tmp/unmarked"
nun=$(wc -l < "$tmp/unmarked" | tr -d ' ')

echo "eider-lang: $eider"
echo "compiler:   $parser"
echo "files:      $(wc -l < "$tmp/all" | tr -d ' ') in std, core, compiler, packages, examples and tests"
echo "left out:   $nmarked with a first line \`// expect: E00NN\`, $nrej more that the compiler's parser rejects"
if [ "$nun" -gt 0 ]; then
  echo "note:       $nun of the rejected files are outside compiler/tests/{lex,parse,lex_ok} and have no \`// expect: E00NN\` line:"
  sed "s|^$eider/|  |" "$tmp/unmarked"
fi
if [ "${VERBOSE:-}" = 1 ]; then
  # does the grammar flag what was left out? (it need not)
  (cd "$here" && $ts parse -p "$here" --paths "$tmp/skip" --quiet 2>/dev/null) |
    grep -E '\((ERROR|MISSING)' | awk '{print $1}' | sort -u > "$tmp/flagged"
  while read -r f; do
    if grep -qxF "$f" "$tmp/flagged"; then echo "  left out, flagged     ${f#"$eider"/}"; else echo "  left out, not flagged ${f#"$eider"/}"; fi
  done < "$tmp/skip"
fi
if [ "$nbad" -gt 0 ]; then
  echo "FAIL tree-sitter-eider conformance: $nbad of $nfiles files the compiler accepts have ERROR or MISSING nodes:"
  sed "s|^$eider/|  |" "$tmp/bad"
  exit 1
fi
echo "ok   tree-sitter-eider conformance: $nfiles files the compiler accepts parse without ERROR or MISSING nodes"

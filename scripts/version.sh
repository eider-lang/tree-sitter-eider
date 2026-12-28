#!/bin/sh
# tree-sitter-eider's version: VERSION, MAJOR.MINOR.PATCH (CHANGELOG.md).
#
#   scripts/version.sh            print the version
#   scripts/version.sh check      VERSION, package.json, package-lock.json (the package's own
#                                 two entries), tree-sitter.json (metadata.version) and
#                                 src/parser.c (the generated parser's metadata) agree
#   scripts/version.sh sync       write VERSION into the others
#
# The grammar ships with the Eider toolchain (eider-lang's docs/site/tooling/releases.md):
# its MAJOR.MINOR is always the toolchain's, the language it parses, and its PATCH its own.
# eider-lang's `scripts/version.sh bump` writes VERSION here and runs `sync`; its
# scripts/check-tools.sh runs `check`. POSIX sh, sed and awk only (no node needed).
cd "$(dirname "$0")/.." || exit 1
v=$(tr -d ' \n' < VERSION 2>/dev/null)
echo "$v" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || { echo "version.sh: VERSION must be MAJOR.MINOR.PATCH, not \`$v\`" >&2; exit 1; }
# package.json: the top-level "version" (two-space indent)
of_package() { sed -n 's/^  "version": "\(.*\)",*$/\1/p' package.json; }
# package-lock.json: the top-level "version" and the one of packages."" (the package itself)
of_lock() {
  awk '/^  "version": "/ { v = $0; sub(/^  "version": "/, "", v); sub(/".*/, "", v); print v }
       /^    "": \{/ { own = 1 } own && /^      "version": "/ { v = $0; sub(/^      "version": "/, "", v); sub(/".*/, "", v); print v; own = 0 }' package-lock.json
}
# tree-sitter.json: metadata.version
of_ts() { awk '/^  "metadata": \{/ { m = 1 } m && /^    "version": "/ { v = $0; sub(/^    "version": "/, "", v); sub(/".*/, "", v); print v; m = 0 }' tree-sitter.json; }
# src/parser.c: .major_version, .minor_version and .patch_version of the language's metadata,
# which `tree-sitter generate` takes from tree-sitter.json
of_parser() { awk '/^ *\.(major|minor|patch)_version = [0-9]+,/ { x = $3; sub(/,.*/, "", x); v = v (n++ ? "." : "") x } END { if (n) print v }' src/parser.c; }
case "${1:-}" in
  "") echo "$v" ;;
  check)
    bad=0
    want() {
      [ -n "$2" ] || { echo "FAIL tree-sitter-eider version: no version found in $1" >&2; bad=1; return; }
      for x in $2; do [ "$x" = "$v" ] || { echo "FAIL tree-sitter-eider version: $1 says \`$x\`, VERSION says $v" >&2; bad=1; }; done
    }
    want package.json "$(of_package)"
    want package-lock.json "$(of_lock)"
    [ "$(of_lock | wc -l)" = 2 ] || { echo "FAIL tree-sitter-eider version: package-lock.json should have the package's version twice" >&2; bad=1; }
    want tree-sitter.json "$(of_ts)"
    want src/parser.c "$(of_parser)"
    [ $bad = 0 ] && echo "ok   tree-sitter-eider $v (VERSION, package.json, package-lock.json, tree-sitter.json, src/parser.c)"
    exit $bad ;;
  sync)
    rewrite() { awk -v v="$v" "$2" "$1" > "$1.tmp" && mv "$1.tmp" "$1"; }
    rewrite package.json '/^  "version": "/ { sub(/"version": "[^"]*"/, "\"version\": \"" v "\"") } { print }'
    rewrite package-lock.json '/^  "version": "/ { sub(/"version": "[^"]*"/, "\"version\": \"" v "\"") }
      /^    "": \{/ { own = 1 } own && /^      "version": "/ { sub(/"version": "[^"]*"/, "\"version\": \"" v "\""); own = 0 } { print }'
    rewrite tree-sitter.json '/^  "metadata": \{/ { m = 1 } m && /^    "version": "/ { sub(/"version": "[^"]*"/, "\"version\": \"" v "\""); m = 0 } { print }'
    rewrite src/parser.c 'BEGIN { split(v, p, "."); k["major"] = p[1]; k["minor"] = p[2]; k["patch"] = p[3] }
      match($0, /^ *\.(major|minor|patch)_version = /) { w = $1; sub(/^\./, "", w); sub(/_version$/, "", w); print substr($0, 1, RLENGTH) k[w] ","; next } { print }'
    exec sh "$0" check ;;
  *) echo "usage: scripts/version.sh [check | sync]" >&2; exit 2 ;;
esac

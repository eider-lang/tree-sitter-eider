# tree-sitter-eider: development

Building and testing the grammar, the conformance check and versions. Installing it is in the [README](../README.md), what it covers in
[reference.md](reference.md).

## Building and testing

The tree-sitter CLI is a pinned dev dependency (`tree-sitter-cli` 0.27.1); nothing is installed
globally.

```sh
npm install                  # fetches the pinned CLI into node_modules/
npx tree-sitter generate     # grammar.js -> src/parser.c (committed)
npx tree-sitter test         # test/corpus/*.txt
npm test                     # the corpus, then the conformance check (scripts/check-repo.sh)
npx tree-sitter parse FILE.ei
npx tree-sitter highlight -p . FILE.ei
scripts/check-eider-lang.sh [path/to/eider-lang or toolchain]
scripts/check-repo.sh [path/to/eider-lang]    # the conformance check
scripts/gen-lexicon.sh [--check] [path/to/eider-lang or toolchain]
```

`scripts/gen-lexicon.sh` writes `lexicon.json` (the keywords, which `grammar.js` reads) and the primitive types
of `queries/highlights.scm` from the compiler's own tables (`compiler/intern.ei`, `compiler/types.ei`);
`--check` fails when they differ, and `scripts/check-eider-lang.sh` runs it. The grammar's rules are not generated:
the compiler's parser is hand-written recursive descent, so there is no declarative grammar to derive them from.

Without `npm install`, `npx tree-sitter-cli@0.27.1 <command>` does the same.

`scripts/check-eider-lang.sh` parses every `.ei` file of an eider-lang checkout or an Eider
toolchain and exits 1 on any `ERROR` or `MISSING` node. Without an argument it takes the
toolchain [`eider`](https://github.com/eider-lang/eider-lang/blob/main/docs/site/tooling/eider.md)
would use: `$EIDER_TOOLCHAIN` (a toolchain or a checkout), else `eider toolchain show` (the
installed release: its `core/` and `std/`, and `compiler/` in the releases that ship it);
with neither it exits 2 and says to install `eider` (eider-lang's `install.sh`). It needs no
compiler: the files meant not to parse are skipped by eider-lang's naming conventions
(`compiler/tests/{lex,parse,lex_ok}/`, a first line `// expect: E0001|E0302|E0402`,
`bad_parse.ei`, and `compiler/tests/check/multi` programs whose recorded diagnostics have
E0001); the script's header lists them. eider-lang's `scripts/check-tools.sh` runs it.

### The conformance check

`scripts/check-repo.sh` is the check that keeps the hand-written rules in step with the
compiler (eider-lang #208). It takes every `.ei` file of an eider-lang checkout in `std/`,
`core/`, `compiler/`, `packages/`, `examples/` and `tests/`, leaves out the files that are
meant not to parse, and fails if tree-sitter reports an `ERROR` or `MISSING` node in any of
the others.

```sh
scripts/check-repo.sh                      # $EIDER_LANG, else ../eider-lang
scripts/check-repo.sh path/to/eider-lang
VERBOSE=1 scripts/check-repo.sh            # also lists the files left out
```

A file is left out when its first line is `// expect: E00NN` (E0001 to E0099 are the syntax
errors), or when the compiler's parser rejects it: `eiderc parse FILE` exits non-zero. The
compiler is `$EIDERC`, else `target/eiderc` of the checkout. The script does not build it.
Without a compiler it falls back to eider-lang's naming conventions and says so.

The script lists the rejected files that are not marked as syntax-error tests. Read that
list when the compiler binary is older than the checkout: new syntax that the old binary
rejects is not checked.

Exit codes: 0 when every accepted file parses cleanly, 1 when one does not (the files are
listed with the first bad node), 2 when the path is not a checkout, there is no tree-sitter
CLI, or the CLI stopped before the last file. With no argument, no `EIDER_LANG` and no
`../eider-lang`, the check is skipped with a message and exits 0. `npm test` runs it that
way after the corpus.

## Version

`VERSION` holds the grammar's version, MAJOR.MINOR.PATCH (`CHANGELOG.md`). The grammar ships
with the Eider toolchain: its MAJOR.MINOR is always eider-lang's (the language it parses), its
PATCH its own, for grammar fixes between toolchain releases. `package.json`,
`package-lock.json` and `tree-sitter.json` carry the same version: `scripts/version.sh check`
says whether they agree (eider-lang's `scripts/check-tools.sh` runs it, and checks the
MAJOR.MINOR against eider-lang's `VERSION`), `scripts/version.sh sync` writes `VERSION` into
them. A release is cut from eider-lang (`scripts/version.sh bump`, `scripts/release.sh`, its
`docs/site/tooling/releases.md`).

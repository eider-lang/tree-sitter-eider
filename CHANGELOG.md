# Changelog

tree-sitter-eider's versions. The grammar ships with the Eider toolchain: its MAJOR.MINOR is
always the toolchain's (eider-lang's `VERSION`, the language it parses), its PATCH its own;
before 1.0 a MINOR may break compatibility. The release process is eider-lang's
`docs/site/tooling/releases.md`.

## 0.1.0

The first release, with Eider 0.1.0.

- A tree-sitter grammar for Eider following the self-hosted compiler's parser, lexer and
  AST, through eider-lang's docs/compiler.md C8.25; an external scanner; the generated
  `src/parser.c` committed, so building the parser needs only a C compiler.
- Queries: highlights, locals, injections, folds, indents, text objects.
- A test corpus (`test/corpus/`), `scripts/check-eider-lang.sh` (every `.ei` file of an
  eider-lang checkout parses; eider-lang's `scripts/check-tools.sh` runs it) and
  `scripts/check-repo.sh`.
- `VERSION` and `scripts/version.sh` (check, sync) for `package.json`,
  `package-lock.json` and `tree-sitter.json`.

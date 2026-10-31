# Changelog

tree-sitter-eider's versions. The grammar ships with the Eider toolchain: its MAJOR.MINOR is
always the toolchain's (eider-lang's `VERSION`, the language it parses), its PATCH its own;
before 1.0 a MINOR may break compatibility. The release process is eider-lang's
`docs/site/tooling/releases.md`.

## 0.1.1

Dotted imports (eider-lang issue #91, docs/compiler.md C8.26).

- `import` takes a dotted module path besides the quoted form: `import core.sys`,
  `import json`, `import std.encoding as enc`, `import std` (a package namespace), and
  groups `import std.{bytes, fs as files, encoding.base64}` (newlines and a trailing comma
  allowed inside the braces). Nodes: `import_declaration` with `path: (module_path
  (identifier)+)`, `alias:` and `group: (import_group (import_member path: alias:)+)`. The
  quoted form's tree is unchanged (`path: (string_literal)`).
- Qualified types take any number of qualifiers, for uses through a namespace:
  `std.strings.Builder`, `fn f(b: std.bytes.Buf) -> std.io.Error`
  (`scoped_type_identifier` with one `path:` field per qualifier).
- Queries: module path segments and member aliases highlight as `@module`, `as` in a group
  as `@keyword.import`; aliases (or the last segment) are import definitions in
  `locals.scm`; multi-line groups fold and indent.
- `test/corpus/imports.txt`.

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

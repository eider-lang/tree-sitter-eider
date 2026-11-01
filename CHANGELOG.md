# Changelog

tree-sitter-eider's versions. The grammar ships with the Eider toolchain: its MAJOR.MINOR is
always the toolchain's (eider-lang's `VERSION`, the language it parses), its PATCH its own;
before 1.0 a MINOR may break compatibility. The release process is eider-lang's
`docs/site/tooling/releases.md`.

## Unreleased

- Attributes (eider-lang docs/compiler.md, "C8.30"): `attr name { key: T = default }` is an
  `attr_declaration` (`attr` stays a name elsewhere); `@name`, `@name(key = value, flag)` and
  `@alias.name(...)` are `attribute` nodes before items and record fields and inside a
  variant; highlighted as `@attribute`.
- Comptime reflection (eider-lang docs/compiler.md, "C8.31"): `comptime for f in fields(T)`
  (`comptime_for_statement`, also as a call's argument), `comptime if`
  (`comptime_if_expression`), `x.[f]` (`field_at_expression`), `attr[A](x)` and
  `has_attr[A](x)` (`attr_expression`).

## 0.2.0

For Eider 0.2 (`eider = "0.2"`): eider-lang's 0.2 builds programs only through LLVM (clang
17 or newer; U23) and bootstraps the compiler from a WebAssembly seed (seed/eiderc.wasm; U24).
Nothing else changed.

## 0.1.2

`scripts/check-eider-lang.sh` without an argument checks the toolchain `eider` would use
(eider-lang#133): `$EIDER_TOOLCHAIN` (a toolchain directory or an eider-lang checkout), else
`eider toolchain show --json` (the installed release: its core/ and std/, and compiler/ in
the releases that ship it), else exit 2, saying to install `eider`. It accepts an Eider
toolchain as well as an eider-lang checkout (one with core/prelude.ei). `EIDER_LANG` and the
`../eider-lang` default are gone; eider-lang's check-tools.sh passes its checkout as the
argument, as before. No change to the grammar.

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

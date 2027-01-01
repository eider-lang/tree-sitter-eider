# Changelog

tree-sitter-eider's versions. The grammar ships with the Eider toolchain: its MAJOR.MINOR is
always the toolchain's (eider-lang's `VERSION`, the language it parses), its PATCH its own;
before 1.0 a MINOR may break compatibility. The release process is eider-lang's
`docs/site/tooling/releases.md`.

## 0.14.0

- **Breaking, for Eider 0.14:** a `visibility_modifier` is `private` or `internal`, also before a field, a method and a constant in an `impl`. They are
  ordinary names elsewhere. `pub` and `pub(pkg)` are errors, as in the compiler.

## 0.13.0

For Eider 0.13: the version and the `eider` series move to 0.13 with the toolchain; no source changes.

## 0.12.1

- A first line that starts with `#!` is accepted, as Eider 0.12.1 does, so a script is coloured like any other file.

## 0.12.0

- An attribute's argument may be a string alone: `@[deprecated("use open_file")]` (Eider 0.12).

## 0.11.1

- The generated parser's metadata has the grammar's version: `src/parser.c` still said 0.10.2. `scripts/version.sh` now checks and
  writes it with the others (#1).
- Licensed under the Apache License, Version 2.0, as the other Eider repositories are. Up to 0.10.2 the licence is MIT.

## 0.11.0

For Eider 0.11: the version and the `eider` series move to 0.11 with the toolchain; no source changes.

## 0.10.2

For Eider 0.10.7.

- A line that starts with `&&`, `==`, `!=`, `<=`, `>=`, `+`, `/`, `%`, `^`, `<<`, `>>`, `+%`, `-%` or `*%`
  continues the expression of the line above (eider-lang #297). It was an ERROR before; `||`, `-`
  and the others still start a statement.
- A constant of a type (eider-lang #295): a `const_declaration` in an `impl` body, with its visibility.
  `Duration.ZERO` and the numeric types' limits (`u32.MAX`, eider-lang #292) are highlighted as a type and a
  constant, in expressions and in patterns.

## 0.10.1

For Eider 0.10.1.

- Byte strings (eider-lang #266): `b"..."` is a `byte_string_literal` with `string_content` and `escape_sequence` children (`\0`, `\x00` to `\xff`); nothing in it interpolates. Highlighted as a string.
- An `assert` statement's `message` is any expression (eider-lang #268), not only a string literal.

## 0.10.0

For Eider 0.10.

- Range types (eider-lang #260): `type Port = distinct u16 range 1..=65535` has a `range` field, a `type_range`
  with `low` and `high` (`range_bound`: an integer literal, possibly negated). `range` is a word only there.
- Reflection over methods (eider-lang #154): `methods(T)` is a `reflection` kind; `x.[m](args)` is a
  `method_at_call_expression` (`receiver`, `method`, `arguments`); an `attribute_list` may stand before a
  method in a trait or an impl.
- Generators (eider-lang #259): `gen fn` has a `generator_modifier` in its `function_modifier`, and `yield e`
  is a `yield_statement` (`value`). Highlighted as a modifier and as `@keyword.return`.

## 0.9.0

For Eider 0.9. The grammar follows the syntax added in 0.9.

- `pub(pkg)` (eider-lang #112): a `visibility_modifier` is `pub` or `pub(pkg)`. `pkg` is a word only there;
  `pub(crate)` is an error, as in the compiler.
- Distinct types (eider-lang #111): `type Metres = distinct i64` is a `type_alias_declaration` with a
  `distinct_modifier` before its `type`. `distinct` is a word only there: `type A = distinct` and a variable named
  `distinct` still parse. Highlighted as `@keyword.modifier`.
- Capabilities that name a type or a method (eider-lang #224): a `capability` of a declaration's `uses` is a name
  (`io`, `R`) or `type: (type_identifier)` `.` `method: (field_identifier)` (`R.read`, `Self.read`). A fn type's
  capabilities stay plain names. Highlights mark the type and the method.
- Generated modules (eider-lang #227): `import name = comptime expr` is an `import_declaration` with `alias`, a
  `comptime_modifier` and `value`.
- Fixed: a `"""` string with a blank line before its closing line, with `{`, `}` or a blank line at the start of
  its first line, or with no closing line made the parser loop without end. The scanner no longer returns an empty
  text token.
- The conformance check (eider-lang #208): `scripts/check-repo.sh` parses every `.ei` file of an eider-lang
  checkout that the compiler's parser accepts (`eiderc parse`) and fails on any `ERROR` or `MISSING` node. It
  leaves out files whose first line is `// expect: E00NN` and files the compiler rejects, takes the checkout from
  its argument, `EIDER_LANG` or `../eider-lang`, and is skipped with a message when there is none. `npm test` runs
  it after the corpus. It replaces the plan to generate the rules from the compiler: the compiler's parser is
  hand-written, so there is nothing to generate them from. The script now checks that the CLI parsed every file;
  before, a parser hang ended the run early and the check still passed.
- New corpus file `test/corpus/eider_0_9.txt`. The 0.9 attributes (`@[track_caller]`, `@[config(...)]`,
  `@[check(...)]`, `@[key(values = ..., on = ...)]`) and comptime constants of record and list type need no grammar
  change; a corpus case covers them.

## 0.8.0

For Eider 0.8: the version and the `eider` series move to 0.8 with the toolchain; no source changes.

## 0.7.2

- `var` is gone from the grammar (eider-lang #2): the compiler removed the keyword (0.7.5), so `var` is an ordinary
  identifier here too and `let_declaration` is `let` with an optional `mut`. `lexicon.json` is regenerated (30
  keywords) and the corpus no longer uses `var`.

## 0.7.1

- Type arguments on method calls, `x.f[T]()` and `Type.f[T]()` (eider-lang #197).
- The lexicon is generated from the compiler's (eider-lang #150): `scripts/gen-lexicon.sh` writes `lexicon.json` (the
  keywords of compiler/intern.ei, which grammar.js reads, and the primitive types of compiler/types.ei) and the
  primitive types of `queries/highlights.scm` (`i8`, `i128`, `u128` and `isize`, which the language does not have,
  are gone); `--check` fails when either is stale and runs in `scripts/check-eider-lang.sh`. The rules are not
  generated: the compiler's parser is hand-written recursive descent with no declarative grammar to generate from.

## 0.7.0

For Eider 0.7 (`eider = "0.7"`). The grammar follows the syntax added in 0.7: named and default arguments, `List[...]`
literals, `let PATTERN = e else { ... }` and type arguments at a call.

Not in 0.7.0: generating the grammar from the compiler's (eider-lang #150, remaining part).

- Named arguments and default arguments (eider-lang #110, C8.81): `named_argument` (`retries = 3`, `buf = inout b`)
  in `arguments`, and an optional `default` field on a `parameter` (`retries: i32 = 3`). Highlights
  mark the name as a parameter.
- List literals `List[a, b]` (eider-lang #49, C8.73): a `list_expression`, whose opening token is `List[` (so
  `List.new()` and the type `List[i32]` are unchanged); folds and indents follow.
- `let PATTERN = e else { ... }` (eider-lang #106, C8.71): `let_declaration` takes a `variant_pattern` or
  `record_pattern` (as well as a tuple) and an optional `alternative` block. `if_expression` is right
  associative, so in `let P = if c { a } else { b } else { r }` the first `else` is the `if`'s.
- Type arguments written at a call, `f[T](x)` (eider-lang #149, C8.66): `call_expression` has an
  optional `type_arguments` field. `f[T](x)` and the index `f[i]` start alike; the parser settles it
  at the `(` (GLR conflict with `prec.dynamic`), so `xs[i]` still parses as an `index_expression`.

## 0.6.0

For Eider 0.6 (`eider = "0.6"`).

- Attributes are the group `@[a, b(key = value)]` only (eider-lang #155, C8.60): a new `attribute_list`
  node holds `attribute` nodes (which lost their `@`); a list goes before an item, a field, a variant
  or a parameter. The bare `@name(...)` no longer parses. Corpus and highlights follow.

## 0.5.0

For Eider 0.5 (`eider = "0.5"`).

- `comptime embed("path")` (eider-lang #102, C8.55) is an ordinary call in the grammar; `embed` is
  highlighted as a builtin function.
- `@allow(lint, ...)` (eider-lang #113, C8.56) is an ordinary attribute with bare keys; corpus case
  `test/corpus/builtin_attrs.txt` covers both.

## 0.4.0

The grammar of Eider 0.4: everything the language gained since 0.3.

- Reflective default implementations (eider-lang #99, C8.42): `is_enum_type[T]` is a `comptime if`
  condition (grammar, highlight query, corpus case; the name is longer than `is_enum` because
  `is_enum` is a common variable name).
- Associated types (eider-lang #107, C8.45): `associated_type` in trait and impl bodies.
- Floating point (eider-lang #43): `float_literal` (`1.5`, `1e-3`, `2.5f32`, `7f64`; `1.`,
  `3.max(4)` and `t.0.1` stay integers and dots), highlighted as `@number.float`. A format spec's
  precision (`{x:.2}`) is part of the existing `format_spec`.
- Capability polymorphism (eider-lang #46, C8.46): a `function_type` has an optional
  `capabilities` field, a `function_type_uses` (`fn() -> T uses io + E`, names joined with `+`);
  a `type_parameter` may start with `uses` (`[T, uses E]`). A `uses` after a fn type in a
  declaration's result type belongs to the declaration, as in the compiler.
- Trait objects (eider-lang #18, C8.47): `dyn_type` (`dyn Trait`, field `trait`); `dyn` stays a
  name everywhere else. Highlighted as `@keyword`.

## 0.3.0

The grammar of Eider 0.3: everything the language gained since 0.2.

- Attributes (eider-lang docs/compiler.md, "C8.40"): `attr name { key: T = default }` is an
  `attr_declaration` (`attr` stays a name elsewhere); `@name`, `@name(key = value, flag)` and
  `@alias.name(...)` are `attribute` nodes before items and record fields and inside a
  variant; highlighted as `@attribute`.
- Comptime reflection (eider-lang docs/compiler.md, "C8.41"): `comptime for f in fields(T)`
  (`comptime_for_statement`, also as a call's argument), `comptime if`
  (`comptime_if_expression`), `x.[f]` (`field_at_expression`), `attr[A](x)` and
  `has_attr[A](x)` (`attr_expression`).
The pattern-matching finish (eider-lang issues #98 and #105, docs/compiler.md C8.30):
`match_arm` has an optional `guard`; `range_pattern` (`0..=9`, fields `start` and `end`),
`record_pattern` (`P { x, y: 0, .. }`, of `field_pattern`s and a `rest_pattern`). `locals.scm`
defines the name of a `field_pattern` without a pattern. Highlights for all three.

`defer` and `errdefer` (eider-lang issue #15, docs/compiler.md C8.29): `defer_statement`
(`kind`: a `defer_keyword`, `body`: a statement). As in the compiler the words are words only
at the start of a statement before a name or `{` (the external scanner decides), so
`let defer = 1` and `defer += 1` keep `defer` a name. Highlighted as `@keyword`.

String literals (eider-lang issues #17 and #13, decision U29, docs/compiler.md C8.28): every
plain literal interpolates, so `string_literal` has `string_content`, `escape_sequence`,
`brace_escape` (`{{`, `}}`) and `interpolation` (field `value`, an expression, and an optional
`spec`, a `format_spec`) children, and so has `multiline_string_literal` (`"""` at the end of
a line ... a line starting with `"""`). `raw_string_literal` (`r"..."`, `r#"..."#` with any
number of `#`, `r"""`) never interpolates; both come from the external scanner, and raw ones
join adjacent literals and appear in patterns. Highlights: `@string`, brace escapes as
`@string.escape`, the interpolation braces as `@punctuation.special`, format specs as
`@string.special`.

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

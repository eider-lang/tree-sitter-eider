# tree-sitter-eider

A [tree-sitter](https://tree-sitter.github.io/) grammar for **Eider** (pronounced
*EYE-der*), the compiled, type-safe language that emits portable C11.

The grammar follows the self-hosted compiler's recursive-descent parser
(`eider-lang/compiler/parse.ei`), its lexer (`lex.ei`) and its AST (`ast.ei`); node names are
readable versions of the AST kinds (`IFn` → `function_declaration`, `EMethod` →
`method_call_expression`, `PVariant` → `variant_pattern`, ...).

## What it covers

- **Items**: `module a.b`, `import "path.ei" [as alias]` (path or package imports,
  `"std/fs"`), dotted imports (`import std.fs [as f]`, `import json`, `import std` as a
  package namespace, groups `import std.{bytes, fs as files, encoding.base64,}` across
  lines), `[pub] type` records
  (`{ a: T, b: U }`, comma- or newline-separated) and sum types (`| A | B(x: T, U)`, one per
  line or inline), type aliases (`type Handler = fn(Request) -> Response`,
  `type Pairs[K, V] = List[(K, V)]`), generics with bounds (`[T: A + alias.B]`), functions with `pub`,
  `extern "c"`, `export`, `unsafe`, `inout` and `self` parameters, `-> T`, `uses cap, ...`
  (signatures may span lines), traits (signatures and default bodies), `impl[T] Trait for T`,
  `impl From[E] for T`,
  `const` / `comptime`, `test "name" { }`.
- **Eider 0.9**: `pub(pkg)` on items (`pkg` is a word only there), distinct types
  (`type Metres = distinct i64`; `distinct` is a word only there), capabilities that name a
  type or one of its methods (`uses R`, `uses R.read`, `uses Self.read`), and generated
  modules (`import users = comptime gen(embed("users.txt"))`).
- **Types**: names, `alias.Name`, `std.bytes.Buf`, `Name[A, B]`, `[T; n]`, `()`, `(A, B)`, `(A,)`, `(A)`,
  `fn(A, inout B) -> R`.
- **Statements**: `let` and `let mut` (with a type or a tuple pattern;
  `let mut = 1` names a variable `mut`), `=` `+=` `-=` `*=` `/=` `%=` `&=` `|=` `^=` `<<=`
  `>>=`, `while`, `while let`, `for x in a..b`, `for x in xs`, `for (k, v) in m`, labeled
  loops (`rows: for ...`), `return`, `break [label]`, `continue [label]`,
  `assert cond[, "message"]`, expression statements.
- **Expressions**: every binary operator with parse.ei's precedence (`||` < `&&` <
  comparisons < `|` < `^` < `&` < `<< >>` < `+ - +% -%` < `* / % *%` < `as` < unary `- ! ~`
  < postfix), calls with `inout`
  arguments, method calls, fields (`.name`, `.0`), method chains continued on lines that
  start with `.`, indexing, `?`, arrays, `[x; n]`, tuples, `()`,
  blocks, `unsafe { }`, lambdas (`|a, inout b: T| -> R body`, `|| body`), `if` / `else if` /
  `else`, `if let`, `match` with `|` alternatives and statement arms (`=> return x`).
- **Patterns**: guards (`p if c`), ranges (`0..=9`), field patterns (`P { x, y: 0, .. }`), `_`, names, `mut x`, `a.b.C`, integers (also negative), strings, booleans,
  `Variant(p, ...)`, tuples, `()`.
- **Lexical**: identifiers, decimal and hex integers with `_`, strings with `\n \r \t \" \\`,
  `\x00`..`\x7f` and `\u{...}` (adjacent literals on one line are one string), interpolation
  `"{x:>8}"` in every plain literal, raw strings `r"..."`/`r#"..."#`/`r"""` and multi-line
  `"""` strings (C8.28),
  `//` and (non-nesting) `/* */` comments. Eider's keywords (all but `null`) are reserved, so `let fn = 1`
  is an error, as in the compiler.

### Newlines

Newlines terminate statements, match arms and items, but parse.ei skips them in many places
(after binary operators and `=`, inside brackets, before a function body, ...). The external
scanner (`src/scanner.c`, about 150 lines, documented at the top) emits a terminator token only
when the parser can accept one at that point, so the newline is skipped wherever parse.ei
calls `skip_nl`. It also mirrors parse.ei's look-aheads past newlines: a line break followed by
`else`, `->` or `uses`, or between items by `{` or a variant's `|`, continues the construct,
and so does a line that starts with `.` (a method chain; docs/compiler.md, "C8.25").

The grammar follows eider-lang's docs/compiler.md through C8.30 (patterns). A syntax change there
updates this grammar in the same wave: eider-lang's `scripts/verify.sh` runs
`scripts/check-eider-lang.sh` on its checkout (the "tools" leg, `scripts/check-tools.sh`).

### Known approximations

- `alias.f(x)`, `alias.Name` and `std.bytes.split(x)` (through an import alias or a package
  namespace) parse as method calls and field accesses: unlike the compiler, the grammar
  can't know which names are import aliases or namespaces. In a type position `a.B` and
  `a.b.C` are always qualified types.
- The grammar accepts a few things the compiler rejects after parsing or in checks it makes
  while parsing: bounds on a type declaration's parameters, an `extern` ABI other than `"c"`,
  an `extern` function with a body, array lengths of 0 or above `u32`, integer literals too
  large for `i128`, `null` (it parses as an identifier), a newline before the `=` of a
  `const`, bitwise operators mixed without parentheses (`a & b == c`, E0002, which the
  compiler also parses to a whole tree), and string literals joined across a line break
  inside brackets.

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

## Neovim

With nvim-treesitter on its `main` branch, declare the parser in a `User TSUpdate` autocmd
and add the filetype:

```lua
vim.filetype.add({ extension = { ei = "eider" } })

vim.api.nvim_create_autocmd("User", {
  pattern = "TSUpdate",
  callback = function()
    require("nvim-treesitter.parsers").eider = {
      install_info = { path = "~/workplace/tree-sitter-eider", queries = "queries" },
      tier = 2,
    }
  end,
})
```

Then `:TSInstall eider` (it runs `tree-sitter build`, so the CLI must be on `PATH`, e.g.
`node_modules/.bin` of this repo). `queries = "queries"` symlinks this repo's `queries/`
into nvim-treesitter's install directory, so query edits apply on the next start of Neovim. After a grammar change, rebuild with
`:TSInstall! eider`. Enable the features for the filetype:

```lua
vim.api.nvim_create_autocmd("FileType", {
  pattern = "eider",
  callback = function()
    vim.treesitter.start()
    vim.wo[0][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
    vim.wo[0][0].foldmethod = "expr"
    vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    vim.bo.commentstring = "// %s"
  end,
})
```

(LazyVim does the `FileType` part itself for every installed parser.)

Queries: `highlights.scm`, `locals.scm`, `folds.scm`, `indents.scm`, `injections.scm`
(comments to the `comment` parser, if installed) and `textobjects.scm` (for
nvim-treesitter-textobjects: functions, classes for types/traits/impls, parameters, calls,
blocks, conditionals, loops, returns, assignments, statements, comments).

## Licence

Copyright 2026 klxdev. Licensed under the [Apache License, Version 2.0](LICENSE).

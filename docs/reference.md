# tree-sitter-eider: reference

What the grammar covers, how it treats newlines, and where it differs from the compiler. Installing it is in the
[README](../README.md).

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

/**
 * @file Tree-sitter grammar for the Eider programming language
 * @license Apache-2.0
 *
 * Source of truth: eider-lang/compiler/parse.ei (recursive descent), lex.ei (tokens) and
 * ast.ei (node kinds). Rule names below map to the AST kinds noted in comments.
 *
 * Newlines: Eider's lexer emits a Newline token (consecutive ones collapsed) and the parser
 * either treats it as a statement/item terminator or skips it (`skip_nl`). Here newlines are
 * whitespace (extras) unless the parse state can accept a terminator; the external scanner
 * (src/scanner.c) then emits `_newline` (blocks, match arms) or `_item_newline` (top level,
 * trait and impl bodies). It also mirrors parse.ei's `peek_nonnl` look-aheads: a newline
 * followed by `else`, `->` or `uses` (and, between items, `{` or a variant's `|`) is not a
 * terminator, nor is one before a line starting with `.` (a method chain, parse.ei's
 * `at_chain_line`) or with a binary operator that begins no expression (lex.ei's `continues`).
 *
 * Attributes (docs/compiler.md, "C8.40"): `@name(key = value)` is an item of its own at the
 * top level and in a record body (it belongs to what follows; the compiler checks where it
 * may stand), and a variant's first child; `attr name { ... }` is an attr_declaration,
 * `attr` a contextual word.
 *
 * Comptime reflection ("C8.41"): comptime_for_statement (also as a call's argument),
 * comptime_if_expression, field_at_expression (`x.[f]`), attr_expression (`attr[A](x)`), is_enum_expression (`is_enum_type[T]`, C8.42).
 *
 * Associated types (C8.45): associated_type in trait and impl bodies; `T.Item` is a scoped_type_identifier.
 *
 * Trait objects (C8.47): dyn_type (`dyn Trait`).
 *
 * Capability polymorphism (C8.46): function_type_uses (`fn() uses io + E`), `uses E` type parameters.
 *
 * Covers the syntax of docs/compiler.md through C8.30 (patterns: guards, ranges, field patterns; C8.29: defer and errdefer; C8.28: string interpolation, raw and multi-line strings; C8.26: dotted imports; C8.25: bitwise operators, `()`, `let mut` and
 * `mut` patterns, `inout` in fn types and closures, string escapes, type aliases,
 * `for (k, v)`, `impl From[E] for T`, `while let`, labeled loops, method chains across lines).
 */

/// <reference types="tree-sitter-cli/dsl" />
// @ts-check

// parse.ei's levels, loosest first (docs/compiler.md, "C8.2"): `||`, `&&`, comparisons, `|`,
// `^`, `&`, shifts, `+ -`, `* / %`, `as`, unary. The compiler rejects some mixes of the
// bitwise groups with E0002 (a syntax error that still yields the whole tree, grouped as
// below); the grammar accepts them with these precedences.
const PREC = {
  lambda: -1,
  range: 0,
  or: 1,
  and: 2,
  compare: 3,
  bitor: 4,
  bitxor: 5,
  bitand: 6,
  shift: 7,
  add: 8,
  mul: 9,
  cast: 10,
  unary: 11,
  postfix: 12,
};

/** `rule (, rule)* ,?` */
function commaSep1(rule) {
  return seq(rule, repeat(seq(',', rule)), optional(','));
}

/** `(rule (, rule)* ,?)?` */
function commaSep(rule) {
  return optional(commaSep1(rule));
}

/** An identifier in type position. */
function typeId($) {
  return alias($.identifier, $.type_identifier);
}

/** An identifier naming a record field or method. */
function fieldId($) {
  return alias($.identifier, $.field_identifier);
}

// intern.ei's keywords (ids 0..30): never identifiers. `self` and `_` are ordinary names.
// (`null` is a keyword too but appears in no rule, and reserved words must be tokens of
// the grammar, so here it lexes as an identifier; the compiler rejects it with E0402. `pub` is reserved and has no meaning since 0.14.)
// (generated: scripts/gen-lexicon.sh writes lexicon.json from compiler/intern.ei; `--check` says when it is stale)
const KEYWORDS = require('./lexicon.json').keywords.filter((k) => k !== 'null' && k !== 'pub');

module.exports = grammar({
  name: 'eider',

  externals: $ => [
    $._newline,
    $._item_newline,
    $._error_sentinel,
    // docs/compiler.md, "C8.28" (src/scanner.c): `r"..."`/`r#"..."#`/`r"""`, and the start,
    // text and end of a `"""` string
    $.raw_string_literal,
    $._ml_start,
    $._ml_content,
    $._ml_end,
    // `defer`/`errdefer` before a name or `{` (docs/compiler.md, "C8.29"): only then a word
    $.defer_keyword,
  ],

  extras: $ => [
    /\s/,
    $.line_comment,
    $.block_comment,
  ],

  word: $ => $.identifier,

  reserved: {
    global: _ => KEYWORDS,
  },

  supertypes: $ => [
    $._expression,
    $._type,
    $._pattern,
    $._statement,
    $._item,
  ],

  // `import std.` then `{` (a group) or a segment: decided by the token after the `.`
  conflicts: $ => [
    [$.module_path],
    [$.comptime_modifier, $.comptime_if_expression],
    [$._expression, $.call_expression],
    [$.field_expression, $.method_call_expression],
  ],

  rules: {
    // ---- program
    // Items need no separator between them (parse.ei's program() only skips them).
    source_file: $ => seq(optional($.shebang), repeat(choice($._item, $._item_sep))),

    // the first line of a script: `#!/usr/bin/env -S eider run`
    shebang: _ => token(seq('#!', /[^\n]*/)),

    _item_sep: $ => choice($._item_newline, ';'),

    _item: $ => choice(
      $.module_declaration,
      $.import_declaration,
      $.type_declaration,
      $.type_alias_declaration,
      $.attr_declaration,
      $.attribute_list,
      $.function_declaration,
      $.function_signature,
      $.const_declaration,
      $.test_declaration,
      $.trait_declaration,
      $.impl_declaration,
    ),

    // `module a.b.c` (ignored by the compiler)
    module_declaration: $ => seq(
      'module',
      field('name', $.identifier),
      repeat(seq('.', field('name', $.identifier))),
    ),

    // IImport: `import "path.ei" [as a]` or a dotted module path (docs/compiler.md, "C8.26"):
    // `import std.fs [as f]`, `import std` (a package namespace) or a group
    // `import std.{bytes, fs as files, encoding.base64,}` (parse.ei's dotted_import)
    import_declaration: $ => seq(
      'import',
      choice(
        seq(
          field('path', $.string_literal),
          optional(seq('as', field('alias', $.identifier))),
        ),
        // a generated module (eider-lang #227, "C8.106"): `import name = comptime expr`, the
        // expression being the module's source text
        seq(
          field('alias', $.identifier),
          '=',
          $.comptime_modifier,
          field('value', $._expression),
        ),
        seq(
          field('path', $.module_path),
          optional(choice(
            seq('as', field('alias', $.identifier)),
            seq('.', field('group', $.import_group)),
          )),
        ),
      ),
    ),

    // `a.b.c`: segments are identifiers
    module_path: $ => seq($.identifier, repeat(seq('.', $.identifier))),

    // `{ member, ... }` after `prefix.`; newlines and a trailing comma allowed
    import_group: $ => seq('{', commaSep1($.import_member), '}'),

    // one module of a group: `b.c [as d]`, relative to the group's prefix
    import_member: $ => seq(
      field('path', $.module_path),
      optional(seq('as', field('alias', $.identifier))),
    ),

    // `private` or `internal`; no word is public (eider-lang #393). Both are words only here.
    visibility_modifier: _ => choice('private', 'internal'),

    // IType: a record (`{ fields }`) or a sum type (`| Variant(...)`)
    type_declaration: $ => seq(
      optional($.visibility_modifier),
      'type',
      field('name', typeId($)),
      optional(field('type_parameters', $.type_parameters)),
      '=',
      field('body', choice($.record_body, $.variant_list)),
    ),

    // IType with a target (docs/compiler.md, "C8.18"): `type Handler = fn(Request) -> Response`
    type_alias_declaration: $ => seq(
      optional($.visibility_modifier),
      'type',
      field('name', typeId($)),
      optional(field('type_parameters', $.type_parameters)),
      '=',
      choice(
        field('type', $._type),
        // `type A = distinct`: an alias of a type named `distinct`
        field('type', alias('distinct', $.type_identifier)),
        // `type Metres = distinct i64` (eider-lang #111, "C8.102"): a type of its own with the
        // base's representation. `distinct` is a word only here, before a type name.
        seq(
          $.distinct_modifier,
          field('type', choice(typeId($), $.scoped_type_identifier, $.generic_type)),
          // `type Port = distinct u16 range 1..=65535` (eider-lang #260, "C8.109"): the values
          // the type has. `range` is a word only here.
          optional(field('range', $.type_range)),
        ),
      ),
    ),

    distinct_modifier: _ => 'distinct',

    type_range: $ => seq(
      'range',
      field('low', $.range_bound),
      '..=',
      field('high', $.range_bound),
    ),

    range_bound: $ => seq(optional('-'), $.integer_literal),

    // A group of attributes: `@[json(name = "id", skip), validate(min = 1)]`, the only form
    // (docs/compiler.md, "C8.60"). It goes inline before an item, field, variant or parameter,
    // or on its own lines above one.
    attribute_list: $ => seq(
      '@',
      '[',
      commaSep($.attribute),
      ']',
    ),

    // Attr: `json`, `json(name = "id", skip)`, `alias.name(...)` (docs/compiler.md, "C8.40")
    attribute: $ => seq(
      field('name', $.identifier),
      optional(seq('.', field('member', $.identifier))),
      optional(field('arguments', $.attribute_arguments)),
    ),

    attribute_arguments: $ => seq('(', commaSep($.attribute_argument), ')'),

    // AttrArg: `key = value`, a bare `key` (true), or a text alone (`deprecated("use sum")`)
    attribute_argument: $ => choice(
      seq(
        field('key', fieldId($)),
        optional(seq('=', field('value', $._expression))),
      ),
      field('value', $.string_literal),
    ),

    // IType h=1: `attr json { name: str = "", skip: bool = false }`
    attr_declaration: $ => seq(
      optional($.visibility_modifier),
      'attr',
      field('name', typeId($)),
      field('body', $.attr_body),
    ),

    // a key may carry attributes (`@[names_module] with: str = ""`, eider-lang #164)
    attr_body: $ => seq(
      '{',
      repeat(choice($._newline, ',', $.attribute_list, $.attr_key)),
      '}',
    ),

    attr_key: $ => seq(
      field('name', fieldId($)),
      ':',
      field('type', $._type),
      optional(seq('=', field('default', $._expression))),
    ),

    // fields are separated by `,` or a newline
    // (attributes before a field, on its line or the ones before)
    record_body: $ => seq(
      '{',
      repeat(choice($._newline, ',', $.attribute_list, $.field_declaration)),
      '}',
    ),

    // Field
    // (a field may be called `private` or `internal`)
    field_declaration: $ => seq(
      optional($.visibility_modifier),
      field('name', choice(fieldId($), alias(choice('private', 'internal'), $.field_identifier))),
      ':',
      field('type', $._type),
    ),

    variant_list: $ => repeat1(seq('|', $.variant)),

    // Variant
    variant: $ => seq(
      repeat($.attribute_list),
      field('name', $.identifier),
      optional(field('fields', $.variant_fields)),
    ),

    variant_fields: $ => seq('(', commaSep($.variant_field), ')'),

    // VField: `name: T` or a positional `T`
    // attributes go before either form (eider-lang #173)
    variant_field: $ => seq(repeat($.attribute_list), choice(
      seq(field('name', fieldId($)), ':', field('type', $._type)),
      field('type', $._type),
    )),

    // GParam list
    type_parameters: $ => seq('[', commaSep1($.type_parameter), ']'),

    // `uses E` is a capability parameter (docs/compiler.md, "C8.46")
    type_parameter: $ => seq(
      optional(field('capability', 'uses')),
      field('name', typeId($)),
      optional(seq(':', field('bounds', $.trait_bounds))),
    ),

    trait_bounds: $ => seq(
      $._bound,
      repeat(seq('+', $._bound)),
    ),

    _bound: $ => choice(typeId($), $.scoped_type_identifier),

    // IFn with a body
    function_declaration: $ => seq(
      optional($.visibility_modifier),
      optional($.function_modifier),
      $._function_header,
      field('body', $.block),
    ),

    // IFn without a body: `extern "c"` declarations and trait method signatures
    function_signature: $ => seq(
      optional($.visibility_modifier),
      optional($.function_modifier),
      $._function_header,
    ),

    // `gen fn` (eider-lang #259, "C8.112"): a generator; `gen` is a word only before `fn`
    function_modifier: $ => choice('export', 'unsafe', $.extern_modifier, $.generator_modifier),

    generator_modifier: _ => 'gen',

    extern_modifier: $ => seq('extern', field('abi', $.string_literal)),

    _function_header: $ => seq(
      'fn',
      field('name', $.identifier),
      optional(field('type_parameters', $.type_parameters)),
      field('parameters', $.parameters),
      optional(seq('->', field('return_type', $._result_type))),
      optional(field('capabilities', $.uses_clause)),
    ),

    // A declaration's result type: a fn type there leaves a following `uses` to the
    // declaration (parse.ei `in_ret`, docs/compiler.md "C8.46")
    _result_type: $ => choice(
      typeId($),
      $.scoped_type_identifier,
      $.generic_type,
      $.array_type,
      $.tuple_type,
      $.unit_type,
      alias($._function_type_plain, $.function_type),
      $.dyn_type,
      $.parenthesized_type,
    ),

    _function_type_plain: $ => prec.right(seq(
      'fn',
      field('parameters', $.function_type_parameters),
      optional(seq('->', field('return_type', $._type))),
    )),

    parameters: $ => seq('(', commaSep($.parameter), ')'),

    // Param; `self` may omit its type
    parameter: $ => seq(repeat($.attribute_list), $._parameter),

    _parameter: $ => choice(
      seq(
        optional($.inout_modifier),
        field('name', choice($.identifier, $.self)),
        ':',
        field('type', $._type),
        // a default argument: `retries: i32 = 3` (docs/compiler.md, "C8.81")
        optional(seq('=', field('default', $._expression))),
      ),
      seq(optional($.inout_modifier), field('name', $.self)),
    ),

    inout_modifier: _ => 'inout',

    self: _ => 'self',

    // Cap list
    uses_clause: $ => seq(
      'uses',
      $.capability,
      repeat(seq(',', $.capability)),
    ),

    // Cap: `io`, a type parameter `R` (every method of its implementation), or one method of
    // it, `R.read`, `Self.read` (eider-lang #224, "C8.101"). The dotted form is a declaration's
    // only; a fn type's capabilities are plain names.
    capability: $ => choice(
      $.identifier,
      seq(field('type', typeId($)), '.', field('method', fieldId($))),
    ),

    _plain_capability: $ => $.identifier,

    // ITrait
    trait_declaration: $ => seq(
      optional($.visibility_modifier),
      'trait',
      field('name', typeId($)),
      field('body', $.declaration_list),
    ),

    // IImpl
    impl_declaration: $ => seq(
      'impl',
      optional(field('type_parameters', $.type_parameters)),
      choice(
        field('type', $._type),
        seq(
          // a trait, or one with type arguments (`From[E]`: docs/compiler.md, "C8.21")
          field('trait', choice(typeId($), $.scoped_type_identifier, $.generic_type)),
          'for',
          field('type', $._type),
        ),
      ),
      field('body', $.declaration_list),
    ),

    declaration_list: $ => seq(
      '{',
      // (an attribute list before a method: eider-lang #154, "C8.111"; a constant of the type:
      // eider-lang #295, "C8.127")
      repeat(choice($._method, $.const_declaration, $.associated_type, $.attribute_list, $._item_sep)),
      '}',
    ),

    // IAssoc (docs/compiler.md, "C8.45"): a trait's `type Item` and an impl's `type Item = i32`.
    // (`T.Item` and `Self.Item` in a type are scoped_type_identifier, as for a module's type)
    associated_type: $ => seq(
      'type',
      field('name', typeId($)),
      optional(seq('=', field('type', $._type))),
    ),

    _method: $ => choice(
      alias($._method_declaration, $.function_declaration),
      alias($._method_signature, $.function_signature),
    ),

    // (`private` or `internal` before a method: eider-lang #393)
    _method_declaration: $ => seq(optional($.visibility_modifier), $._function_header, field('body', $.block)),
    _method_signature: $ => seq(optional($.visibility_modifier), $._function_header),

    // IConst
    const_declaration: $ => seq(
      optional($.visibility_modifier),
      'const',
      field('name', $.identifier),
      ':',
      field('type', $._type),
      '=',
      optional($.comptime_modifier),
      field('value', $._expression),
    ),

    comptime_modifier: _ => 'comptime',

    // ITest
    test_declaration: $ => seq(
      'test',
      field('name', $.string_literal),
      field('body', $.block),
    ),

    // ---- types
    _type: $ => choice(
      typeId($),
      $.scoped_type_identifier,
      $.generic_type,
      $.array_type,
      $.tuple_type,
      $.unit_type,
      $.function_type,
      $.dyn_type,
      $.parenthesized_type,
    ),

    // `dyn Trait` (docs/compiler.md, "C8.47"): `dyn` is a word only before a trait name
    dyn_type: $ => seq(
      'dyn',
      field('trait', choice(typeId($), $.scoped_type_identifier)),
    ),

    // TName with a qualifier (`alias.Name`, or `std.bytes.Buf` through a package namespace,
    // docs/compiler.md, "C8.26"): one `path` field per qualifier segment
    // (approximation: the compiler only qualifies when `path` is an import alias or
    // namespace; this grammar can't know them, so `x as T.f` reads `T.f` as a qualified type)
    scoped_type_identifier: $ => prec(1, seq(
      field('path', $.identifier),
      repeat(seq('.', field('path', $.identifier))),
      '.',
      field('name', typeId($)),
    )),

    // TGeneric
    // `T[` always starts type arguments (ty() takes the bracket greedily)
    generic_type: $ => prec(1, seq(
      field('type', choice(typeId($), $.scoped_type_identifier)),
      field('type_arguments', $.type_arguments),
    )),

    type_arguments: $ => seq('[', commaSep1($._type), ']'),

    // TArray
    array_type: $ => seq(
      '[',
      field('element', $._type),
      ';',
      field('length', $.integer_literal),
      ']',
    ),

    // TTuple: `(A, B)` or `(A,)`
    tuple_type: $ => seq(
      '(',
      $._type,
      ',',
      optional(seq($._type, repeat(seq(',', $._type)), optional(','))),
      ')',
    ),

    // `(A)` is just A
    parenthesized_type: $ => seq('(', $._type, ')'),

    // TUnit
    unit_type: _ => seq('(', ')'),

    // TFn
    function_type: $ => prec.right(seq(
      'fn',
      field('parameters', $.function_type_parameters),
      optional(seq('->', field('return_type', $._type))),
      optional(field('capabilities', $.function_type_uses)),
    )),

    // `fn() -> T uses io + E`: the capabilities a fn type carries (C8.46)
    function_type_uses: $ => prec.right(seq(
      'uses',
      alias($._plain_capability, $.capability),
      repeat(seq('+', alias($._plain_capability, $.capability))),
    )),

    // `fn(inout T) -> R` (docs/compiler.md, "C8.7")
    function_type_parameters: $ => seq('(', commaSep($._function_type_parameter), ')'),

    _function_type_parameter: $ => choice(
      $._type,
      alias($._inout_type, $.inout_type),
    ),

    _inout_type: $ => seq($.inout_modifier, $._type),

    // ---- statements
    // Block
    block: $ => seq(
      '{',
      repeat($._stmt_sep),
      // a statement must be followed by a newline, `;` or the closing brace
      repeat(seq($._statement, repeat1($._stmt_sep))),
      optional($._statement),
      '}',
    ),

    _stmt_sep: $ => choice($._newline, ';'),

    _statement: $ => choice(
      $.let_declaration,
      $.assignment_statement,
      $.expression_statement,
      $.while_statement,
      $.for_statement,
      $.comptime_for_statement,
      $.labeled_statement,
      $.return_statement,
      $.break_statement,
      $.continue_statement,
      $.assert_statement,
      $.defer_statement,
      $.yield_statement,
    ),

    // SYield ("C8.112"): `yield e` in a generator's body
    yield_statement: $ => prec.right(seq('yield', field('value', $._expression))),

    // SDefer (docs/compiler.md, "C8.29"): `defer stmt` / `errdefer stmt`. As in the compiler
    // the words are words only at the start of a statement before a name or `{` (the external
    // scanner's defer_keyword); everywhere else they are names.
    defer_statement: $ => seq(
      field('kind', $.defer_keyword),
      field('body', $._statement),
    ),

    // SLet / SLetPat (with an `else` block: a refutable pattern, E0120 unless the block diverges): `let` or `let mut` (docs/compiler.md, "C8.6"; `var`, the old spelling of `let mut`, was removed in 0.7.5 and is an ordinary name).
    // `mut` is a contextual word: `let mut = 1` declares a variable named `mut`.
    let_declaration: $ => seq(
      'let',
      optional($.mutable_specifier),
      choice(
        seq(
          field('name', alias('mut', $.identifier)),
          optional(seq(':', field('type', $._type))),
        ),
        seq(
          field('name', $.identifier),
          optional(seq(':', field('type', $._type))),
        ),
        field('pattern', choice($.tuple_pattern, $.parenthesized_pattern, $.variant_pattern, $.record_pattern)),
      ),
      '=',
      field('value', $._expression),
      // `let PAT = e else { ... }`: a refutable pattern; the compiler folds the statements after
      // it into the match arm (docs/compiler.md, "C8.71")
      optional(seq('else', field('alternative', $.block))),
    ),

    mutable_specifier: _ => 'mut',

    // SAssign
    assignment_statement: $ => seq(
      field('left', $._expression),
      field('operator', choice(
        '=', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=', '<<=', '>>=',
      )),
      field('right', $._expression),
    ),

    // SExpr
    expression_statement: $ => $._expression,

    // SWhile; `while let` (docs/compiler.md, "C8.22") has a let_condition
    while_statement: $ => seq(
      'while',
      field('condition', choice($._expression, $.let_condition)),
      field('body', $.block),
    ),

    // SFor (`lo..hi`) / SForEach; a pattern in parentheses (`for (k, v) in m`, "C8.20")
    for_statement: $ => seq(
      'for',
      field('variable', choice($.identifier, $.tuple_pattern, $.parenthesized_pattern)),
      'in',
      field('iterable', choice($._expression, $.range)),
      field('body', $.block),
    ),

    // SForEach g=1 (docs/compiler.md, "C8.41"): `comptime for f in fields(T) { ... }`
    comptime_for_statement: $ => seq(
      'comptime',
      'for',
      field('variable', $.identifier),
      'in',
      field('iterable', $.reflection),
      field('body', $.block),
    ),

    // EReflect: `fields(T)`, `variants(T)` (T a type, or a `comptime for` variable)
    reflection: $ => seq(
      field('kind', choice('fields', 'variants', 'methods')),
      '(',
      field('target', $._type),
      ')',
    ),

    range: $ => prec(PREC.range, seq(
      field('start', $._expression),
      '..',
      field('end', $._expression),
    )),

    // SReturn
    return_statement: $ => prec.right(seq('return', optional($._expression))),

    // a loop label (docs/compiler.md, "C8.22"): `rows: for ...`, `outer: while ...`
    labeled_statement: $ => seq(
      field('label', alias($.identifier, $.label)),
      ':',
      field('body', choice($.for_statement, $.while_statement)),
    ),

    // SBreak / SContinue, with an optional label on the same line
    break_statement: $ => prec.right(seq('break', optional(field('label', alias($.identifier, $.label))))),
    continue_statement: $ => prec.right(seq('continue', optional(field('label', alias($.identifier, $.label))))),

    // SAssert
    assert_statement: $ => prec.right(seq(
      'assert',
      field('condition', $._expression),
      // any `str` or `String` expression (eider-lang#268)
      optional(seq(',', field('message', $._expression))),
    )),

    // ---- expressions
    _expression: $ => choice(
      $.integer_literal,
      $.float_literal,
      $.string_literal,
      $.raw_string_literal,
      $.multiline_string_literal,
      $.concatenated_string,
      $.byte_string_literal,
      $.boolean_literal,
      $.identifier,
      $.self,
      $.unit_expression,
      $.unary_expression,
      $.binary_expression,
      $.call_expression,
      $.method_call_expression,
      $.method_at_call_expression,
      $.field_expression,
      $.index_expression,
      $.cast_expression,
      $.array_expression,
      $.list_expression,
      $.repeat_expression,
      $.tuple_expression,
      $.parenthesized_expression,
      $.try_expression,
      $.unsafe_block,
      $.block,
      $.lambda_expression,
      $.if_expression,
      $.comptime_if_expression,
      $.field_at_expression,
      $.attr_expression,
      $.is_enum_expression,
      $.match_expression,
    ),

    // EUnary
    unary_expression: $ => prec(PREC.unary, seq(
      field('operator', choice('-', '!', '~')),
      field('operand', $._expression),
    )),

    // EBinary
    binary_expression: $ => {
      const table = [
        [PREC.or, '||'],
        [PREC.and, '&&'],
        [PREC.compare, choice('==', '!=', '<', '<=', '>', '>=')],
        [PREC.bitor, '|'],
        [PREC.bitxor, '^'],
        [PREC.bitand, '&'],
        [PREC.shift, choice('<<', '>>')],
        [PREC.add, choice('+', '-', '+%', '-%')],
        [PREC.mul, choice('*', '/', '%', '*%')],
      ];
      return choice(...table.map(([p, op]) => prec.left(p, seq(
        field('left', $._expression),
        // @ts-ignore
        field('operator', op),
        field('right', $._expression),
      ))));
    },

    // ECast
    cast_expression: $ => prec.left(PREC.cast, seq(
      field('value', $._expression),
      'as',
      field('type', $._type),
    )),

    // ECall: only named functions can be called (`f(x)`; `alias.f(x)` parses as a method call),
    // with type arguments written out (`f[T](x)`, 0.7)
    // (`f[T](x)` and the index `f[i]` share their start: a conflict the parser settles at the `(`)
    call_expression: $ => choice(
      prec(PREC.postfix, seq(
        field('function', choice($.identifier, $.self)),
        field('arguments', $.arguments),
      )),
      prec.dynamic(1, seq(
        field('function', choice($.identifier, $.self)),
        field('type_arguments', $.type_arguments),
        field('arguments', $.arguments),
      )),
    ),

    // EMethod
    // with type arguments written out (`x.f[T](y)`, `Type.f[T]()`, 0.7.1)
    method_call_expression: $ => choice(
      prec(PREC.postfix, seq(
        field('receiver', $._expression),
        '.',
        field('method', choice(fieldId($), $.integer_literal)),
        field('arguments', $.arguments),
      )),
      prec.dynamic(1, prec(PREC.postfix, seq(
        field('receiver', $._expression),
        '.',
        field('method', choice(fieldId($), $.integer_literal)),
        field('type_arguments', $.type_arguments),
        field('arguments', $.arguments),
      ))),
    ),

    // EField (`.name` or a tuple position `.0`)
    field_expression: $ => prec(PREC.postfix, seq(
      field('value', $._expression),
      '.',
      field('field', choice(fieldId($), $.integer_literal)),
    )),

    // EFieldAt: `x.[f]`, the field a `comptime for` variable names
    field_at_expression: $ => prec(PREC.postfix, seq(
      field('value', $._expression),
      '.',
      '[',
      field('field', $.identifier),
      ']',
    )),

    // EMethod g != 0 ("C8.111"): `x.[m](args)`, a call of the method a `comptime for` variable names
    method_at_call_expression: $ => prec(PREC.postfix, seq(
      field('receiver', $._expression),
      '.',
      '[',
      field('method', $.identifier),
      ']',
      field('arguments', $.arguments),
    )),

    // EReflect: `attr[A](x)`, `has_attr[A](x)`
    attr_expression: $ => prec(PREC.postfix + 1, seq(
      field('kind', choice('attr', 'has_attr')),
      '[',
      field('attribute', $._type),
      ']',
      '(',
      field('target', $._type),
      ')',
    )),

    // EReflect: `is_enum_type[T]` (C8.42), a `comptime if` condition
    is_enum_expression: $ => prec(PREC.postfix + 1, seq(
      field('kind', 'is_enum_type'),
      '[',
      field('target', $._type),
      ']',
    )),

    // EIndex
    index_expression: $ => prec(PREC.postfix, seq(
      field('value', $._expression),
      '[',
      field('index', $._expression),
      ']',
    )),

    // ETry
    try_expression: $ => prec(PREC.postfix, seq($._expression, '?')),

    arguments: $ => seq('(', commaSep(choice($._expression, $.inout_argument, $.named_argument, $.comptime_for_statement)), ')'),

    // EArg with a name: `retries = 3`, `buf = inout b` (docs/compiler.md, "C8.81")
    named_argument: $ => seq(
      field('name', $.identifier),
      '=',
      field('value', choice($._expression, $.inout_argument)),
    ),

    // EArg with the inout flag
    inout_argument: $ => seq('inout', $._expression),

    // EArray
    array_expression: $ => seq('[', commaSep($._expression), ']'),

    // EArray e=1: `List[a, b]`, a List literal (docs/compiler.md, "C8.73"). `List[` is one token
    // so that `List.new()` and the type `List[i32]` stay an identifier and a type.
    list_expression: $ => seq(alias(token(prec(2, 'List[')), 'List['), commaSep($._expression), ']'),

    // ERepeat
    repeat_expression: $ => seq(
      '[',
      field('value', $._expression),
      ';',
      field('length', $.integer_literal),
      ']',
    ),

    // ETuple: `(a, b)` or `(a,)`
    tuple_expression: $ => seq(
      '(',
      $._expression,
      ',',
      optional(seq($._expression, repeat(seq(',', $._expression)), optional(','))),
      ')',
    ),

    parenthesized_expression: $ => seq('(', $._expression, ')'),

    // `()`, the unit value (docs/compiler.md, "C8.2"): an empty ETuple
    unit_expression: _ => seq('(', ')'),

    // adjacent literals on one line are one literal (docs/compiler.md, "C8.17")
    concatenated_string: $ => prec.right(seq(
      choice($.string_literal, $.raw_string_literal),
      repeat1(choice($.string_literal, $.raw_string_literal)),
    )),

    // a `"""` string: the text between the delimiters, interpolating like any literal
    multiline_string_literal: $ => seq(
      $._ml_start,
      repeat(choice(
        alias($._ml_content, $.string_content),
        $.escape_sequence,
        $.brace_escape,
        $.interpolation,
      )),
      $._ml_end,
    ),

    brace_escape: _ => token.immediate(choice('{{', '}}')),

    // EHole (in EFmt; docs/compiler.md, "C8.28"): an expression and an optional format spec
    interpolation: $ => seq(
      token.immediate('{'),
      field('value', $._expression),
      optional(seq(':', field('spec', $.format_spec))),
      '}',
    ),

    format_spec: _ => token.immediate(/[^}"\n]+/),

    // EUnsafe
    unsafe_block: $ => seq('unsafe', $.block),

    // ELambda
    lambda_expression: $ => prec.right(PREC.lambda, seq(
      field('parameters', choice(
        alias('||', $.lambda_parameters),
        $.lambda_parameters,
      )),
      optional(seq('->', field('return_type', $._type))),
      field('body', $._expression),
    )),

    lambda_parameters: $ => seq('|', commaSep($.lambda_parameter), '|'),

    // LParam; `|inout x|` (docs/compiler.md, "C8.7")
    lambda_parameter: $ => seq(
      optional($.inout_modifier),
      field('name', choice($.identifier, $.self)),
      optional(seq(':', field('type', $._type))),
    ),

    // EIf; `if let` (desugared to a two-arm EMatch by the compiler) has a let_condition
    // (right-associative: in `let P = if c { a } else { b } else { r }` the first `else` is the
    // `if`'s, as in the compiler)
    if_expression: $ => prec.right(seq(
      'if',
      field('condition', choice($._expression, $.let_condition)),
      field('consequence', $.block),
      optional(field('alternative', $.else_clause)),
    )),

    // EIf d=1: only the branch its condition selects is checked
    comptime_if_expression: $ => seq('comptime', $.if_expression),

    let_condition: $ => seq(
      'let',
      field('pattern', $._pattern),
      '=',
      field('value', $._expression),
    ),

    else_clause: $ => seq('else', choice($.block, $.if_expression)),

    // EMatch
    match_expression: $ => seq(
      'match',
      field('value', $._expression),
      field('body', $.match_block),
    ),

    match_block: $ => seq(
      '{',
      repeat($._arm_sep),
      // an arm must be followed by a newline, `,` or the closing brace
      repeat(seq($.match_arm, repeat1($._arm_sep))),
      optional($.match_arm),
      '}',
    ),

    _arm_sep: $ => choice($._newline, ','),

    // Arm
    match_arm: $ => seq(
      field('pattern', $._pattern),
      repeat(seq('|', field('pattern', $._pattern))),
      optional(seq('if', field('guard', $._expression))),
      '=>',
      field('value', choice(
        $._expression,
        $.return_statement,
        $.break_statement,
        $.continue_statement,
        $.assert_statement,
      )),
    ),

    // ---- patterns
    _pattern: $ => choice(
      $.wildcard_pattern,
      $.identifier,
      $.mut_pattern,
      $.scoped_identifier,
      $.integer_literal,
      $.negative_literal,
      $.boolean_literal,
      $.string_literal,
      $.raw_string_literal,
      $.multiline_string_literal,
      $.variant_pattern,
      $.range_pattern,
      $.record_pattern,
      $.tuple_pattern,
      $.parenthesized_pattern,
    ),

    // PRange (docs/compiler.md, "C8.30"): inclusive, integer literals
    range_pattern: $ => seq(
      field('start', choice($.integer_literal, $.negative_literal)),
      '..=',
      field('end', choice($.integer_literal, $.negative_literal)),
    ),

    // PRecord: `P { x, y: pat, .. }`
    record_pattern: $ => seq(
      field('name', choice($.identifier, $.scoped_identifier)),
      '{',
      optional(seq($.field_pattern, repeat(seq(',', $.field_pattern)), optional(','))),
      optional(alias('..', $.rest_pattern)),
      '}',
    ),

    // PField: `x` binds the field, `x: pat` matches it
    field_pattern: $ => seq(
      field('name', $.identifier),
      optional(seq(':', field('pattern', $._pattern))),
    ),

    // PName with the mutable flag (docs/compiler.md, "C8.6"): `mut x`
    mut_pattern: $ => seq($.mutable_specifier, field('name', $.identifier)),

    // PWild
    wildcard_pattern: _ => '_',

    // PName with a qualifier; the compiler keeps the last segment of `a.b.C`
    scoped_identifier: $ => seq(
      field('path', $.identifier),
      repeat1(seq('.', field('name', $.identifier))),
    ),

    // PInt with the negated flag
    negative_literal: $ => seq('-', $.integer_literal),

    // PVariant
    variant_pattern: $ => seq(
      field('name', choice($.identifier, $.scoped_identifier)),
      '(',
      commaSep($._pattern),
      ')',
    ),

    // PTuple; `()` and `(p)` are accepted (the compiler treats `(p)` as p)
    tuple_pattern: $ => choice(
      seq('(', ')'),
      seq('(', $._pattern, ',', commaSep($._pattern), ')'),
    ),

    parenthesized_pattern: $ => seq('(', $._pattern, ')'),

    // ---- terminals
    identifier: _ => /[A-Za-z_][A-Za-z0-9_]*/,


    // EInt: decimal or hex, `_` allowed after the first digit
    integer_literal: _ => token(choice(
      /0[xX][0-9a-fA-F_]+/,
      /[0-9][0-9_]*/,
    )),

    // EFloat (eider-lang #43): a fraction, an exponent, or an `f32`/`f64` suffix makes a float;
    // `1.` and `t.0.1` stay an integer and dots (the lexer there only takes an integer)
    float_literal: _ => token(choice(
      /[0-9][0-9_]*\.[0-9][0-9_]*([eE][+-]?[0-9][0-9_]*)?(f32|f64)?/,
      /[0-9][0-9_]*[eE][+-]?[0-9][0-9_]*(f32|f64)?/,
      /[0-9][0-9_]*(f32|f64)/,
    )),

    // EStr
    // EStr, or EFmt when it interpolates: `"text {expr:spec} {{braces}}"`
    string_literal: $ => seq(
      '"',
      repeat(choice(
        alias(token.immediate(prec(1, /[^"\\{}\n]+/)), $.string_content),
        $.escape_sequence,
        $.brace_escape,
        $.interpolation,
      )),
      token.immediate('"'),
    ),

    // docs/compiler.md, "C8.17": `\n \r \t \" \\`, `\x00`..`\x7f`, `\u{...}` (1 to 6 hex digits)
    escape_sequence: _ => token.immediate(choice(
      /\\[nrt"\\]/,
      // in a `"""` string: a line joined to the next
      /\\\r?\n/,
      /\\x[0-7][0-9a-fA-F]/,
      /\\u\{[0-9a-fA-F]{1,6}\}/,
    )),

    // EBytes (eider-lang#266): `b"..."`, a List[u8]; every byte, no interpolation
    byte_string_literal: $ => seq(
      'b"',
      repeat(choice(
        alias(token.immediate(prec(1, /[^"\\\n]+/)), $.string_content),
        alias($.byte_escape_sequence, $.escape_sequence),
      )),
      token.immediate('"'),
    ),

    // `\n \r \t \" \\ \0`, `\x00`..`\xff`, `\u{...}`
    byte_escape_sequence: _ => token.immediate(choice(
      /\\[nrt"\\0]/,
      /\\x[0-9a-fA-F]{2}/,
      /\\u\{[0-9a-fA-F]{1,6}\}/,
    )),

    // EBool
    boolean_literal: _ => choice('true', 'false'),

    line_comment: _ => token(seq('//', /[^\n]*/)),

    block_comment: _ => token(seq('/*', /[^*]*\*+([^/*][^*]*\*+)*/, '/')),
  },
});

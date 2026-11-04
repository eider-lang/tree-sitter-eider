; Highlights for Eider (nvim-treesitter capture names). Later patterns win in Neovim.

; ---- identifiers
(identifier) @variable

((identifier) @variable.builtin
  (#eq? @variable.builtin "_"))

(self) @variable.builtin

((identifier) @constant
  (#lua-match? @constant "^[A-Z][A-Z0-9_]+$"))

(type_identifier) @type

((type_identifier) @type.builtin
  (#any-of? @type.builtin
    "i8" "i16" "i32" "i64" "i128" "u8" "u16" "u32" "u64" "u128" "isize" "usize"
    "f32" "f64" "bool" "str" "Self"))

; the language's built-in generic and prelude types
((type_identifier) @type.builtin
  (#any-of? @type.builtin
    "String" "List" "Map" "Box" "Ref" "Option" "Result" "Ordering" "Mutex" "Chan" "Task"))

; the prelude's operation traits (docs/compiler.md, "C8.4", "C8.21", "C8.23")
((type_identifier) @type.builtin
  (#any-of? @type.builtin
    "Copy" "Eq" "Ord" "Hash" "Show" "Iter" "Drop" "From" "Default"))

(field_identifier) @variable.member

((field_identifier) @constant
  (#lua-match? @constant "^[A-Z][A-Z0-9_]+$"))

(parameter
  name: (identifier) @variable.parameter)

(lambda_parameter
  name: (identifier) @variable.parameter)

(named_argument
  name: (identifier) @variable.parameter)

; loop labels: `rows: for ...`, `break rows`
(label) @label

(capability) @attribute

(module_declaration
  name: (identifier) @module)

(import_declaration
  alias: (identifier) @module)

; dotted imports: `import std.encoding as enc`, `import std.{bytes, fs as files}`
(module_path
  (identifier) @module)

(import_member
  alias: (identifier) @module)

(scoped_type_identifier
  path: (identifier) @module)

; ---- declarations
(function_declaration
  name: (identifier) @function)

(function_signature
  name: (identifier) @function)

(declaration_list
  (function_declaration
    name: (identifier) @function.method))

(declaration_list
  (function_signature
    name: (identifier) @function.method))

(type_declaration
  name: (type_identifier) @type.definition)

(type_alias_declaration
  name: (type_identifier) @type.definition)

(trait_declaration
  name: (type_identifier) @type.definition)

(field_declaration
  name: (field_identifier) @property)

(variant_field
  name: (field_identifier) @property)

(variant
  name: (identifier) @constructor)

(const_declaration
  name: (identifier) @constant)

(test_declaration
  name: (string_literal) @string.special)

; ---- calls
(call_expression
  function: (identifier) @function.call)

; `Some(x)`, `Rect(1, 2)`: capitalised callees are constructors (variants or records)
(call_expression
  function: (identifier) @constructor
  (#lua-match? @constructor "^[A-Z]"))

((call_expression
  function: (identifier) @function.builtin)
  (#any-of? @function.builtin "print" "println" "eprint" "eprintln" "panic" "embed"))

(method_call_expression
  method: (field_identifier) @function.method.call)

; `List.new()`, `Map.with_capacity(4)`: a capitalised receiver is a type
(method_call_expression
  receiver: (identifier) @type
  (#lua-match? @type "^[A-Z]"))

(field_expression
  value: (identifier) @type
  (#lua-match? @type "^[A-Z][a-z]"))

; `alias.Name` (enum variants or types through a module alias)
(field_expression
  field: (field_identifier) @constructor
  (#lua-match? @constructor "^[A-Z][a-z]"))

; ---- patterns
(variant_pattern
  name: (identifier) @constructor)

(variant_pattern
  name: (scoped_identifier
    name: (identifier) @constructor))

(scoped_identifier
  path: (identifier) @module)

(match_arm
  pattern: (identifier) @constructor
  (#lua-match? @constructor "^[A-Z]"))

(match_arm
  pattern: (scoped_identifier
    name: (identifier) @constructor))

(wildcard_pattern) @variable.builtin

; docs/compiler.md, "C8.30"
(record_pattern
  name: (identifier) @type)

(field_pattern
  name: (identifier) @variable.member)

(rest_pattern) @punctuation.special

(range_pattern
  "..=" @operator)

; ---- literals
(integer_literal) @number
(float_literal) @number.float

(negative_literal) @number

(boolean_literal) @boolean

; `()`, the unit value
(unit_expression) @constant.builtin

(string_literal) @string

; docs/compiler.md, "C8.28": raw and multi-line strings; `{...}` inside any string
[
  (raw_string_literal)
  (multiline_string_literal)
] @string

(escape_sequence) @string.escape

(brace_escape) @string.escape

(interpolation
  "{" @punctuation.special
  "}" @punctuation.special)

(format_spec) @string.special

(import_declaration
  path: (string_literal) @string.special.path)

(extern_modifier
  abi: (string_literal) @string.special)

(line_comment) @comment @spell

(block_comment) @comment @spell

((line_comment) @comment.documentation
  (#lua-match? @comment.documentation "^///[^/]"))

((line_comment) @comment.documentation
  (#lua-match? @comment.documentation "^///$"))

; ---- attributes (eider-lang docs/compiler.md, "C8.40", grouped `@[...]` "C8.60")
(attribute_list
  "@" @attribute)

(attribute
  name: (identifier) @attribute)

(attribute
  member: (identifier) @attribute)

(attribute_argument
  key: (field_identifier) @variable.parameter)

(attr_declaration
  name: (type_identifier) @attribute)

; ---- comptime reflection ("C8.41")
(reflection
  kind: _ @function.builtin)

(attr_expression
  kind: _ @function.builtin)

(is_enum_expression
  kind: _ @function.builtin)

(comptime_for_statement
  "comptime" @keyword.modifier)

(comptime_if_expression
  "comptime" @keyword.modifier)

; ---- keywords
[
  "const"
  "let"
  "attr"
  "type"
  "trait"
  "impl"
  "test"
  "module"
  (mutable_specifier)
] @keyword

"fn" @keyword.function

[
  "import"
] @keyword.import

[
  "if"
  "else"
  "match"
] @keyword.conditional

[
  "while"
  "for"
  "in"
  "break"
  "continue"
] @keyword.repeat

"return" @keyword.return

; docs/compiler.md, "C8.29"
(defer_keyword) @keyword

"assert" @keyword.debug

[
  "as"
] @keyword.operator

(import_declaration
  "as" @keyword.import)

(import_member
  "as" @keyword.import)

[
  (visibility_modifier)
  (inout_modifier)
  (comptime_modifier)
  "extern"
  "export"
  "unsafe"
  "uses"
  "inout"
] @keyword.modifier

(dyn_type
  "dyn" @keyword)

; ---- operators and punctuation
[
  "+"
  "-"
  "*"
  "/"
  "%"
  "+%"
  "-%"
  "*%"
  "=="
  "!="
  "<"
  "<="
  ">"
  ">="
  "&&"
  "||"
  "!"
  "="
  "+="
  "-="
  "*="
  "/="
  "%="
  "&="
  "|="
  "^="
  "<<="
  ">>="
  "&"
  "|"
  "^"
  "~"
  "<<"
  ">>"
  ".."
  "?"
] @operator

(lambda_parameters
  "|" @punctuation.bracket)

; `||` (a lambda without parameters) is a leaf lambda_parameters node
((lambda_parameters) @punctuation.bracket
  (#eq? @punctuation.bracket "||"))

(variant_list
  "|" @punctuation.delimiter)

(match_arm
  "|" @operator)

[
  "->"
  "=>"
] @punctuation.special

[
  "("
  ")"
  "["
  "]"
  "{"
  "}"
] @punctuation.bracket

[
  ","
  "."
  ":"
  ";"
] @punctuation.delimiter

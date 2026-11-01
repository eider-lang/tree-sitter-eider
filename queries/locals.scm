; Scopes
[
  (source_file)
  (block)
  (function_declaration)
  (function_signature)
  (lambda_expression)
  (for_statement)
  (while_statement)
  (match_arm)
  (if_expression)
  (impl_declaration)
  (trait_declaration)
  (type_declaration)
] @local.scope

; Definitions
(import_declaration
  alias: (identifier) @local.definition.import)

(import_member
  alias: (identifier) @local.definition.import)

; without `as`, a dotted import binds its last segment (`import std.fs` binds `fs`)
(import_declaration
  path: (module_path
    (identifier) @local.definition.import .)
  !alias
  !group)

(import_member
  path: (module_path
    (identifier) @local.definition.import .)
  !alias)

(function_declaration
  name: (identifier) @local.definition.function)

(function_signature
  name: (identifier) @local.definition.function)

(type_declaration
  name: (type_identifier) @local.definition.type)

(type_alias_declaration
  name: (type_identifier) @local.definition.type)

(trait_declaration
  name: (type_identifier) @local.definition.type)

(type_parameter
  name: (type_identifier) @local.definition.type)

(variant
  name: (identifier) @local.definition.enum)

(field_declaration
  name: (field_identifier) @local.definition.field)

(const_declaration
  name: (identifier) @local.definition.constant)

(parameter
  name: (identifier) @local.definition.parameter)

(lambda_parameter
  name: (identifier) @local.definition.parameter)

(let_declaration
  name: (identifier) @local.definition.var)

(let_declaration
  pattern: (_
    (identifier) @local.definition.var))

(for_statement
  variable: (identifier) @local.definition.var)

(match_arm
  pattern: (identifier) @local.definition.var)

(variant_pattern
  (identifier) @local.definition.var)

(tuple_pattern
  (identifier) @local.definition.var)

(let_condition
  pattern: (identifier) @local.definition.var)

; `P { x }` binds x (docs/compiler.md, "C8.30")
(field_pattern
  !pattern
  name: (identifier) @local.definition.var)

; `mut x` in any pattern (docs/compiler.md, "C8.6")
(mut_pattern
  name: (identifier) @local.definition.var)

; References
(identifier) @local.reference

(type_identifier) @local.reference

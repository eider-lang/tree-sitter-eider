[
  (block)
  (match_block)
  (declaration_list)
  (record_body)
  (arguments)
  (parameters)
  (array_expression)
  (list_expression)
  (tuple_expression)
  (type_arguments)
  (type_parameters)
  (variant_fields)
  (function_type_parameters)
  (tuple_type)
  (tuple_pattern)
  (import_group)
] @indent.begin

; a sum type's variants and multi-line expressions hang one level in
(type_declaration
  body: (variant_list)) @indent.begin

(let_declaration
  value: (_) @indent.begin)

(assignment_statement
  right: (_) @indent.begin)

(match_arm
  value: (_) @indent.begin)

(lambda_expression
  body: (_) @indent.begin)

(binary_expression) @indent.begin

; but a block on the same line (`let x = {`, `=> {`) only indents once
(let_declaration
  value: [
    (block)
    (match_expression)
    (if_expression)
    (unsafe_block)
  ] @indent.dedent)

[
  "}"
  "]"
  ")"
] @indent.end

[
  "}"
  "]"
  ")"
] @indent.branch

(else_clause
  "else" @indent.branch)

[
  (line_comment)
  (string_literal)
] @indent.ignore

(block_comment) @indent.auto

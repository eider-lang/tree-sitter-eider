; nvim-treesitter-textobjects captures

; functions
(function_declaration
  body: (block
    .
    "{"
    _+ @function.inner
    "}")) @function.outer

(function_declaration) @function.outer

(function_signature) @function.outer

(test_declaration
  body: (block
    .
    "{"
    _+ @function.inner
    "}")) @function.outer

(lambda_expression
  body: (_) @function.inner) @function.outer

; types, traits and impls
(type_declaration
  body: (_) @class.inner) @class.outer

(type_alias_declaration
  type: (_) @class.inner) @class.outer

(trait_declaration
  body: (declaration_list
    .
    "{"
    _+ @class.inner
    "}")) @class.outer

(impl_declaration
  body: (declaration_list
    .
    "{"
    _+ @class.inner
    "}")) @class.outer

; parameters and arguments
(parameters
  "," @parameter.outer
  .
  (parameter) @parameter.inner @parameter.outer)

(parameters
  .
  (parameter) @parameter.inner @parameter.outer
  .
  ","? @parameter.outer)

(arguments
  "," @parameter.outer
  .
  (_) @parameter.inner @parameter.outer)

(arguments
  .
  (_) @parameter.inner @parameter.outer
  .
  ","? @parameter.outer)

(lambda_parameters
  (lambda_parameter) @parameter.inner @parameter.outer)

(type_parameters
  (type_parameter) @parameter.inner @parameter.outer)

; blocks
(block
  .
  "{"
  _+ @block.inner
  "}") @block.outer

(unsafe_block) @block.outer

(match_block
  .
  "{"
  _+ @block.inner
  "}") @block.outer

; calls
(call_expression
  arguments: (arguments
    .
    "("
    _+ @call.inner
    ")")) @call.outer

(call_expression) @call.outer

(method_call_expression
  arguments: (arguments
    .
    "("
    _+ @call.inner
    ")")) @call.outer

(method_call_expression) @call.outer

; control flow
(if_expression
  consequence: (block) @conditional.inner) @conditional.outer

(else_clause
  (block) @conditional.inner)

(match_expression
  body: (match_block) @conditional.inner) @conditional.outer

(match_arm
  value: (_) @conditional.inner) @conditional.outer

(while_statement
  body: (block) @loop.inner) @loop.outer

(for_statement
  body: (block) @loop.inner) @loop.outer

; a labeled loop (`rows: for ...`) includes its label
(labeled_statement) @loop.outer

(return_statement
  (_)? @return.inner) @return.outer

; statements and assignments
(block
  (_) @statement.outer)

(let_declaration
  name: (_)? @assignment.lhs
  pattern: (_)? @assignment.lhs
  value: (_) @assignment.rhs @assignment.inner) @assignment.outer

(assignment_statement
  left: (_) @assignment.lhs
  right: (_) @assignment.rhs @assignment.inner) @assignment.outer

; comments and numbers
[
  (line_comment)
  (block_comment)
] @comment.outer

(integer_literal) @number.inner
(float_literal) @number.inner

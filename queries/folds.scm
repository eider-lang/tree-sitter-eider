[
  (function_declaration)
  (type_declaration)
  (type_alias_declaration)
  (trait_declaration)
  (impl_declaration)
  (test_declaration)
  (const_declaration)
  (block)
  (match_block)
  (match_arm)
  (record_body)
  (declaration_list)
  (arguments)
  (parameters)
  (array_expression)
  (tuple_expression)
  (block_comment)
] @fold

; consecutive imports fold together
(import_declaration)+ @fold

; TODO/FIXME/NOTE highlighting inside comments (needs the `comment` parser)
([
  (line_comment)
  (block_comment)
] @injection.content
  (#set! injection.language "comment"))

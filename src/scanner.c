/*
 * External scanner for tree-sitter-eider: significant newlines.
 *
 * Eider's lexer turns line breaks into Newline tokens and its recursive-descent parser
 * (compiler/parse.ei) either uses them as terminators or skips them. In this grammar `\n`
 * is ordinary whitespace, except that whenever the parser could accept a terminator here
 * this scanner turns the next line break into one:
 *
 *   NEWLINE       ends a statement in a block or an arm in a match;
 *   ITEM_NEWLINE  separates top-level items and the methods of a trait or impl.
 *
 * Where no terminator is valid (after a binary operator, `=`, `=>`, inside brackets and
 * argument lists, ...) the scanner declines and the line break is skipped, which is exactly
 * what parse.ei's skip_nl() calls do there.
 *
 * parse.ei also looks past newlines in a few places (peek_nonnl). A line break followed (after
 * blank lines and comments) by one of these is not a terminator:
 *
 *   `else`        `if c { } \n else { }`
 *   `->`, `uses`  a return type or capability list on the next line of a signature
 *   `{`           a body on the next line of a trait method or extern fn (ITEM_NEWLINE only)
 *   `|`           the next variant of a sum type (ITEM_NEWLINE only; `||` does not count)
 *   `.`           a method chain or field access continued on the next line
 *                 (docs/compiler.md, "C8.25"; `..` does not count)
 *
 * The scanner keeps no state.
 */

#include "tree_sitter/parser.h"

#include <stdbool.h>

enum TokenType {
  NEWLINE,
  ITEM_NEWLINE,
  ERROR_SENTINEL,
};

void *tree_sitter_eider_external_scanner_create(void) { return NULL; }
void tree_sitter_eider_external_scanner_destroy(void *payload) { (void)payload; }
unsigned tree_sitter_eider_external_scanner_serialize(void *payload, char *buffer) {
  (void)payload;
  (void)buffer;
  return 0;
}
void tree_sitter_eider_external_scanner_deserialize(void *payload, const char *buffer, unsigned length) {
  (void)payload;
  (void)buffer;
  (void)length;
}

static inline void advance(TSLexer *lexer) { lexer->advance(lexer, false); }
static inline void skip(TSLexer *lexer) { lexer->advance(lexer, true); }

static inline bool is_ident_char(int32_t c) {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_';
}

/* Consume `word` and check that no identifier character follows. */
static bool match_word(TSLexer *lexer, const char *word) {
  for (const char *p = word; *p; p++) {
    if (lexer->lookahead != *p) return false;
    advance(lexer);
  }
  return !is_ident_char(lexer->lookahead);
}

/*
 * Skip whitespace, line breaks and comments after a line break (look-ahead only: the token
 * end has already been marked). Returns false at an unterminated block comment.
 */
static bool skip_blank(TSLexer *lexer) {
  for (;;) {
    int32_t c = lexer->lookahead;
    if (c == ' ' || c == '\t' || c == '\r' || c == '\n' || c == '\f' || c == '\v') {
      advance(lexer);
    } else if (c == '/') {
      advance(lexer);
      if (lexer->lookahead == '/') {
        while (!lexer->eof(lexer) && lexer->lookahead != '\n') advance(lexer);
      } else if (lexer->lookahead == '*') {
        advance(lexer);
        for (;;) {
          if (lexer->eof(lexer)) return false;
          if (lexer->lookahead == '*') {
            advance(lexer);
            if (lexer->lookahead == '/') {
              advance(lexer);
              break;
            }
          } else {
            advance(lexer);
          }
        }
      } else {
        return true; /* a lone `/`: not a continuation */
      }
    } else {
      return true;
    }
  }
}

bool tree_sitter_eider_external_scanner_scan(void *payload, TSLexer *lexer, const bool *valid_symbols) {
  (void)payload;
  /* During error recovery every symbol is valid; let the internal lexer handle it. */
  if (valid_symbols[ERROR_SENTINEL]) return false;
  bool stmt = valid_symbols[NEWLINE];
  bool item = valid_symbols[ITEM_NEWLINE];
  if (!stmt && !item) return false;

  while (lexer->lookahead == ' ' || lexer->lookahead == '\t' || lexer->lookahead == '\r' ||
         lexer->lookahead == '\f' || lexer->lookahead == '\v') {
    skip(lexer);
  }
  /* A comment before the line break is lexed as an extra first; we are called again after it. */
  if (lexer->lookahead != '\n') return false;
  advance(lexer);
  lexer->mark_end(lexer);
  lexer->result_symbol = stmt ? NEWLINE : ITEM_NEWLINE;

  if (!skip_blank(lexer)) return true;

  switch (lexer->lookahead) {
    case 'e':
      if (match_word(lexer, "else")) return false;
      break;
    case 'u':
      if (match_word(lexer, "uses")) return false;
      break;
    case '-':
      advance(lexer);
      if (lexer->lookahead == '>') return false;
      break;
    case '{':
      if (item) return false;
      break;
    case '.':
      advance(lexer);
      if (lexer->lookahead != '.') return false;
      break;
    case '|':
      advance(lexer);
      if (item && lexer->lookahead != '|') return false;
      break;
    default:
      break;
  }
  return true;
}

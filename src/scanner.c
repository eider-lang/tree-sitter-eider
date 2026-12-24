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
 *   an operator   `&& == != <= >= + / % ^ << >> +% -% *%`: the expression goes on
 *                 (docs/compiler.md, "C8.130"; `+=` and the like do not count)
 *
 * It also reads the string literals of docs/compiler.md, "C8.28" that a regular expression
 * can't: a raw string `r#"..."#` ends at `"` plus as many `#` as it began with, and a `"""`
 * string (raw or not) at the first line whose text starts with `"""`; the text of a plain
 * one is cut at each `{`, `}` and `\`, for the grammar's interpolations, brace escapes and
 * escapes.
 *
 * And `defer`/`errdefer` at the start of a statement are DEFER_KEYWORD only when a name or
 * `{` follows them on the line (compiler/parse.ei's at_defer); otherwise they are names.
 *
 * The scanner keeps no state.
 */

#include "tree_sitter/parser.h"

#include <stdbool.h>

enum TokenType {
  NEWLINE,
  ITEM_NEWLINE,
  ERROR_SENTINEL,
  RAW_STRING,
  ML_START,
  ML_CONTENT,
  ML_END,
  DEFER_KEYWORD,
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
 * end has already been marked). Returns false at an unterminated block comment. `slash` is
 * set when it read a `/` that begins no comment.
 */
static bool skip_blank(TSLexer *lexer, bool *slash) {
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
        *slash = true;
        return true;
      }
    } else {
      return true;
    }
  }
}

/*
 * At a binary operator that continues the expression of the line above (compiler/lex.ei's
 * `continues`): not `-`, `*`, `&`, `|`, `||`, `<` and `>`, and no assignment. Consumes what it reads.
 */
static bool at_operator(TSLexer *lexer) {
  int32_t c = lexer->lookahead;
  if (c != '&' && c != '=' && c != '!' && c != '<' && c != '>' && c != '+' && c != '-' && c != '*' && c != '%' &&
      c != '^') {
    return false;
  }
  advance(lexer);
  int32_t d = lexer->lookahead;
  switch (c) {
    case '&':
      return d == '&';
    case '=':
    case '!':
      return d == '=';
    case '<':
    case '>':
      if (d == '=') return true;
      if (d != c) return false;
      advance(lexer);
      return lexer->lookahead != '=';
    case '-':
    case '*':
      return d == '%';
    default: /* + % ^ */
      return d != '=';
  }
}

static inline bool is_hspace(int32_t c) { return c == ' ' || c == '\t'; }

/* After `"""` (or `f"""`): only spaces before the line break, which is consumed. */
static bool rest_of_line_blank(TSLexer *lexer) {
  while (is_hspace(lexer->lookahead) || lexer->lookahead == '\r') advance(lexer);
  if (lexer->lookahead != '\n') return false;
  advance(lexer);
  return true;
}

/* Three quotes at the cursor (consumed as far as they match). */
static bool three_quotes(TSLexer *lexer) {
  for (int i = 0; i < 3; i++) {
    if (lexer->lookahead != '"') return false;
    advance(lexer);
  }
  return true;
}

/* The lines of a `"""` string up to and including its closing `"""`. */
static bool scan_raw_lines(TSLexer *lexer) {
  for (;;) {
    while (is_hspace(lexer->lookahead)) advance(lexer);
    if (lexer->lookahead == '"') {
      advance(lexer);
      if (lexer->lookahead == '"') {
        advance(lexer);
        if (lexer->lookahead == '"') {
          advance(lexer);
          lexer->mark_end(lexer);
          lexer->result_symbol = RAW_STRING;
          return true;
        }
      }
    }
    while (!lexer->eof(lexer) && lexer->lookahead != '\n') advance(lexer);
    if (lexer->eof(lexer)) return false;
    advance(lexer);
  }
}

/* `r"..."` or `r#"..."#` (any number of `#`), on one line, or `r"""` and its lines. */
static bool scan_raw(TSLexer *lexer) {
  advance(lexer);
  unsigned hashes = 0;
  while (lexer->lookahead == '#') {
    advance(lexer);
    hashes++;
  }
  if (lexer->lookahead != '"') return false;
  advance(lexer);
  unsigned opening = 1; /* quotes read so far, when no `#` */
  while (hashes == 0 && opening < 3 && lexer->lookahead == '"') {
    advance(lexer);
    opening++;
    if (opening == 2) lexer->mark_end(lexer);
  }
  if (hashes == 0 && opening == 3) {
    while (is_hspace(lexer->lookahead) || lexer->lookahead == '\r') advance(lexer);
    if (lexer->lookahead == '\n') {
      advance(lexer);
      return scan_raw_lines(lexer);
    }
    /* `r"""x`: `r""` and then more literals (marked at the second quote) */
    lexer->result_symbol = RAW_STRING;
    return true;
  }
  if (hashes == 0 && opening == 2) {
    /* `r""` */
    lexer->mark_end(lexer);
    lexer->result_symbol = RAW_STRING;
    return true;
  }
  for (;;) {
    if (lexer->eof(lexer) || lexer->lookahead == '\n') return false;
    if (lexer->lookahead == '"') {
      advance(lexer);
      unsigned k = 0;
      while (k < hashes && lexer->lookahead == '#') {
        advance(lexer);
        k++;
      }
      if (k == hashes) {
        lexer->mark_end(lexer);
        lexer->result_symbol = RAW_STRING;
        return true;
      }
    } else {
      advance(lexer);
    }
  }
}

/* Inside a `"""` string: text up to a `{`, `}`, `\` or the closing line, or the closing
   `"""` itself (with the line break and indentation before it). A text token is never
   empty: an empty one would be returned again at the same place, without end. */
static bool scan_ml(TSLexer *lexer, const bool *valid_symbols) {
  bool has = false; /* the token has text */
  bool line_start = lexer->get_column(lexer) == 0;
  bool after_break = false; /* a line break was read on the way to this line */
  for (;;) {
    if (line_start) {
      /* the closing line: indentation, then `"""` */
      bool moved = false;
      while (is_hspace(lexer->lookahead)) {
        advance(lexer);
        moved = true;
      }
      unsigned q = 0;
      while (q < 3 && lexer->lookahead == '"') {
        advance(lexer);
        q++;
      }
      if (q == 3) {
        if (has) {
          /* the text before this line (its end is marked, before the line break) */
          if (!valid_symbols[ML_CONTENT]) return false;
          lexer->result_symbol = ML_CONTENT;
          return true;
        }
        if (!valid_symbols[ML_END]) return false;
        lexer->mark_end(lexer);
        lexer->result_symbol = ML_END;
        return true;
      }
      /* not the closing line: the line break before it and what was read of it are text */
      if (after_break || moved || q > 0) has = true;
      after_break = false;
      line_start = false;
    }
    int32_t c = lexer->lookahead;
    if (lexer->eof(lexer) || c == '{' || c == '}' || c == '\\') {
      if (!has || !valid_symbols[ML_CONTENT]) return false;
      lexer->mark_end(lexer);
      lexer->result_symbol = ML_CONTENT;
      return true;
    }
    if (c == '\n') {
      /* the text ends here if the next line closes the string */
      lexer->mark_end(lexer);
      advance(lexer);
      line_start = true;
      after_break = true;
      continue;
    }
    advance(lexer);
    has = true;
  }
}

/* `defer` or `errdefer` followed (after spaces) by a name or `{`. */
static bool scan_defer(TSLexer *lexer) {
  if (lexer->lookahead == 'e') {
    if (!match_word(lexer, "errdefer")) return false;
  } else if (!match_word(lexer, "defer")) {
    return false;
  }
  lexer->mark_end(lexer);
  while (is_hspace(lexer->lookahead)) advance(lexer);
  int32_t c = lexer->lookahead;
  if (c == '{' || c == '_' || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
    lexer->result_symbol = DEFER_KEYWORD;
    return true;
  }
  return false;
}

/* A string literal this scanner reads, at the cursor. */
static bool scan_literal(TSLexer *lexer, const bool *valid_symbols) {
  int32_t c = lexer->lookahead;
  if (c == 'r' && valid_symbols[RAW_STRING]) return scan_raw(lexer);
  if (c == '"' && valid_symbols[ML_START]) {
    if (!three_quotes(lexer) || !rest_of_line_blank(lexer)) return false;
    lexer->mark_end(lexer);
    lexer->result_symbol = ML_START;
    return true;
  }
  return false;
}

bool tree_sitter_eider_external_scanner_scan(void *payload, TSLexer *lexer, const bool *valid_symbols) {
  (void)payload;
  /* During error recovery every symbol is valid; let the internal lexer handle it. */
  if (valid_symbols[ERROR_SENTINEL]) return false;
  if (valid_symbols[ML_CONTENT] || valid_symbols[ML_END]) return scan_ml(lexer, valid_symbols);
  bool stmt = valid_symbols[NEWLINE];
  bool item = valid_symbols[ITEM_NEWLINE];
  bool lit = valid_symbols[RAW_STRING] || valid_symbols[ML_START];
  bool dk = valid_symbols[DEFER_KEYWORD];
  if (!stmt && !item && !lit && !dk) return false;

  while (lexer->lookahead == ' ' || lexer->lookahead == '\t' || lexer->lookahead == '\r' ||
         lexer->lookahead == '\f' || lexer->lookahead == '\v') {
    skip(lexer);
  }
  if (dk && (lexer->lookahead == 'd' || lexer->lookahead == 'e')) return scan_defer(lexer);
  if (lit && lexer->lookahead != '\n') return scan_literal(lexer, valid_symbols);
  if (!stmt && !item) {
    while (lexer->lookahead == ' ' || lexer->lookahead == '\t' || lexer->lookahead == '\r' ||
           lexer->lookahead == '\n' || lexer->lookahead == '\f' || lexer->lookahead == '\v') {
      skip(lexer);
    }
    if (dk && (lexer->lookahead == 'd' || lexer->lookahead == 'e')) return scan_defer(lexer);
    return scan_literal(lexer, valid_symbols);
  }
  /* A comment before the line break is lexed as an extra first; we are called again after it. */
  if (lexer->lookahead != '\n') return false;
  advance(lexer);
  lexer->mark_end(lexer);
  lexer->result_symbol = stmt ? NEWLINE : ITEM_NEWLINE;

  bool slash = false;
  if (!skip_blank(lexer, &slash)) return true;
  if (slash) return lexer->lookahead == '='; /* `/` continues, `/=` does not */

  switch (lexer->lookahead) {
    case 'e':
      if (match_word(lexer, "else")) return false;
      break;
    case 'u':
      if (match_word(lexer, "uses")) return false;
      break;
    case '-':
      advance(lexer);
      if (lexer->lookahead == '>' || lexer->lookahead == '%') return false;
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
      return !at_operator(lexer);
  }
  return true;
}

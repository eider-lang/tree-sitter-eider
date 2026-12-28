# tree-sitter-eider

**A [tree-sitter](https://tree-sitter.github.io/) grammar for [Eider](https://github.com/eider-lang/eider-lang): highlighting, folding,
indentation and text objects for editors, and syntax trees for tools.**

[Neovim](#neovim) · [What it covers](docs/reference.md) · [Development](docs/development.md)

> [!WARNING]
> **Alpha.** The grammar changes with Eider's minor versions, and node names can change with it. It is not in a package registry: you
> install it from a clone. It checks no meaning, and it [accepts a few things the compiler rejects](docs/reference.md#known-approximations).

- **The whole language.** Every construct that the compiler's parser accepts, from generics and capabilities to string interpolation.
- **Checked against real code.** The conformance check parses every file of the Eider repository that the compiler accepts, 1463 of them
  in Eider 0.11.2, without an error node.
- **Newlines as in Eider.** Statements end at a line break only where the compiler ends them, so chains and long expressions stay whole.
- **Queries included.** Highlights, scopes, folds, indents, injections, and text objects for functions, types, parameters, loops and more.
- **Keywords from the compiler.** They are generated from its own tables, so the two can't drift apart unnoticed.

## Get started

You need Node, and a C compiler to load the parser. The tree-sitter CLI comes with `npm install`, into `node_modules`.

```sh
git clone https://github.com/eider-lang/tree-sitter-eider.git
cd tree-sitter-eider
npm install
npx tree-sitter parse FILE.ei               # the syntax tree
npx tree-sitter highlight -p . FILE.ei      # the file in colour
```

## Neovim

With nvim-treesitter on its `main` branch, declare the parser in a `User TSUpdate` autocmd and add the filetype. Put the path of your
clone in `path`:

```lua
vim.filetype.add({ extension = { ei = "eider" } })

vim.api.nvim_create_autocmd("User", {
  pattern = "TSUpdate",
  callback = function()
    require("nvim-treesitter.parsers").eider = {
      install_info = { path = "~/tree-sitter-eider", queries = "queries" },
      tier = 2,
    }
  end,
})
```

Then `:TSInstall eider` (it runs `tree-sitter build`, so the CLI must be on `PATH`, e.g. `node_modules/.bin` of this repo).
`queries = "queries"` symlinks this repo's `queries/` into nvim-treesitter's install directory, so query edits apply on the next start
of Neovim. After a grammar change, rebuild with `:TSInstall! eider`. Enable the features for the filetype:

```lua
vim.api.nvim_create_autocmd("FileType", {
  pattern = "eider",
  callback = function()
    vim.treesitter.start()
    vim.wo[0][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
    vim.wo[0][0].foldmethod = "expr"
    vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    vim.bo.commentstring = "// %s"
  end,
})
```

(LazyVim does the `FileType` part itself for every installed parser.)

For diagnostics, completion and renames there is the language server, [eider-analyzer](https://github.com/eider-lang/eider-analyzer).

## Example

`double.ei`:

```rust
fn double(n: i32) -> i32 { n * 2 }
```

`npx tree-sitter parse double.ei` prints:

```text
(source_file [0, 0] - [1, 0]
  (function_declaration [0, 0] - [0, 34]
    name: (identifier [0, 3] - [0, 9])
    parameters: (parameters [0, 9] - [0, 17]
      (parameter [0, 10] - [0, 16]
        name: (identifier [0, 10] - [0, 11])
        type: (type_identifier [0, 13] - [0, 16])))
    return_type: (type_identifier [0, 21] - [0, 24])
    body: (block [0, 25] - [0, 34]
      (expression_statement [0, 27] - [0, 32]
        (binary_expression [0, 27] - [0, 32]
          left: (identifier [0, 27] - [0, 28])
          right: (integer_literal [0, 31] - [0, 32]))))))
```

## Queries

| File in `queries/` | For |
|---|---|
| `highlights.scm`, `locals.scm` | highlighting, and which name is which |
| `folds.scm`, `indents.scm` | folding and indentation |
| `injections.scm` | comments to the `comment` parser, if installed |
| `textobjects.scm` | nvim-treesitter-textobjects: functions, classes for types/traits/impls, parameters, calls, blocks, conditionals, loops, returns, assignments, statements, comments |

## Limits

- `alias.f(x)` and `alias.Name` parse as method calls and field accesses: the grammar can't know which names are import aliases.
- Some errors are not seen, such as `null` (it parses as an identifier) or an integer literal that is too large.
- The full list is in [Known approximations](docs/reference.md#known-approximations).

## Development

```sh
npx tree-sitter generate     # grammar.js -> src/parser.c (committed)
npx tree-sitter test         # test/corpus/*.txt
npm test                     # the corpus, then the conformance check against ../eider-lang
```

More, with the scripts that keep the grammar in step with the compiler, is in [docs/development.md](docs/development.md).

## License

Copyright 2026 klxdev. Licensed under the [Apache License, Version 2.0](LICENSE).

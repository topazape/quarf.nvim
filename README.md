# quarf.nvim

Write Quarto 2 documents in Neovim and run R cells through [arf.nvim](https://github.com/topazape/arf.nvim). [日本語](README.ja.md)

## Setup

Use Neovim 0.12+, R, `arf`, arf.nvim with [range validation](https://github.com/topazape/arf.nvim/pull/38) (`supports_range_validation`), and the Quarto 2 CLI (`q2`).
To render R cells, install `knitr` and `rmarkdown` in the R library used by q2.

For local checkouts with lazy.nvim, use the following plugin spec.

```lua
return {
  dir = vim.fn.expand("~/Develop/local/quarf.nvim"),
  ft = "quarto",
  dependencies = {
    { dir = vim.fn.expand("~/Develop/local/arf.nvim"), opts = {} },
    { "folke/snacks.nvim", opts = { image = { enabled = true } } },
  },
  opts = { cmd = "q2", math = true, delay = 350, inline = { border = "none" } },
}
```

R output has no extra border by default. Set `opts.inline = { border = "line" }` to add a separator. Other choices are `none`, `rounded`, `single`, and `double`. This setting affects only Quarf runs.

## Workflow

Open a `.qmd` file. Commands are buffer-local and no keys are mapped.

`:QuarfInsertCell` enters Insert mode on the blank code line. You can edit the generated label later. The default `cell = { label = "cell-%03d" }` starts at `cell-001` and increments the highest matching R cell number in the document, including beyond `cell-999`. Set `cell = { label = "fig-%02d" }` in `opts` for `fig-01`, or `cell = { label = false }` to insert without labels.

- Insert an R cell with `:QuarfInsertCell`. Use `:QuarfNextCell`, `:QuarfPrevCell` or `:QuarfListCells` to jump to the first code line. The picker shows labels and first lines, including unnamed and empty cells.
- `:QuarfSplitCell` splits before a line in the code body. The first cell keeps its options and the second follows your label setting.
- `:QuarfMergeCell` joins the next R cell, keeping the first cell’s options and dropping the second label. Only whitespace may separate the cells, and the second cell may have no other options.
- `:QuarfDeleteCell` removes the cell and one redundant blank line when applicable.
- Run the current cell or selected R lines with `:QuarfRun`. Use `:QuarfRunNext` to advance only when arf accepts the request, or `:QuarfRunAbove`, `:QuarfRunBelow` (includes current), and `:QuarfRunAll` for batches. Batch commands skip cells with `#| eval: false` or a simple fence option `eval=FALSE`. Explicit runs, selections and RunNext still run them.
- Before sending a queued range, Quarf checks that it still belongs to a closed R cell. An invalid range or newly disabled batch cell stops the remaining queue. Unrelated edits can shift ranges without cancelling them.
- Save and run `:QuarfRender` for the configured format or `:QuarfRender html` to override it. Use `:QuarfPreview`, `:QuarfLog`, and `:QuarfStop` to manage one q2 process at a time. q2 runs independently of the interactive R session.
- Use `:QuarfToggle` to edit raw fences. Cell borders stay visible across modes. Neovim's Quarto syntax highlights R. A Nerd Font supplies the R icon.

Colors follow the active colorscheme. `QuarfCell` uses the theme’s `DiagnosticInfo` background or a 5% tint of its foreground over `Normal`. Transparent editors stay transparent. `QuarfBorder` and `QuarfIcon` use the foregrounds of `FloatBorder` and `DiagnosticInfo`. `QuarfLabel` and `QuarfHeading` link to `Title`, and `QuarfOption` links to `Comment`. Explicit definitions of these Quarf groups take precedence.

Math previews preserve the source. Display math appears under the closing `$$`, and inline math opens a float under the cursor. Install Pandoc 3, Typst, snacks.nvim and use a terminal supporting inline images. Set `pandoc` to an executable path or use PATH. On macOS the plugin also checks Positron's bundled Pandoc. Only formulas convertible to Typst are supported. Set `math = false` to disable previews or adjust `delay` in milliseconds.

Math previews require [arf.image](https://github.com/topazape/arf.nvim/pull/39). Set `math_size = { max_width = 100, max_height = 30 }` to limit display equations in screen cells independently of R plots. Inline floats fit the editor window.

If conversion fails, the previous preview stays visible with **⚠ Outdated** beside the closing delimiter or on the inline formula’s source line. Fix the formula or restore the last valid version to clear the warning. No image is shown if there is no previous conversion.

## R commands

These buffer-local commands use arf.nvim from a Quarto document.

- Use `:QuarfSummary` for the object under the cursor or `:QuarfObjects` to pick one from the session.
- Open help under the cursor with `:QuarfHelp` or specify a topic with `:QuarfHelp stats::lm`. Use `:QuarfHelpSearch [query]` to search. Omit the query for a prompt.
- Open saved output under the cursor with `:QuarfOutput`. Copy the latest saved plot across all buffers with `:QuarfCopyPlot`.
- Clear results in the current buffer with `:QuarfClear`. R objects remain available.
- Use `:QuarfInterrupt` to interrupt evaluation and cancel queued runs while keeping the session.
- `:QuarfStopR` stops the automatically started R session and clears results in all buffers. It leaves external sessions alone. Use `:QuarfStop` to stop Render or Preview.

## Cell option completion

With [blink.cmp](https://github.com/saghen/blink.cmp) installed, type `#|` followed by a space at the top of a fenced R cell. Type `fig-` to narrow the list or `echo: ` to see value choices. Use your existing Blink keys to select and accept an item. Each suggestion includes English documentation and a YAML example.

Quarf suggests common [Quarto and knitr options](https://quarto.org/docs/reference/cells/cells-knitr.html), skipping keys already set in that cell. Enter free-form strings and numbers directly. Set `completion = { enabled = false }` in `opts` to disable the source. Blink is optional.

## Tests

Run from the repository root with `nvim -n --headless -u NONE -i NONE -l tests/run.lua`.
Run `tests/math.lua` for delayed conversions and cleanup. Run `tests/benchmark.lua` to measure a single-line edit on synthetic documents of 1,000 to 10,000 lines. It reports medians over 15 runs after four warmups. Parsing and drawing use Neovim. The math refresh measurement simulates cached PNGs and image placement, excluding external conversion and terminal rendering.
Run `tests/commands.lua` the same way to check R command delegation and buffer scope.
Run `tests/cell.lua` for parsing and `tests/execution.lua` for queue validation with a sibling arf.nvim checkout.
Run `tests/editing.lua` for cell commands and the picker. Run `tests/insert.lua` the same way to check numbering and immediate code entry.
Run `tests/completion.lua` the same way for option suggestions. For the live menu test with blink.cmp installed under lazy.nvim, use `nvim -n --headless -u NONE -i NONE -c 'luafile tests/blink.lua'`.
Use the same command with `tests/display.lua` for Snacks (installed under lazy.nvim with a simulated terminal) and `tests/integration.lua` for local arf, q2 and math tools. Both expect arf.nvim in the parent directory. Integration runs preview locally without opening a browser and exercises knitr when available.

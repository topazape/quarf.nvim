# quarf.nvim

English | [日本語](README.ja.md)

Edit Quarto 2 documents in Neovim and run R cells without leaving your `.qmd` file.

- Insert labeled cells, split or merge them, and jump by label or first line.
- Run a selection, a cell, or a sequence of cells. Inspect objects, output, and plots in the same R session.
- Preview equations as you write, then render or preview the saved document with `q2`.

## Requirements

Cell editing and navigation require Neovim 0.12+ with the `quarto` filetype. Add the tools you need for each workflow.

- **Interactive R** — Install R and the [arf CLI](https://github.com/eitsupi/arf) 0.7.1+ on your `PATH`. The [arf.nvim](https://github.com/topazape/arf.nvim) plugin manages the session. Use a version with `run_ranges()` validation.
- **Plots** — Enable [Snacks](https://github.com/folke/snacks.nvim) images, install ImageMagick, and use an inline-image terminal such as Kitty or Ghostty.
- **Math previews** — Use Typst, arf.nvim with `arf.image`, Snacks images, and a compatible terminal. Set `math = false` to disable previews.
- **Render and preview** — Install the Quarto 2 CLI (`q2`). To render R cells, install `knitr` and `rmarkdown` in the R library used by `q2`.
- **Cell option completion** — Install [blink.cmp](https://github.com/saghen/blink.cmp) if you want suggestions.

## Installation

Add this plugin specification to [lazy.nvim](https://github.com/folke/lazy.nvim). It installs the Neovim plugins. Install the external tools separately.

All shortcuts in the optional `keys` block start with `<LocalLeader>q`. `<LocalLeader>` defaults to `\`. Omit `keys` to leave all shortcuts unassigned.

```lua
return {
  "topazape/quarf.nvim",
  ft = "quarto",
  dependencies = {
    { "topazape/arf.nvim", opts = {} },
    { "folke/snacks.nvim", opts = { image = { enabled = true } } },
  },
  opts = {},
  keys = {
    -- R execution and session
    { "<LocalLeader>qr", "<Cmd>QuarfRun<CR>", ft = "quarto", desc = "Run R cell" },
    { "<LocalLeader>qr", ":QuarfRun<CR>", mode = "x", ft = "quarto", desc = "Run selected lines" },
    { "<LocalLeader>qR", "<Cmd>QuarfRunAll<CR>", ft = "quarto", desc = "Run all R cells" },
    { "<LocalLeader>qs", "<Cmd>QuarfStopR<CR>", ft = "quarto", desc = "Stop R session" },
    { "<LocalLeader>qi", "<Cmd>QuarfInterrupt<CR>", ft = "quarto", desc = "Interrupt R" },

    -- Results and plots
    { "<LocalLeader>qy", "<Cmd>QuarfCopyPlot<CR>", ft = "quarto", desc = "Copy latest plot" },
    { "<LocalLeader>qc", "<Cmd>QuarfClear<CR>", ft = "quarto", desc = "Clear results" },
    { "<LocalLeader>qo", "<Cmd>QuarfOutput<CR>", ft = "quarto", desc = "Open saved output" },

    -- Inspection and help
    { "<LocalLeader>qK", "<Cmd>QuarfSummary<CR>", ft = "quarto", desc = "Inspect R object" },
    { "<LocalLeader>ql", "<Cmd>QuarfObjects<CR>", ft = "quarto", desc = "List R objects" },
    { "<LocalLeader>qh", "<Cmd>QuarfHelp<CR>", ft = "quarto", desc = "Open R help" },
    { "<LocalLeader>qH", "<Cmd>QuarfHelpSearch<CR>", ft = "quarto", desc = "Search R help" },

    -- Cell execution
    { "<LocalLeader>qn", "<Cmd>QuarfRunNext<CR>", ft = "quarto", desc = "Run cell and move to next" },
    { "<LocalLeader>qu", "<Cmd>QuarfRunAbove<CR>", ft = "quarto", desc = "Run cells above" },
    { "<LocalLeader>qb", "<Cmd>QuarfRunBelow<CR>", ft = "quarto", desc = "Run cells below" },

    -- Cell navigation
    { "<LocalLeader>qj", "<Cmd>QuarfNextCell<CR>", ft = "quarto", desc = "Next cell" },
    { "<LocalLeader>qk", "<Cmd>QuarfPrevCell<CR>", ft = "quarto", desc = "Previous cell" },
    { "<LocalLeader>qf", "<Cmd>QuarfListCells<CR>", ft = "quarto", desc = "List cells" },

    -- Cell editing
    { "<LocalLeader>qa", "<Cmd>QuarfInsertCell<CR>", ft = "quarto", desc = "Insert cell" },
    { "<LocalLeader>qd", "<Cmd>QuarfDeleteCell<CR>", ft = "quarto", desc = "Delete cell" },
    { "<LocalLeader>qS", "<Cmd>QuarfSplitCell<CR>", ft = "quarto", desc = "Split cell" },
    { "<LocalLeader>qm", "<Cmd>QuarfMergeCell<CR>", ft = "quarto", desc = "Merge cells" },

    -- Quarto
    { "<LocalLeader>qv", "<Cmd>QuarfRender<CR>", ft = "quarto", desc = "Render document" },
    { "<LocalLeader>qp", "<Cmd>QuarfPreview<CR>", ft = "quarto", desc = "Preview document" },
    { "<LocalLeader>qP", "<Cmd>QuarfStop<CR>", ft = "quarto", desc = "Stop Quarto process" },
    { "<LocalLeader>qL", "<Cmd>QuarfLog<CR>", ft = "quarto", desc = "Open Quarto log" },
    { "<LocalLeader>qt", "<Cmd>QuarfToggle<CR>", ft = "quarto", desc = "Toggle decorations" },
  },
}
```

## Quick start

Open a `.qmd` file and paste this cell.

````markdown
```{r}
#| label: example
x <- c(2, 4, 6)
mean(x)
```
````

1. On `mean(x)`, press `\qr` (`:QuarfRun`). The result should include `4`. Use the same keys in Visual mode to run selected lines.
2. Move to `x` and press `\qK` (`:QuarfSummary`) to inspect the object.
3. Press `\qa` (`:QuarfInsertCell`) to start a new labeled cell in Insert mode.
4. Save the file and press `\qp` (`:QuarfPreview`). Use `\qP` (`:QuarfStop`) to end the preview.

## Commands

Commands are local to Quarto buffers. See `:help quarf` for details.

### Edit and navigate

- `:QuarfInsertCell` inserts a cell below the current cell or line, replacing an empty line outside a cell.
- `:QuarfNextCell` and `:QuarfPrevCell` skip options and leading blank lines. Empty cells remain reachable.
- `:QuarfListCells` opens a picker with labels and first lines, including unnamed and empty cells.
- `:QuarfSplitCell` splits before the cursor line in the code body. The first cell keeps its options. The second follows `cell.label`.
- `:QuarfMergeCell` joins the next R cell and drops its label. Only blank lines may separate the cells. Other options in the second cell prevent merging.
- `:QuarfDeleteCell` removes the cell and at most one redundant blank line.
- `:QuarfToggle` hides or restores decorations and math previews. Hide decorations to edit raw fences.

### Run R code

- `:QuarfRun` runs the current cell. With a Visual selection or line range, it runs only the selected lines inside R cells.
- `:QuarfRunNext` moves to the next cell only when arf accepts the request.
- `:QuarfRunAbove` runs preceding cells. `:QuarfRunBelow` includes the current cell and those after it. `:QuarfRunAll` runs the whole document in order.

Only closed R cells containing code are submitted. Batch commands skip cells with `#| eval: false` or a simple `eval=FALSE` fence option. Explicit runs, including selections and `:QuarfRunNext`, still run them.

Editing a queued range or making it ineligible stops the batch before that range. Edits elsewhere can shift the tracked lines without cancelling the batch.

### Inspect and control R

- `:QuarfSummary` shows a summary of the object under the cursor. `:QuarfObjects` lists objects in the session.
- `:QuarfHelp [topic]` opens help for a topic such as `stats::lm` or the name under the cursor. `:QuarfHelpSearch [query]` prompts if you omit the query.
- `:QuarfOutput` opens saved text under the cursor. `:QuarfCopyPlot` copies the latest saved plot across buffers.
- `:QuarfClear` removes results from the current buffer and keeps R objects.
- `:QuarfInterrupt` interrupts evaluation and cancels queued runs while keeping the session.
- `:QuarfStopR` stops the automatically started R session and clears results in all buffers. External sessions are unaffected.

### Render and preview

Save the document first. Only one `q2` job can run at a time across Neovim. It runs independently of the interactive R session.

- `:QuarfRender` uses the document or project format. `:QuarfRender html` overrides it for one run.
- `:QuarfPreview` starts a live preview. `:QuarfLog` opens the latest job log.
- `:QuarfStop` stops the active `q2` job and leaves R running.

## Configuration

These are the defaults. Override individual fields in lazy.nvim’s `opts` or pass a table to `require("quarf").setup()`.

```lua
opts = {
  cmd = "q2",
  cell = { label = "cell-%03d", style = "classic" },
  inline = { border = "none" },
  completion = { enabled = true },
  math = true,
  delay = 350,
  math_size = { max_width = 100, max_height = 30 },
}
```

- `cell.style` controls decorations for R cells and YAML front matter. `"classic"` (default) draws horizontal rules. `"minimal"` shades the whole block without rules. Both styles right-align the cell label or `YAML`.
- `cell.label` uses the highest matching R cell number plus one. The default starts at `cell-001` and continues beyond `cell-999`. Use `"fig-%02d"` for `fig-01` or `false` to omit labels.
- `inline.border` controls R output in Quarto buffers only. Choose `"none"`, `"line"`, `"rounded"`, `"single"`, or `"double"`.
- `cmd` selects the Quarto 2 executable.

### Cell option completion

With blink.cmp, type `#| ` at the top of a closed R cell. Try `#| fig-` to filter keys or `#| echo: ` for values. Suggestions include examples and omit keys already set in the cell. Set `completion.enabled = false` to disable this source.

### Math previews

Display equations appear below the closing `$$`. Hover over inline math such as `$x^2$` to open a float. If conversion fails, **⚠ Outdated** marks the last successful preview until you fix or revert the formula.

`delay` is the wait after an edit in milliseconds. `math_size` limits display equations in columns and rows independently of R plots.

Install the Typst CLI (`brew install typst` on macOS). For LaTeX math, Typst automatically downloads [MiTeX 0.2.8](https://typst.app/universe/package/mitex/) on first use. Subsequent previews use the local cache and work offline.

````markdown
$$
\bar{x} = \frac{1}{n}\sum_{i=1}^{n} x_i
$$

```{=typst}
$ bar(x) = 1/n sum_(i=1)^n x_i $
```
````

A raw `{=typst}` block previews directly below its closing fence if it contains a single `$...$` equation without `#` code. Each preview is independent of document macros. For PDF output with raw Typst, use `format: typst`. HTML and LaTeX output omit raw Typst blocks.

### Highlight groups

Override `QuarfCell`, `QuarfBorder`, `QuarfIcon`, `QuarfLabel`, `QuarfHeading`, or `QuarfOption` in your colorscheme. See `:help quarf-highlights` for defaults. A Nerd Font supplies the R icon.

## License

[MIT](LICENSE)

# quarf.nvim

English | [日本語](README.ja.md)

Edit and run R cells in Quarto documents (`.qmd`) in Neovim. Results appear below each cell.

## Run your first R cell

To run R cells in **Neovim 0.12+**, install the following tools and plugins.

- **External tools** — Install [R](https://cran.r-project.org/) and the [arf CLI](https://github.com/eitsupi/arf#installation) 0.7.1+ on your `PATH`. On macOS with R already installed, run `brew install arf`.
- **Neovim plugins** — Add the following to [lazy.nvim](https://github.com/folke/lazy.nvim) to install quarf.nvim and [arf.nvim](https://github.com/topazape/arf.nvim), which manages the R session.

```lua
return {
  "topazape/quarf.nvim",
  version = "*",
  ft = "quarto",
  dependencies = {
    { "topazape/arf.nvim", version = "^1.4.4", opts = {} },
  },
  opts = { math = false },
}
```

1. Restart Neovim and open a file with `:edit demo.qmd`.
2. Run `:QuarfInsertCell` and type `mean(c(2, 4, 6))` in the new R cell.
3. Press `Esc` and run `:QuarfRun` on that line. You should see **`[1] 4`** below the cell.

You can run R and view text output without the Quarto CLI or Typst. For editing and navigation alone, omit `dependencies` from the example and skip R and the arf CLI.

## Optional features

| Feature | What to add | Try it |
| --- | --- | --- |
| Inline R plots | Snacks images and a compatible terminal | Run `plot(1:5)` in an R cell |
| Math previews | Snacks images, a compatible terminal, and the [Typst CLI](https://github.com/typst/typst#installation) | Set `math = true` above and move the cursor over `$x^2$` in the text |
| Document rendering and preview | [Quarto 2 CLI](https://github.com/quarto-dev/q2#installing) (`q2`), plus `rmarkdown` for documents with R cells | Save and run `:QuarfRender` or `:QuarfPreview` |
| Cell option completion | [blink.cmp](https://github.com/saghen/blink.cmp) | Type `#\| fig-` at the top of a cell |

### Show plots and equations

Both features use arf.nvim and a terminal such as Kitty or Ghostty. Add this line below arf.nvim in `dependencies`. If you already use [snacks.nvim](https://github.com/folke/snacks.nvim), enable `image` in your existing settings.

```lua
{ "folke/snacks.nvim", opts = { image = { enabled = true } } },
```

### Render a PDF with Typst

For `format: typst`, Quarto 2.0.56 requires both Typst and Pandoc 3.13 or later. Put both executables on `PATH` or point `QUARTO_TYPST` and `QUARTO_PANDOC` to them. On macOS, run `brew install typst pandoc`.

### Render documents with R cells

Run `install.packages("rmarkdown")` in the R installation used by `q2`. This also installs `knitr` (1.44+ required). See [Quarto 2's R setup guide](https://github.com/quarto-dev/q2/blob/main/docs/guides/authoring/knitr.qmd#installation).

With rv, install `rmarkdown` in the project library. `:QuarfRender` and `:QuarfPreview` run `rv library` in the nearest directory containing `rproject.toml`, starting at the document directory. They prepend that path to `R_LIBS` for the q2 job only. The working directory stays at the document. If lookup fails, Quarf warns and uses the existing environment.

### Troubleshooting

- If commands are missing, check that `:set filetype?` returns `filetype=quarto` in your `.qmd` file.
- If R fails to start, check `:!R --version` and `:!arf --version` inside Neovim.

## Commands

Commands are local to Quarto buffers. See `:help quarf` for details.

### Create YAML front matter

Run `:QuarfInsertYaml` to choose a format. Pass a format directly, such as `:QuarfInsertYaml html` or `:QuarfInsertYaml typst`, to include that format and the common settings. Other format names work too. To retain multiple formats, run without an argument and choose **Keep configured formats**.

- Move with `j` / `k` to read descriptions. Press `Enter` or `Space` to edit, `x` to unset and `r` to restore the default. `Tab` switches between the form and live preview.
- Press `v` for diagnostics or `m` for effective metadata including project settings. Both send the unsaved document to `q2 lsp`. These checks are optional. Insertion works without `q2`.
- Press `i` to insert at the top of the document or `q` / `Esc` to cancel. Existing front matter is left untouched.
- Press `e` to switch to direct YAML editing for the rest of this session. Insert the result with `Ctrl-S` in Normal mode.
- Choose `today`, `now` or `last-modified` for `date`, or enter a fixed date as `YYYY-MM-DD`. Set `date-format` separately to control display. For example, `iso` gives `2026-12-04` and `YYYY年M月D日` gives `2026年12月4日`.
- Choose `lang` by name and code, or enter a language tag. Omit it to inherit the project language, which defaults to English (`en`). Quarf only writes `editor` when supplied explicitly.
- `execute` sets rendering defaults. For example, with `echo: false` in the document, put `#| echo: true` at the top of one R cell to show its code.

In lazy.nvim's `opts` or `setup()`, use the same nesting as Quarto. Keys outside the form and multiple authors are preserved. This example sets 400 dpi for the document and 150 dpi for HTML.

```lua
yaml = {
  defaults = {
    author = { name = "A. Smith", affiliation = "Data Lab" },
    date = "today",
    ["date-format"] = "iso",
    ["fig-dpi"] = 400,
    execute = { echo = false, warning = false },
    format = {
      html = { theme = "cosmo", ["fig-dpi"] = 150 },
      typst = { fontsize = "9pt", monofont = "Berkeley Mono" },
    },
  },
},
```

To preserve comments, tags and key order, set `yaml.defaults` to a literal YAML string and run `:QuarfInsertYaml` without an argument.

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
- `:QuarfPreview` starts a live preview. `:QuarfLog` opens the latest read-only job log.
- `:QuarfStop` cancels the rv lookup or stops the active `q2` job and leaves R running.

## Configuration

These are the defaults. Override individual fields in lazy.nvim’s `opts` or pass a table to `require("quarf").setup()`.

```lua
opts = {
  cmd = "q2",
  cell = { label = "cell-%03d", style = "classic" },
  inline = { border = "none" },
  completion = { enabled = true },
  yaml = { defaults = {} },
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

## Optional keymaps

No keys are mapped by default. Add this `keys` block alongside `opts` in the first example to run a cell with `\qr` or insert one with `\qa`. These shortcuts assume the default `<LocalLeader>` of `\`.

<details>
<summary>Show example keymaps for lazy.nvim</summary>

```lua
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
```

</details>

## License

[MIT](LICENSE)

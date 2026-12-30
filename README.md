# quarf.nvim

Write Quarto 2 documents in Neovim and run R cells through [arf.nvim](https://github.com/topazape/arf.nvim). [日本語](README.ja.md)

## Setup

Use Neovim 0.12+, R, `arf`, arf.nvim with `run_ranges()`, and the Quarto 2 CLI (`q2`).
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

R output has no extra border by default. With arf.nvim supporting the third argument to `run_ranges()`, set `opts.inline = { border = "line" }` to add a separator. Other choices are `none`, `rounded`, `single`, and `double`. This setting affects only Quarf runs. Older versions of arf.nvim use their global border setting.

## Workflow

Open a `.qmd` file. Commands are buffer-local and no keys are mapped.

- Insert an R cell with `:QuarfInsertCell`. Move with `:QuarfNextCell` and `:QuarfPrevCell`, split before the current line with `:QuarfSplitCell`, or remove a cell with `:QuarfDeleteCell`.
- Run the current cell or selected R lines with `:QuarfRun`. Use `:QuarfRunNext` to advance, or `:QuarfRunAbove`, `:QuarfRunBelow` (includes current), and `:QuarfRunAll` for batches. Interactive execution treats knitr options as comments, including `#| eval: false`.
- Save and run `:QuarfRender` for the configured format or `:QuarfRender html` to override it. Use `:QuarfPreview`, `:QuarfLog`, and `:QuarfStop` to manage one q2 process at a time. q2 runs independently of the interactive R session.
- Use `:QuarfToggle` to edit raw fences. Cell borders stay visible across modes. Neovim's Quarto syntax highlights R. A Nerd Font supplies the R icon.

Colors follow the active colorscheme. `QuarfCell` uses the background of `NormalFloat` and stays transparent when it has none. `QuarfBorder` and `QuarfIcon` use the foregrounds of `FloatBorder` and `DiagnosticInfo`. `QuarfLabel` and `QuarfHeading` link to `Title`, and `QuarfOption` links to `Comment`. Explicit definitions of these Quarf groups take precedence.

Math previews preserve the source. Display math appears under the closing `$$`, and inline math opens a float under the cursor. Install Pandoc 3, Typst, snacks.nvim and use a terminal supporting inline images. Set `pandoc` to an executable path or use PATH. On macOS the plugin also checks Positron's bundled Pandoc. Only formulas convertible to Typst are supported. Set `math = false` to disable previews or adjust `delay` in milliseconds.

## Tests

Run from the repository root with `nvim -n --headless -u NONE -i NONE -l tests/run.lua`.
Use the same command with `tests/display.lua` for Snacks (installed under lazy.nvim with a simulated terminal) and `tests/integration.lua` for local arf, q2 and math tools. Both expect arf.nvim in the parent directory. Integration runs preview locally without opening a browser and exercises knitr when available.

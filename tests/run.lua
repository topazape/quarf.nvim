local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("runtime plugin/quarf.lua")
local cell = require("quarf.cell")
local function eq(a, b)
	assert(vim.deep_equal(a, b), vim.inspect(a) .. " != " .. vim.inspect(b))
end
local lines = {
	"---",
	"title: '$a$'",
	"---",
	"# Test $x$",
	"```{r}",
	"#| label: fit",
	"a <- 1",
	"```",
	"```{python}",
	"print(1)",
	"```",
	"$$",
	"a^2",
	"$$ {#eq-a}",
	"````{r model, echo=FALSE}",
	"a+1",
	"````",
}
local doc = cell.parse(lines)
eq(#doc.cells, 2)
eq(#cell.parse({ "<!--", "```{r}", "x", "```", "-->" }).cells, 0)
eq(doc.cells[1].label, "fit")
eq(doc.cells[2].label, "model")
eq(vim.tbl_count(doc.inline), 1)
eq(doc.inline[4][1].source, "x")
eq(doc.blocks[1].source, "a^2")
eq(#cell.parse({ "````md", "```{r}", "x", "```", "````", "```{ruby}", "x", "```", "```{r}", "a" }).cells, 0)
eq(#cell.parse({ "`$x$` \\$1 and $z$" }).inline[1], 1)
require("quarf").setup({ math = false })
local runs, options
package.loaded.arf = {
	supports_range_validation = true,
	run_ranges = function(_, ranges, opts)
		runs, options = ranges, opts
		assert(type(opts.validate) == "function")
		return true
	end,
}
vim.cmd("set ft=quarto")
api.nvim_buf_set_lines(0, 0, -1, false, lines)
vim.cmd("doautocmd TextChanged")
vim.cmd("redraw!")
local first, second = { first = 6, last = 7 }, { first = 16, last = 16 }
vim.cmd("7")
vim.cmd.QuarfRun()
eq(runs, { first })
eq(options.inline, { border = "none" })
require("quarf").setup({ inline = { border = "line" } })
vim.cmd.QuarfRunAll()
eq(options.inline, { border = "line" })
eq(runs, { first, second })
vim.cmd("7,12QuarfRun")
eq(runs, { { first = 7, last = 7 } })
vim.cmd("7")
vim.cmd.QuarfRunNext()
eq(vim.fn.line("."), 16)
vim.cmd.QuarfRunAbove()
eq(runs, { first })
vim.cmd.QuarfRunBelow()
eq(runs, { second })
vim.cmd.QuarfPrevCell()
eq(vim.fn.line("."), 7)
vim.cmd.QuarfNextCell()
eq(vim.fn.line("."), 16)
vim.cmd.QuarfToggle()
vim.cmd.QuarfToggle()
eq(api.nvim_buf_get_lines(0, 0, -1, false), lines)
vim.cmd.QuarfSplitCell()
eq(#cell.read(0).cells, 3)
eq(vim.fn.getline("."), "a+1")
vim.cmd.QuarfDeleteCell()
eq(#cell.read(0).cells, 2)
require("quarf").setup({ cell = { label = false } })
vim.cmd.QuarfInsertCell()
eq(#cell.read(0).cells, 3)
eq(vim.fn.getline("."), "")
vim.cmd("enew!")
print("cells, commands and display OK")

local function hl(name)
	return api.nvim_get_hl(0, { name = name, link = false })
end
api.nvim_set_hl(0, "Normal", { bg = 0x141415 })
api.nvim_set_hl(0, "FloatBorder", { fg = 0x778899, bg = 0x121213 })
api.nvim_set_hl(0, "DiagnosticInfo", { fg = 0xabcdef, bg = 0x191a1f })
api.nvim_set_hl(0, "Title", { fg = 0x998877 })
vim.cmd("doautocmd ColorScheme")
eq(hl("QuarfCell"), { bg = 0x191a1f })
eq(hl("QuarfBorder").fg, 0x778899)
eq(hl("QuarfBorder").bg, nil)
eq(hl("QuarfIcon").fg, 0xabcdef)
eq(hl("QuarfLabel"), hl("Title"))
eq(hl("QuarfHeading"), hl("Title"))
eq(hl("QuarfOption"), hl("Comment"))
api.nvim_set_hl(0, "QuarfIcon", { fg = 0x112233 })
api.nvim_set_hl(0, "Normal", { fg = 0xabcdef })
api.nvim_set_hl(0, "FloatBorder", { fg = 0x123456 })
vim.cmd("doautocmd ColorScheme")
eq(hl("QuarfCell").bg, nil)
eq(hl("QuarfBorder").fg, 0x123456)
eq(hl("QuarfIcon"), { fg = 0x112233 })
api.nvim_set_hl(0, "Normal", { bg = 0xffffff })
api.nvim_set_hl(0, "DiagnosticInfo", { fg = 0x0055ff })
vim.cmd("doautocmd ColorScheme")
eq(hl("QuarfCell").bg, 0xf2f7ff)
api.nvim_set_hl(0, "QuarfCell", { bg = 0x112233 })
api.nvim_set_hl(0, "Normal", { bg = 0x141415 })
vim.cmd("doautocmd ColorScheme")
eq(hl("QuarfCell").bg, 0x112233)
eq(hl("QuarfIcon"), { fg = 0x112233 })
print("theme colors and overrides OK")

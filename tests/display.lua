-- Exercise real Snacks placements without sending Kitty commands to a terminal.
local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append("../arf.nvim")
vim.opt.rtp:append(vim.fn.stdpath("data") .. "/lazy/snacks.nvim")
local snacks = require("snacks")
snacks.setup({ image = { enabled = true, doc = { enabled = false } } })
local term = snacks.image.terminal
term.env = function()
	return { supported = true, placeholders = true }
end
term.size = function()
	return { cell_width = 10, cell_height = 20, scale = 1, width = 800, height = 480 }
end
term.request = function() end
vim.cmd("runtime plugin/quarf.lua")
require("quarf").setup({ delay = 10 })
api.nvim_buf_set_lines(
	0,
	0,
	-1,
	false,
	{ "```{r}", "#| label: example", "x <- 1", "```", "$$", "x^2", "$$", "inline $y$" }
)
vim.cmd("set ft=quarto")
vim.cmd("redraw!")
local function screen(row)
	local t = {}
	for col = 1, 80 do
		table.insert(t, vim.fn.screenstring(row, col))
	end
	return table.concat(t)
end
print(screen(1))
assert(screen(1):find("example"))
local ns = api.nvim_get_namespaces()["quarf.math"]
local function grid()
	local mark = api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })[1]
	return mark and mark[4].virt_lines
end
assert(
	vim.wait(5000, function()
		return grid() and #grid() > 0
	end),
	"no display math"
)
local prev = grid()
api.nvim_buf_set_lines(0, 5, 6, false, { "\\frac{" })
vim.cmd("doautocmd TextChangedI")
vim.wait(450)
assert(vim.deep_equal(grid(), prev), "preview lost")
api.nvim_win_set_cursor(0, { 8, 8 })
vim.cmd("doautocmd CursorMoved")
assert(
	vim.wait(2500, function()
		return #api.nvim_list_wins() == 2
	end),
	"no hover"
)
api.nvim_win_set_cursor(0, { 8, 0 })
vim.cmd("doautocmd CursorMoved")
assert(#api.nvim_list_wins() == 1)
vim.cmd.QuarfToggle()
assert(not grid())
print("Snacks placements OK")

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
local quarf = require("quarf")
assert(not pcall(quarf.setup, { math_size = { max_height = 0 } }))
quarf.setup({ delay = 10, math_size = { max_width = 42, max_height = 12 } })
local backend = require("arf").image
local new = backend.new
backend.new = function(buf, row, path, cb, size)
	assert(size.max_width == 42 and size.max_height == 12)
	return new(buf, row, path, cb, size)
end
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
local function stale(row)
	for _, mark in ipairs(api.nvim_buf_get_extmarks(0, ns, { row - 1, 0 }, { row - 1, -1 }, { details = true })) do
		local text = mark[4].virt_text
		if text and text[1][1]:find("Outdated") then
			return true
		end
	end
	return false
end
assert(
	vim.wait(5000, function()
		return stale(7)
	end),
	"missing stale block warning"
)
assert(vim.deep_equal(grid(), prev), "preview lost")
api.nvim_buf_set_lines(0, 5, 6, false, { "x^2" })
vim.cmd("doautocmd TextChangedI")
assert(
	vim.wait(2000, function()
		return not stale(7)
	end),
	"reverting should clear the warning"
)
api.nvim_win_set_cursor(0, { 8, 8 })
vim.cmd("doautocmd CursorMoved")
assert(
	vim.wait(2500, function()
		return #api.nvim_list_wins() == 2
	end),
	"no hover"
)
local function inline(tex)
	api.nvim_buf_set_lines(0, 7, 8, false, { "inline $" .. tex .. "$" })
	api.nvim_win_set_cursor(0, { 8, 8 })
	vim.cmd("doautocmd TextChangedI")
end
inline("\\frac{")
assert(
	vim.wait(5000, function()
		return stale(8)
	end),
	"missing hover warning"
)
assert(#api.nvim_list_wins() == 2)
inline("y")
assert(
	vim.wait(2000, function()
		return not stale(8)
	end),
	"hover recovery"
)
api.nvim_win_set_cursor(0, { 8, 0 })
vim.cmd("doautocmd CursorMoved")
assert(#api.nvim_list_wins() == 1)
vim.cmd.QuarfToggle()
assert(not grid())
print("Snacks placements OK")

local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
local quarf = require("quarf")
quarf.setup({ math = false })
local buf = api.nvim_get_current_buf()
quarf.attach(buf)
local open, close = "```{r}", "```"
local function reset(lines, row)
	api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	api.nvim_win_set_cursor(0, { row or 1, 0 })
end
local function check(lines, row)
	local actual = api.nvim_buf_get_lines(buf, 0, -1, false)
	assert(vim.deep_equal(actual, lines), vim.inspect(actual))
	assert(vim.fn.line(".") == row, vim.fn.line(".") .. " expected " .. row)
end
local function refused(command, lines, row)
	reset(lines, row)
	local notify = vim.notify
	local warned = false
	vim.notify = function(_, level)
		warned = level == vim.log.levels.WARN
	end
	command()
	vim.notify = notify
	assert(warned)
	check(lines, row)
end

local cells = {
	"Intro",
	open,
	"#| label: fit",
	"",
	"x",
	close,
	open,
	"#| echo: false",
	"",
	close,
	open,
	close,
	open,
	"#| label: tail",
	close,
}
reset(cells)
for _, row in ipairs({ 5, 9, 11, 13, 13 }) do
	vim.cmd.QuarfNextCell()
	check(cells, row)
end
vim.cmd.QuarfPrevCell()
check(cells, 11)
local select = vim.ui.select
local choose
vim.ui.select = function(items, _, cb)
	assert(#items == 4 and items[1] == "1  fit  x" and items[2] == "2  (unnamed)  (empty)")
	choose = function(i)
		cb(items[i], i)
	end
end
vim.cmd.QuarfListCells()
choose(nil)
check(cells, 11)
vim.cmd.QuarfListCells()
choose(1)
check(cells, 5)
vim.cmd.QuarfListCells()
api.nvim_buf_set_lines(buf, 0, 1, false, { "Changed" })
choose(2)
assert(vim.fn.line(".") == 5)
vim.ui.select = select

local before = { "  ~~~~{r}", "  #| label: cell-009", "  #| echo: false", "", "  x", "  y", "  ~~~~" }
for _, row in ipairs({ 1, 2, 3, 4, 7 }) do
	refused(vim.cmd.QuarfSplitCell, before, row)
end
refused(vim.cmd.QuarfSplitCell, { open, "x", "", "#| eval: false", "y", close }, 3)
reset(before, 6)
vim.cmd.QuarfSplitCell()
check(
	{ before[1], before[2], before[3], "", "  x", "  ~~~~", "", "  ~~~~{r}", "  #| label: cell-010", "  y", "  ~~~~" },
	10
)
vim.cmd.QuarfPrevCell()
vim.cmd.QuarfMergeCell()
check(before, 6)
quarf.setup({ cell = { label = false } })
reset({ open, "x", "y", close }, 3)
vim.cmd.QuarfSplitCell()
check({ open, "x", close, "", open, "y", close }, 6)
quarf.setup({ cell = { label = "fig-%02d" } })
reset({ open, "x", "y", close }, 3)
vim.cmd.QuarfSplitCell()
check({ open, "x", close, "", open, "#| label: fig-01", "y", close }, 7)

local merge = vim.cmd.QuarfMergeCell
for _, lines in ipairs({
	{ open, "x", close },
	{ open, "x", close, "text", open, "y", close },
	{ open, "x", close, open, "#| echo: false", "y", close },
	{ open, "x", close, "```{r fit, warning=FALSE}", "y", close },
	{ open, "x", close, "~~~{r}", close, "~~~" },
}) do
	refused(merge, lines, 2)
end
reset({ open, "#| eval: false", "x", close, "", "~~~{r fit}", "y", "~~~" }, 2)
merge()
check({ open, "#| eval: false", "x", "y", close }, 4)
reset({ open, close, open, close })
merge()
check({ open, close }, 1)
reset({ "A", "", open, "x", close, "", "B" }, 4)
vim.cmd.QuarfDeleteCell()
check({ "A", "", "B" }, 3)
reset({ open, close, "", "B" })
vim.cmd.QuarfDeleteCell()
check({ "B" }, 1)
reset({ "A", "", open, close }, 3)
vim.cmd.QuarfDeleteCell()
check({ "A" }, 1)
reset({ open, close })
vim.cmd.QuarfDeleteCell()
check({ "" }, 1)
print("cell editing, navigation and picker OK")

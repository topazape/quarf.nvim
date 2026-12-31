local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("runtime plugin/quarf.lua")
vim.cmd("set ft=quarto")
local quarf = require("quarf")
local function insert(label, row)
	api.nvim_feedkeys(vim.keycode("<Cmd>QuarfInsertCell<CR>x <- 42<Esc>"), "nx", false)
	assert(vim.fn.line(".") == row and vim.fn.getline(".") == "x <- 42")
	if label then
		assert(vim.fn.getline(row - 1) == "#| label: " .. label)
	end
	assert(vim.fn.getline(row - (label and 2 or 1)) == "```{r}" and vim.fn.getline(row + 1) == "```")
	assert(not vim.snippet.active())
end

insert("cell-001", 3)
insert("cell-002", 7)
api.nvim_buf_set_lines(0, 0, -1, false, {
	"Intro",
	"```{r cell-007}",
	"x",
	"```",
	"```{r}",
	"#| label: 'cell-002' # keep",
	"```",
	"```{r, fig-09}",
	"```",
})
api.nvim_win_set_cursor(0, { 1, 0 })
insert("cell-008", 4)
assert(vim.fn.getline(1) == "Intro" and vim.fn.getline(6) == "```{r cell-007}")
quarf.setup({ cell = { label = "fig-%02d" } })
insert("fig-10", 8)
local cell = require("quarf.cell")
local doc = cell.parse({ "```{r}", '#| label: "cell-999" # note', "```" })
assert(cell.next_label(doc, "cell-%03d") == "cell-1000")
assert(not pcall(quarf.setup, { cell = { label = "cell-%s" } }))
assert(quarf.config.cell.label == "fig-%02d")
quarf.setup({ cell = { label = false } })
insert(false, 11)
print("label numbering, immediate code entry and opt-out OK")

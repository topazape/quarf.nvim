local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("runtime plugin/quarf.lua")
vim.cmd("set ft=quarto")
local source = require("quarf.completion")
local quarf = require("quarf")
local buf = api.nvim_get_current_buf()
local function request(line, col, row)
	local lines = {
		"#| ",
		"```{r}",
		"#| label: cell-001",
		"#| ",
		"#| warning: false",
		"x <- 1",
		"#| ",
		"```",
		"```{python}",
		"#| ",
		"```",
		"```{r}",
		"#| ",
		"```",
	}
	row = row or 4
	lines[row] = line
	api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	local result
	source:get_completions({ bufnr = buf, line = line, cursor = { row, col or #line } }, function(response)
		result = {}
		for _, item in ipairs(response.items) do
			assert(item.documentation.value:find("#| ", 1, true))
			result[item.label] = item
		end
	end)
	return assert(result)
end
local items = request("#| ")
assert(items.echo and items.eval and items["fig-cap"] and not items.label and not items.warning)
assert(items.echo.textEdit.newText == "echo: ")
assert(items.echo.documentation.value:find("#| echo: false", 1, true))
assert(request("#| ", nil, 13).warning)
for _, row in ipairs({ 1, 7, 10 }) do
	assert(vim.tbl_isempty(request("#| ", nil, row)))
end
for _, line in ipairs({ "# note", "x <- echo", "#| fig-cap: hello", "#| unknown: ", "#| label: " }) do
	assert(vim.tbl_isempty(request(line)))
end
local fig = request("  #| fig-")
assert(not fig.echo and fig["fig-width"].textEdit.range.start.character == 5)
local edit = request("#| echox: false", 6).echo.textEdit
assert(edit.newText == "echo" and edit.range["end"].character == 8)
local values = request("#| echo: ")
assert(values["true"] and values["false"] and values.fenced and not values.asis)
assert(request("#| output: ").asis)
assert(request("#| echo:").fenced.textEdit.newText == " fenced")
local partial = request("#| echo: fa")
assert(vim.tbl_count(partial) == 1 and partial["false"].textEdit.range.start.character == 9)
quarf.setup({ completion = { enabled = false } })
assert(vim.tbl_isempty(request("#| ")))
quarf.setup({ completion = { enabled = true } })
assert(request("#| ").echo)
print("completion contexts, edits, docs and opt-out OK")

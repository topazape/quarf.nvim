-- Real quarf and arf queue, with only R startup and evaluation simulated.
local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append("../arf.nvim")
local buf = api.nvim_get_current_buf()
local sent, pending, startup = {}, nil, nil
package.loaded["arf.session"] = {
	ensure = function(_, ready)
		startup = ready
	end,
}
package.loaded["arf.executor"] = {
	eval = function(code, _, done, _, before_eval)
		if before_eval() then
			sent[#sent + 1] = code
			pending = done
		end
	end,
}
local arf = require("arf")
local quarf = require("quarf")
quarf.setup({ math = false })
quarf.attach(buf)
local function reset()
	assert(not pending)
	arf.clear()
	sent = {}
	api.nvim_buf_set_lines(buf, 0, -1, false, {
		"```{r}",
		"#| eval: false",
		"a",
		"```",
		"```{r}",
		"b",
		"```",
		"```{r}",
		"c",
		"```",
		"```{r}",
		"d",
		"```",
	})
	api.nvim_win_set_cursor(0, { 3, 0 })
end
local function complete()
	local done = assert(pending)
	pending = nil
	done({ text = "", cleanup = function() end })
	local flushed = false
	vim.schedule(function()
		flushed = true
	end)
	assert(vim.wait(1000, function()
		return flushed
	end))
end
reset()
vim.cmd.QuarfRunNext()
assert(vim.fn.line(".") == 6)
vim.cmd.QuarfRunNext()
assert(vim.fn.line(".") == 6)
startup(42)
assert(sent[1] == "#| eval: false\na")
complete()
vim.cmd("3,3QuarfRun")
startup(42)
assert(sent[2] == "a")
complete()

for _, change in ipairs({
	{ 7, 8, { "```" } },
	{ 7, 8, { "```{r, eval=FALSE}" } },
	{ 8, 8, { "#| eval: false" } },
	{ 9, 10, {} },
	{ 7, 10, {} },
}) do
	reset()
	vim.cmd.QuarfRunAll()
	startup(42)
	assert(sent[1] == "b")
	api.nvim_buf_set_lines(buf, change[1], change[2], false, change[3])
	complete()
	assert(#sent == 1 and not pending, "invalid cell must stop the remaining queue")
end
reset()
vim.cmd.QuarfRunAll()
api.nvim_buf_set_lines(buf, 4, 5, false, { "```{r, eval=FALSE}" })
startup(42)
assert(#sent == 0, "recheck after startup")
reset()
vim.cmd.QuarfRunAll()
startup(42)
api.nvim_buf_set_lines(buf, 0, 0, false, { "prose" })
complete()
api.nvim_buf_set_lines(buf, 0, 1, false, {})
complete()
complete()
assert(vim.deep_equal(sent, { "b", "c", "d" }))
print("quarf and arf queue validation OK")

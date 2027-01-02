local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("runtime plugin/quarf.lua")
-- Use a short-lived command that echoes the action to stdout.
require("quarf").setup({ math = false, cmd = "echo" })
local file = vim.fn.tempname() .. ".qmd"
vim.fn.writefile({ "First", "Second" }, file)
vim.cmd.edit(vim.fn.fnameescape(file))
vim.bo.filetype = "quarto"
local doc = api.nvim_get_current_buf()
local opened, exited, failure = 0, false, nil
vim.o.eventignore = "CursorHold"
api.nvim_create_autocmd("TermOpen", {
	callback = function()
		opened = opened + 1
		vim.cmd.startinsert()
	end,
})
vim.notify = function(message)
	if message:find("Could not start") then
		failure = message
	end
	if message:find("exited %(0%)") then
		exited = true
	end
end

for _, action in ipairs({ "Render", "Preview" }) do
	exited = false
	api.nvim_win_set_cursor(0, { 1, 0 })
	-- j must move the cursor, not type into the document.
	api.nvim_feedkeys(vim.keycode("<Cmd>Quarf" .. action .. "<CR>j<Esc>"), "nx", false)
	assert(opened == 0, "Quarf" .. action .. " triggered TermOpen")
	assert(api.nvim_get_current_buf() == doc and vim.fn.line(".") == 2 and not vim.bo.modified)
	assert(vim.o.eventignore == "CursorHold")
	assert(vim.wait(3000, function()
		return exited
	end))
	vim.cmd.QuarfLog()
	assert(vim.bo.buftype == "nofile" and not vim.bo.modifiable and vim.fn.getline(1):find(action:lower()))
	vim.cmd.close()
end

local start = vim.fn.jobstart
vim.fn.jobstart = function()
	error("simulated failure")
end
vim.cmd.QuarfRender()
assert(failure and failure:find("simulated failure"))
local write = require("quarf.q2.log").new()
write(1, { "part" }, "stdout")
write(1, { "warning", "" }, "stderr")
write(1, { "ial", "", "end", "" }, "stdout")
vim.cmd.QuarfLog()
assert(vim.deep_equal(api.nvim_buf_get_lines(0, 0, -1, false), { "partial", "warning", "", "end" }))
vim.cmd.close()
vim.fn.jobstart = start
assert(vim.o.eventignore == "CursorHold")
vim.cmd.enew()
vim.fn.jobstart({ "echo", "ordinary" }, { term = true })
assert(opened == 1, "ordinary terminals must still trigger TermOpen")
print("render and preview preserve Normal mode and terminal hooks")

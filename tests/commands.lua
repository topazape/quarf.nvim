local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
local calls = {}
local function record(method)
	return function(...)
		calls[#calls + 1] = { method, select("#", ...), ... }
	end
end
require("quarf.render").stop = record("q2")
local arf = {}
for _, method in ipairs({
	"inspect",
	"help",
	"help_search",
	"objects",
	"clear",
	"output",
	"copy_plot",
	"interrupt",
	"stop",
}) do
	arf[method] = record(method)
end
package.preload.arf = function()
	return arf
end
vim.cmd("runtime plugin/quarf.lua")
require("quarf").setup({ math = false })
vim.cmd("set ft=quarto")
assert(not package.loaded.arf, "attaching a buffer must not load arf")

local function check(command, method, ...)
	vim.cmd("Quarf" .. command)
	local expected = { method, select("#", ...), ... }
	assert(vim.deep_equal(calls, { expected }), vim.inspect(calls))
	calls = {}
end
check("Summary", "inspect", "base::summary")
check("Help", "help", nil)
check("Help stats::lm", "help", "stats::lm")
check("HelpSearch", "help_search", nil)
check("HelpSearch linear models", "help_search", "linear models")
check("Objects", "objects")
check("Clear", "clear")
check("Output", "output")
check("CopyPlot", "copy_plot")
check("Interrupt", "interrupt")
check("StopR", "stop")
assert(not pcall(vim.cmd, "QuarfStopR extra"))
vim.cmd.QuarfStop()
assert(#calls == 1 and calls[1][1] == "q2")

local notify = vim.notify
local warning
vim.notify = function(msg, level)
	assert(level == vim.log.levels.WARN)
	warning = msg
end
arf.help_search = nil
vim.cmd.QuarfHelpSearch()
assert(warning:find("help_search()", 1, true))
vim.notify = notify
vim.cmd("enew")
for _, name in ipairs({
	"Summary",
	"Help",
	"HelpSearch",
	"Objects",
	"Clear",
	"Output",
	"CopyPlot",
	"Interrupt",
	"StopR",
}) do
	assert(vim.fn.exists(":Quarf" .. name) == 0, name .. " must be buffer-local")
end
print("R command delegation, arguments and scope OK")

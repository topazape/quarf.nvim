local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("runtime plugin/quarf.lua")
require("quarf").setup({ math = false })
local root = vim.fn.tempname() .. " rv project"
local dir = root .. "/topics/sample"
local file = dir .. "/report.qmd"
vim.fn.mkdir(dir, "p")
vim.fn.mkdir(root .. "/rv/library", "p")
vim.fn.writefile({ "Example" }, file)
vim.cmd.edit(vim.fn.fnameescape(file))
vim.bo.filetype = "quarto"
file = api.nvim_buf_get_name(0)
local cwd = vim.fs.dirname(file)
root = vim.fs.dirname(vim.fs.dirname(cwd))

local warnings, lookups = {}, 0
local executable, result = "/example/rv", { code = 0, stdout = "rv/library\n" }
vim.notify = function(msg, level)
	if level == vim.log.levels.WARN then
		table.insert(warnings, msg)
	end
end
vim.fn.executable = function(cmd)
	assert(cmd == "q2")
	return 1
end
vim.fn.exepath = function(cmd)
	assert(cmd == "rv")
	return executable
end
local killed
vim.system = function(args, opts, callback)
	assert(vim.deep_equal(args, { executable, "library" }))
	assert(opts.cwd == root)
	lookups = lookups + 1
	callback(result)
	return {
		kill = function()
			killed = true
		end,
	}
end
local job
vim.fn.jobstart = function(args, opts)
	assert(opts.cwd == cwd and args[1] == "q2" and args[3] == file)
	job = { args = args, opts = opts }
	return 42
end
local function run(action, expected)
	local inherited = vim.env.R_LIBS
	if action == "render" then
		vim.cmd("QuarfRender html")
	else
		vim.cmd.QuarfPreview()
	end
	assert(vim.wait(500, function()
		return job ~= nil
	end))
	assert(job.args[2] == action)
	assert((job.opts.env or {}).R_LIBS == expected, vim.inspect(job.opts.env))
	assert(vim.env.R_LIBS == inherited)
	job.opts.on_exit(42, 0)
	job = nil
end
vim.env.R_LIBS = nil
run("render", nil)
assert(lookups == 0)
vim.fn.writefile({}, root .. "/rproject.toml")
vim.fn.writefile({}, root .. "/topics/rproject.toml")
root = root .. "/topics"
vim.fn.mkdir(root .. "/rv/library", "p")
run("render", root .. "/rv/library")
vim.env.R_LIBS = "/existing"
result.stdout = root .. "/rv/library\n"
run("preview", root .. "/rv/library:/existing")
assert(lookups == 2 and #warnings == 0)
result = { code = 1, stderr = "invalid config" }
run("render", nil)
assert(#warnings == 1 and warnings[1]:find("invalid config"))
result = { code = 0, stdout = "missing" }
run("preview", nil)
assert(#warnings == 2)
executable = ""
run("render", nil)
assert(#warnings == 3 and lookups == 4)
executable = "/example/rv"
vim.cmd.QuarfRender()
assert(not job)
vim.cmd.QuarfStop()
assert(killed)
vim.wait(30, function()
	return job ~= nil
end)
assert(not job and #warnings == 3)
vim.system = function()
	error("spawn failed")
end
run("preview", nil)
assert(#warnings == 4 and warnings[4]:find("spawn failed"))
print("rv discovery, inheritance and fallback OK")

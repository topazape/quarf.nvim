local api = vim.api
local log = require("quarf.q2.log")
local M = { log = log.open }
local active

local function warn(msg)
	vim.notify("quarf: " .. msg, vim.log.levels.WARN)
end

function M.stop()
	local job = active
	if not job then
		return warn("No active q2 process")
	end
	if job.id then
		job.stopping = true
		vim.fn.jobstop(job.id)
	else
		active = nil
		if job.lookup then
			job.lookup:kill(15)
		end
		vim.notify("quarf: " .. job.action .. " stopped")
	end
end

local function launch(job, args, dir, env)
	local function finish(_, code)
		if active ~= job then
			return
		end
		active = nil
		if job.stopping then
			return vim.notify("quarf: " .. job.action .. " stopped")
		end
		vim.notify(
			("quarf: %s exited (%d) · :QuarfLog"):format(job.action, code),
			code == 0 and vim.log.levels.INFO or vim.log.levels.WARN
		)
	end
	local ok, id = pcall(vim.fn.jobstart, args, {
		cwd = dir,
		env = env,
		stdin = "null",
		on_stdout = job.write,
		on_stderr = job.write,
		on_exit = finish,
	})
	if not ok or id <= 0 then
		active = nil
		return warn("Could not start " .. args[1] .. ": " .. tostring(id))
	end
	job.id = id
	vim.notify("quarf: " .. job.action .. " started · :QuarfLog")
end

function M.start(action, format)
	if active then
		return warn("q2 is running. Use :QuarfStop first")
	end
	local file = api.nvim_buf_get_name(0)
	if vim.bo.modified or vim.fn.filereadable(file) == 0 then
		return warn("Save the document first")
	end
	local cmd = require("quarf").config.cmd
	if vim.fn.executable(cmd) == 0 then
		return warn("Cannot find " .. cmd)
	end
	local args = { cmd, action, file }
	if format and format ~= "" then
		vim.list_extend(args, { "--to", format })
	end
	local dir = vim.fs.dirname(file)
	local job = { action = action, write = log.new() }
	active = job
	job.lookup = require("quarf.environment").resolve(dir, function(env, err)
		if active ~= job then
			return
		end
		if err then
			warn(err .. ". Using the current R environment")
		end
		launch(job, args, dir, env)
	end)
end

return M

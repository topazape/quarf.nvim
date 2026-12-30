local api = vim.api
local M = {}
local job, log, stopping
local function warn(msg)
	vim.notify("quarf: " .. msg, vim.log.levels.WARN)
end

function M.stop()
	if job then
		stopping = true
		vim.fn.jobstop(job)
	else
		warn("No active q2 process")
	end
end
function M.log()
	if not log or not api.nvim_buf_is_valid(log) then
		return warn("No q2 log")
	end
	vim.cmd("botright 12split")
	api.nvim_win_set_buf(0, log)
end

function M.start(action, format)
	if job then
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
	if log and api.nvim_buf_is_valid(log) then
		api.nvim_buf_delete(log, { force = true })
	end
	log = api.nvim_create_buf(false, true)
	local buf = log
	api.nvim_buf_call(buf, function()
		local id = vim.fn.jobstart(args, {
			term = true,
			cwd = vim.fs.dirname(file),
			on_exit = function(_, code)
				local stopped = stopping
				job, stopping = nil, nil
				vim.schedule(function()
					if log ~= buf then
						return
					end
					if stopped then
						return vim.notify("quarf: " .. action .. " stopped")
					end
					vim.notify(
						("quarf: %s exited (%d) · :QuarfLog"):format(action, code),
						code == 0 and vim.log.levels.INFO or vim.log.levels.WARN
					)
				end)
			end,
		})
		if id > 0 then
			job = id
		else
			warn("Could not start " .. cmd)
		end
	end)
	if job then
		vim.notify("quarf: " .. action .. " started · :QuarfLog")
	end
end
return M

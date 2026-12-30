local api = vim.api
local M = { config = { cmd = "q2", math = true, delay = 350, inline = { border = "none" } } }
local display = require("quarf.display")
local mathview = require("quarf.math")
local render = require("quarf.render")
local states = {}

local function refresh(buf)
	local state = states[buf]
	if not state or state.hidden then
		return
	end
	state.doc = require("quarf.cell").read(buf)
	display.draw(buf, state.doc)
	local doc = state.doc
	if M.config.math then
		vim.defer_fn(function()
			if states[buf] == state and not state.hidden and state.doc == doc then
				mathview.refresh(buf, doc)
			end
		end, M.config.delay)
	end
end
function M.setup(opts)
	M.config = vim.tbl_deep_extend("force", M.config, opts or {})
	for buf in pairs(states) do
		mathview.clear(buf)
		refresh(buf)
	end
end
function M.attach(buf)
	if states[buf] then
		return
	end
	display.highlights()
	local state = {}
	states[buf] = state
	local function command(name, fn, opts)
		api.nvim_buf_create_user_command(buf, "Quarf" .. name, fn, opts or {})
	end
	for _, name in ipairs({
		"InsertCell",
		"DeleteCell",
		"SplitCell",
		"NextCell",
		"PrevCell",
		"Run",
		"RunNext",
		"RunAbove",
		"RunBelow",
		"RunAll",
	}) do
		command(name, function(opts)
			require("quarf.actions").perform(name, opts)
		end, { range = name == "Run" })
	end
	command("Render", function(opts)
		render.start("render", opts.args)
	end, { nargs = "?" })
	command("Preview", function()
		render.start("preview")
	end)
	command("Stop", render.stop)
	command("Log", render.log)
	command("Toggle", function()
		state.hidden = not state.hidden
		if state.hidden then
			display.clear(buf)
			mathview.clear(buf)
		else
			refresh(buf)
		end
		vim.cmd.redraw()
	end)
	local group = api.nvim_create_augroup("quarf." .. buf, { clear = true })
	local function on(events, fn)
		api.nvim_create_autocmd(events, { group = group, buffer = buf, callback = fn })
	end
	on({ "TextChanged", "TextChangedI", "TextChangedP", "BufWinEnter" }, function()
		refresh(buf)
	end)
	on({ "CursorMoved", "CursorMovedI" }, function()
		mathview.moved(buf)
	end)
	on({ "BufLeave", "WinLeave" }, function()
		mathview.close(buf)
	end)
	on("BufUnload", function()
		states[buf] = nil
		mathview.clear(buf)
		display.clear(buf)
		api.nvim_del_augroup_by_id(group)
	end)
	refresh(buf)
end
return M

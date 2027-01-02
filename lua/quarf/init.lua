local api = vim.api
local M = {
	config = {
		cmd = "q2",
		math = true,
		math_size = { max_width = 100, max_height = 30 },
		delay = 350,
		inline = { border = "none" },
		cell = { label = "cell-%03d", style = "classic" },
		completion = { enabled = true },
		yaml = { defaults = {} },
	},
}
local display = require("quarf.display")
local mathview = require("quarf.math")
local render = require("quarf.render")
local states = {}

-- Decoration and completion can request the same parse on one keystroke.
function M.document(buf)
	local state = states[buf]
	local tick = api.nvim_buf_get_changedtick(buf)
	if state and state.tick == tick then
		return state.doc
	end
	local doc = require("quarf.cell").read(buf)
	if state then
		state.doc, state.tick = doc, tick
	end
	return doc
end

local function cancel_refresh(state)
	if state.timer and not state.timer:is_closing() then
		state.timer:close()
	end
	state.timer = nil
end

local function refresh(buf)
	local state = states[buf]
	if not state or state.hidden then
		return
	end
	local doc = M.document(buf)
	display.draw(buf, doc, M.config.cell.style)
	cancel_refresh(state)
	if M.config.math then
		state.timer = vim.defer_fn(function()
			if
				states[buf] == state
				and not state.hidden
				and state.doc == doc
				and state.tick == api.nvim_buf_get_changedtick(buf)
			then
				mathview.refresh(buf, doc)
			end
		end, M.config.delay)
	end
end
function M.setup(opts)
	local config = vim.tbl_deep_extend("force", M.config, opts or {})
	-- A new front matter template replaces the previous document, including lists.
	if opts and type(opts.yaml) == "table" and opts.yaml.defaults ~= nil then
		config.yaml.defaults = vim.deepcopy(opts.yaml.defaults)
	end
	for _, key in ipairs({ "max_width", "max_height" }) do
		local value = config.math_size[key]
		assert(
			type(value) == "number" and value > 0 and value % 1 == 0,
			"quarf: math_size." .. key .. " must be a positive integer"
		)
	end
	local style = config.cell.style
	assert(style == "classic" or style == "minimal", "quarf: cell.style must be classic or minimal")
	if config.cell.label ~= false then
		require("quarf.cell").label_pattern(config.cell.label)
	end
	assert(type(config.completion.enabled) == "boolean", "quarf: completion.enabled must be a boolean")
	assert(
		type(config.yaml) == "table" and vim.tbl_contains({ "table", "string" }, type(config.yaml.defaults)),
		"quarf: yaml.defaults must be a table or YAML string"
	)
	M.config = config
	for buf in pairs(states) do
		cancel_refresh(states[buf])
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
		"MergeCell",
		"ListCells",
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
	command("InsertYaml", function(opts)
		require("quarf.yaml").open(buf, opts.args)
	end, {
		nargs = "?",
		complete = function(prefix)
			return vim.tbl_filter(function(format)
				return vim.startswith(format, prefix)
			end, require("quarf.yaml").formats())
		end,
	})
	-- Resolve arf only when invoked so editing works without an R backend.
	local function r_command(name, method, arg)
		command(name, function(opts)
			local ok, arf = pcall(require, "arf")
			if not ok or type(arf[method]) ~= "function" then
				return vim.notify("quarf: arf.nvim with " .. method .. "() is required", vim.log.levels.WARN)
			end
			if arg == "?" then
				return arf[method](opts.args ~= "" and opts.args or nil)
			elseif arg then
				return arf[method](arg)
			end
			return arf[method]()
		end, arg == "?" and { nargs = "?" } or {})
	end
	r_command("Summary", "inspect", "base::summary")
	r_command("Help", "help", "?")
	r_command("HelpSearch", "help_search", "?")
	r_command("Objects", "objects")
	r_command("Clear", "clear")
	r_command("Output", "output")
	r_command("CopyPlot", "copy_plot")
	r_command("Interrupt", "interrupt")
	r_command("StopR", "stop")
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
			cancel_refresh(state)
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
	on({ "TextChanged", "TextChangedI", "TextChangedP", "BufWinEnter" }, function(ev)
		refresh(buf)
		if M.config.completion.enabled and (ev.event == "TextChangedI" or ev.event == "TextChangedP") then
			require("quarf.completion").changed(buf)
		end
	end)
	on("InsertEnter", function()
		if M.config.completion.enabled then
			require("quarf.completion").register()
		end
	end)
	on({ "CursorMoved", "CursorMovedI" }, function()
		mathview.moved(buf)
	end)
	on({ "BufLeave", "WinLeave" }, function()
		mathview.close(buf)
	end)
	on("BufUnload", function()
		cancel_refresh(state)
		states[buf] = nil
		mathview.clear(buf)
		display.clear(buf)
		api.nvim_del_augroup_by_id(group)
	end)
	refresh(buf)
end
return M

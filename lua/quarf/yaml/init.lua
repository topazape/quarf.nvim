local api = vim.api
local M = {}

local function warn(message)
	vim.notify("quarf: " .. message, vim.log.levels.WARN)
end

function M.formats()
	local items = { "html", "typst" }
	local defaults = require("quarf").config.yaml.defaults
	if type(defaults) == "string" then
		return {}
	end
	local function add(value)
		if type(value) == "string" and value ~= "" and not vim.tbl_contains(items, value) then
			table.insert(items, value)
		end
	end
	if type(defaults.format) == "table" then
		for key, value in pairs(defaults.format) do
			add(type(key) == "number" and value or key)
		end
	else
		add(defaults.format)
	end
	return items
end

function M.open(buf, format)
	local win = api.nvim_get_current_win()
	local function ready()
		if not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf then
			return false
		end
		if not vim.bo[buf].modifiable then
			return warn("Document is not modifiable")
		end
		local first = api.nvim_buf_get_lines(buf, 0, 1, false)[1]
		if vim.trim(first) == "---" then
			return warn("Document already starts with a YAML delimiter")
		end
		return true
	end
	if not ready() then
		return
	end
	local defaults = require("quarf").config.yaml.defaults
	local function start(choice)
		if not choice or not ready() then
			return
		end
		local selected = choice ~= "" and choice or nil
		local model = require("quarf.yaml.model").new(defaults, selected)
		require("quarf.yaml.wizard").open(buf, model, function(lines)
			if not ready() then
				return
			end
			local first = api.nvim_buf_get_lines(buf, 0, 1, false)[1]
			if first ~= "" then
				table.insert(lines, "")
			end
			api.nvim_buf_set_lines(buf, 0, 0, false, lines)
			api.nvim_set_current_win(win)
			api.nvim_win_set_cursor(win, { #lines + 1, 0 })
		end)
	end
	if type(defaults) == "string" then
		if format ~= "" then
			return warn("Use :QuarfInsertYaml without a format for literal YAML")
		end
		return start("")
	end
	if format ~= "" then
		return start(format)
	end
	local items = M.formats()
	if defaults.format ~= nil then
		table.insert(items, 1, "")
	end
	vim.ui.select(items, {
		prompt = "Output format",
		format_item = function(item)
			return ({ [""] = "Keep configured formats", html = "HTML (web page)", typst = "Typst (PDF)" })[item] or item
		end,
	}, start)
end

return M

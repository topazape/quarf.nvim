local api = vim.api
local cell = require("quarf.cell")
local options = require("quarf.options")
local M = {}
local cmp
local id = "quarf"
local keys = vim.tbl_keys(options)
table.sort(keys)

function M.new()
	return M
end

function M:enabled()
	return require("quarf").config.completion.enabled and vim.bo.filetype == "quarto"
end

-- Only the leading option block of a closed R fence is eligible.
local function context(buf, row, line, col)
	local before = line:sub(1, col)
	local start = before:match("^%s*#|%s*()")
	if not start then
		return
	end
	local input = before:sub(start)
	local name, value = input:match("^([%w_.-]+):%s*([%w_.-]*)$")
	if name then
		if not options[name] or not options[name].values then
			return
		end
	elseif not input:match("^[%w_.-]*$") then
		return
	end

	local doc = require("quarf").document(buf)
	local c = cell.at(doc, row)
	if not c or row <= c.first or row >= c.last then
		return
	end
	local used = {}
	if c.label and not line:match("^%s*#|%s*label%s*:") then
		used.label = true
	end
	for i = c.first + 1, c.last - 1 do
		local text = doc.lines[i]
		if not text:match("^%s*#|") and text:match("%S") then
			if i < row then
				return
			end
			break
		end
		if i ~= row then
			local key = text:match("^%s*#|%s*([%w_.-]+)%s*:")
			if key then
				used[key] = true
			end
		end
	end
	local prefix = value or input
	local first = col - #prefix
	local tail = line:sub(col + 1)
	local rest = tail:match("^[%w_.-]*")
	return {
		name = name,
		prefix = prefix,
		space = name and line:sub(first, first) == ":",
		used = used,
		colon = tail:sub(#rest + 1):match("^%s*:") ~= nil,
		range = {
			start = { line = row - 1, character = first },
			["end"] = {
				line = row - 1,
				character = col + #rest,
			},
		},
	}
end

local function items(ctx)
	local row, col = unpack(ctx.cursor)
	local at = context(ctx.bufnr, row, ctx.line, col)
	if not at then
		return {}
	end
	local result = {}
	local kind = vim.lsp.protocol.CompletionItemKind
	for _, label in ipairs(at.name and options[at.name].values or keys) do
		if (at.name or not at.used[label]) and vim.startswith(label, at.prefix) then
			local key = at.name or label
			local opt = options[key]
			local example = at.name and label or opt.example
			local doc = opt.description .. "\n\n```yaml\n#| " .. key .. ": " .. example .. "\n```"
			local replacement = at.space and (" " .. label) or label
			if not at.name and not at.colon then
				replacement = label .. ": "
			end
			table.insert(result, {
				label = label,
				kind = at.name and kind.Value or kind.Property,
				labelDetails = { description = at.name or opt.description },
				documentation = { kind = "markdown", value = doc },
				textEdit = { newText = replacement, range = vim.deepcopy(at.range) },
			})
		end
	end
	return result
end

function M:get_completions(ctx, callback)
	callback({
		items = self:enabled() and items(ctx) or {},
		is_incomplete_forward = true,
		is_incomplete_backward = true,
	})
end

function M.register()
	if cmp or not require("quarf").config.completion.enabled then
		return
	end
	local ok, blink = pcall(require, "blink.cmp")
	if not ok or not blink.add_source_provider or not blink.add_filetype_source then
		return
	end
	blink.add_source_provider(id, { name = "Quarf", module = "quarf.completion", score_offset = 20 })
	blink.add_filetype_source("quarto", id)
	cmp = blink
end

-- Blink blocks spaces as global triggers. Only open our menu after a
-- delimiter inside a cell option, leaving the user's global triggers intact.
function M.changed(buf)
	if not cmp or not M:enabled() or api.nvim_get_current_buf() ~= buf then
		return
	end
	local row, col = unpack(api.nvim_win_get_cursor(0))
	local line = api.nvim_get_current_line()
	local before = line:sub(1, col)
	if not before:match("^%s*#|") or not before:match("[%s%-]$") then
		return
	end
	local at = context(buf, row, line, col)
	if at and (at.prefix == "" or at.prefix:sub(-1) == "-") then
		-- Blink temporarily inserts "key: " while navigating. Wait for
		-- acceptance to close the key menu before offering values.
		local selected = at.name and cmp.is_visible() and cmp.get_selected_item()
		if selected and selected.source_id == id and selected.label == at.name then
			return
		end
		cmp.show({ providers = { id } })
	end
end

return M

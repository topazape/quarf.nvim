local options = require("quarf.yaml.options")
local encode = require("quarf.yaml.encode")
local M = {}

-- A field always edits one scalar at one path. Keep common values and
-- format overrides independent, leaving their interpretation to q2.
local function container(data, path)
	for _, key in ipairs(path) do
		data = data[key]
		if data == nil then
			return {}
		end
		if type(data) ~= "table" or (next(data) and vim.islist(data)) then
			return nil
		end
	end
	return data
end

local function bind(format, defaults)
	local fields = {}
	options.each(format, function(name, section, group_help)
		return function(key, kind, help)
			local function add(path, scope, existing)
				local source = container(defaults, path)
				if not source then
					return
				end
				local value = source[key]
				if (existing and value == nil) or type(value) == "table" or value == vim.NIL then
					return
				end
				table.insert(fields, {
					group = scope and ("%s (%s)"):format(name, scope) or name,
					group_help = group_help,
					path = path,
					key = key,
					kind = kind,
					help = help,
					default = value,
					value = value,
				})
			end
			if section == "execute" then
				add({ "execute" }, "document")
				if format then
					add({ "format", format, "execute" }, format, true)
				end
			elseif section == "margin" then
				add({ "format", format, "margin" })
			elseif section == "format" and format then
				add({}, "document", true)
				add({ "format", format }, format, defaults[key] ~= nil)
			else
				add({})
			end
		end
	end)
	return fields
end

-- Prune only containers emptied by the edit.
local function update(parent, field, depth)
	local key = field.path[depth]
	if not key then
		parent[field.key] = field.value
		return
	end
	local child = parent[key] or {}
	update(child, field, depth + 1)
	parent[key] = next(child) and child or nil
end

-- Follow the form order, then other metadata, then the nested sections.
local function key_order(fields)
	local rank = { name = -2, affiliation = -1, format = #fields + 2, margin = #fields + 3, execute = #fields + 4 }
	for i, field in ipairs(fields) do
		rank[field.key] = rank[field.key] or i
	end
	local other = #fields + 1
	return function(a, b)
		local x, y = rank[a] or other, rank[b] or other
		if x ~= y then
			return x < y
		end
		return tostring(a) < tostring(b)
	end
end

function M.new(defaults, format)
	if type(defaults) == "string" then
		local lines = vim.split(defaults, "\n", { plain = true })
		if lines[#lines] == "" then
			table.remove(lines)
		end
		if lines[1] ~= "---" then
			table.insert(lines, 1, "---")
			table.insert(lines, "---")
		end
		return {
			fields = {},
			preview = function()
				return lines
			end,
		}
	end
	local base = vim.deepcopy(defaults)
	if format then
		local selected
		if type(base.format) == "table" then
			selected = base.format[format]
		end
		if selected == nil then
			selected = vim.empty_dict()
		end
		base.format = { [format] = selected }
	end
	-- Keep complex author records intact. Expose the two simple fields
	-- only when the shortcut is lossless.
	local author = base.author
	local simple = base.affiliation == nil and (author == nil or type(author) == "string")
	if
		type(author) == "table"
		and type(author.name) == "string"
		and base.affiliation == nil
		and (author.affiliation == nil or type(author.affiliation) == "string")
		and vim.tbl_count(author) == (author.affiliation and 2 or 1)
	then
		base.author, base.affiliation = author.name, author.affiliation
		simple = true
	end
	local fields = bind(format, base)
	if not simple then
		fields = vim.tbl_filter(function(f)
			return f.key ~= "author" and f.key ~= "affiliation"
		end, fields)
	end
	local before = key_order(fields)
	local function preview(changed)
		local data = vim.deepcopy(base)
		for _, field in ipairs(fields) do
			if field.value ~= field.default then
				update(data, field, 1)
			end
		end
		if simple and data.affiliation then
			data.author = { { name = data.author, affiliation = data.affiliation } }
			data.affiliation = nil
		end
		if format and (not data.format or (type(data.format[format]) == "table" and not next(data.format[format]))) then
			data.format = format
		end
		local target = changed and container(data, changed.path)
		return encode(data, before, target, changed and changed.key)
	end
	return { fields = fields, format = format, preview = preview }
end

return M

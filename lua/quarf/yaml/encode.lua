-- Emit block collections so that additional Quarto keys and list items
-- survive edits to unrelated wizard fields. JSON quotes escape scalar text.
local function key_text(key)
	if
		type(key) == "string"
		and key:match("^[%a_][%w_.-]*$")
		and not vim.tbl_contains({ "true", "false", "null", "yes", "no", "on", "off", "y", "n" }, key:lower())
	then
		return key
	end
	return vim.json.encode(key)
end

return function(data, before, target, focus)
	local lines, cursor = { "---" }, nil
	local function write(value, indent, prefix)
		if type(value) ~= "table" or not next(value) then
			table.insert(lines, prefix .. " " .. vim.json.encode(value))
			return
		end
		local list = vim.islist(value)
		local keys = vim.tbl_keys(value)
		if list then
			table.sort(keys)
		else
			table.sort(keys, before)
		end
		-- Put the first key of a list item on the same line as its dash.
		local first = indent
		if prefix then
			if list or prefix:sub(-1) == ":" then
				table.insert(lines, prefix)
			else
				first = prefix .. " "
			end
		end
		for i, key in ipairs(keys) do
			if value == target and key == focus then
				cursor = #lines + 1
			end
			local marker = list and "-" or key_text(key) .. ":"
			write(value[key], indent .. "  ", (i == 1 and first or indent) .. marker)
		end
	end
	if next(data) then
		write(data, "")
	end
	table.insert(lines, "---")
	return lines, cursor
end

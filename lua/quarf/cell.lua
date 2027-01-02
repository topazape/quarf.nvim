local M = {}

-- All document positions are one-based, including both fence lines.
local function inline_math(line, row, out)
	local i, start, ticks = 1
	while i <= #line do
		local ch = line:sub(i, i)
		if ch == "\\" then
			i = i + 2
		elseif ch == "`" then
			local run = line:sub(i):match("^`+")
			if not ticks then
				ticks = run
			elseif ticks == run then
				ticks = nil
			end
			i = i + #run
		else
			if ch == "$" and not ticks then
				local next_char = line:sub(i + 1, i + 1)
				if start and i > start + 1 and not line:sub(i - 1, i - 1):match("%s") and not next_char:match("%d") then
					out[row] = out[row] or {}
					table.insert(out[row], {
						row = row,
						left = start - 1,
						right = i - 1,
						kind = "inline",
						source = line:sub(start + 1, i - 1),
					})
					start = nil
				elseif not start and next_char:match("%S") then
					start = i
				end
			end
			i = i + 1
		end
	end
end

local function boolean(value)
	value = value:lower()
	if value == "true" or value == "false" then
		return value == "true"
	end
end

-- Only a bare first field is a positional knitr label.
local function open_fence(mark, info, row)
	local c = { first = row, mark = mark, typst = info == "{=typst}" }
	local tail = info:match("^{%s*[rR](.-)}$")
	if not tail or (tail ~= "" and not tail:match("^[%s,]")) then
		return c
	end
	c.r = true
	c.options = { rows = {} }
	local fields = tail:gsub("^%s*,?%s*", "")
	c.label = fields:match("^([^,]*)"):match("^([%w_.-]+)%s*$")
	c.has_fence_options = fields ~= "" and vim.trim(fields) ~= c.label
	-- Stop at complex R expressions rather than treating their commas as separators.
	for field in fields:gmatch("[^,]+") do
		if field:find("[^%w%s_.=%-]") then
			break
		end
		local value = field:match("^%s*eval%s*=%s*(%a+)%s*$")
		if value then
			c.eval = boolean(value)
		end
	end
	return c
end

function M.option_text(line)
	return line:match("^%s*#|%s*(.*)$")
end

-- Blank lines may separate options. The first non-option starts the body.
local function body_line(c, line, row)
	if not line:match("%S") then
		return
	end
	if c.code then
		c.code.last = row
		return
	end
	local text = M.option_text(line)
	if not text then
		c.code = { first = row, last = row }
		return
	end
	local opts = c.options
	local key, value = text:match("^([%w_.-]+)%s*:%s*(.-)%s*$")
	opts.last = row
	opts.rows[row] = key or true -- Include incomplete options during completion.
	if value then
		value = value:gsub("%s+#.*$", "")
	end
	if key == "label" then
		c.label = value:gsub("^['\"]", ""):gsub("['\"]$", "")
	elseif key == "eval" then
		c.eval = boolean(value)
	end
end

function M.closes(mark, trim)
	return #trim >= #mark and trim:match("^" .. mark:sub(1, 1) .. "+$") ~= nil
end

function M.destination(c)
	if c.code then
		return c.code.first
	end
	local blank = (c.options.last or c.first) + 1
	return blank < c.last and blank or c.first
end

function M.parse(lines)
	local doc = { lines = lines, cells = {}, blocks = {}, inline = {}, headings = {}, protected = {} }
	local fence, math_start, comment
	local yaml = lines[1] and vim.trim(lines[1]) == "---"
	for row, line in ipairs(lines) do
		local trim = vim.trim(line)
		if yaml then
			doc.protected[row] = true
			if row > 1 and (trim == "---" or trim == "...") then
				doc.yaml_end = row
				yaml = false
			end
		elseif comment then
			doc.protected[row] = true
			if trim:find("-->", 1, true) then
				comment = false
			end
		elseif fence then
			doc.protected[row] = true
			if M.closes(fence.mark, trim) then
				fence.last = row
				if fence.r then
					table.insert(doc.cells, fence)
				elseif fence.typst then
					-- Only a single equation, never surrounding markup or embedded code.
					local source = vim.trim(table.concat(lines, "\n", fence.first + 1, row - 1))
					local body = source:match("^%$([^$#]+)%$$")
					if body and body:find("%S") then
						table.insert(doc.blocks, { row = row, kind = "typst", source = source })
					end
				end
				fence = nil
			elseif fence.r then
				body_line(fence, line, row)
			end
		else
			local mark = trim:match("^````*") or trim:match("^~~~~*")
			-- A new fence or HTML comment ends an unfinished display equation.
			if trim:match("^<!%-%-") then
				math_start = nil
				comment = not trim:find("-->", 1, true)
				doc.protected[row] = true
			elseif mark then
				math_start = nil
				fence = open_fence(mark, vim.trim(trim:sub(#mark + 1)), row)
				doc.protected[row] = true
			elseif math_start then
				doc.protected[row] = true
				if trim == "$$" or trim:match("^%$%$%s*{#.-}$") then
					table.insert(
						doc.blocks,
						{ row = row, kind = "latex", source = table.concat(lines, "\n", math_start + 1, row - 1) }
					)
					math_start = nil
				end
			elseif trim == "$$" then
				math_start = row
				doc.protected[row] = true
			elseif trim:match("^%$%$.+%$%$") then
				table.insert(doc.blocks, { row = row, kind = "latex", source = trim:match("^%$%$(.-)%$%$") })
			else
				if line:match("^#+%s") then
					table.insert(doc.headings, row)
				end
				if line:find("$", 1, true) then
					inline_math(line, row, doc.inline)
				end
			end
		end
	end
	return doc
end

function M.label_pattern(format)
	local prefix, width, suffix
	if type(format) == "string" then
		prefix, width, suffix = format:match("^([^%%]*)%%(%d*)d([^%%]*)$")
	end
	assert(
		prefix and (width == "" or width:match("^0[1-9]%d?$")) and not format:find("[%s%c]"),
		"quarf: cell.label must be false or a label containing one %d or zero-padded integer such as cell-%03d"
	)
	return "^" .. vim.pesc(prefix) .. "(%d+)" .. vim.pesc(suffix) .. "$"
end

function M.next_label(doc, format)
	local pattern = M.label_pattern(format)
	local highest = 0
	for _, c in ipairs(doc.cells) do
		local number = c.label and c.label:match(pattern)
		if number then
			highest = math.max(highest, tonumber(number))
		end
	end
	return format:format(highest + 1)
end

function M.read(buf)
	return M.parse(vim.api.nvim_buf_get_lines(buf, 0, -1, false))
end

function M.at(doc, row)
	for _, c in ipairs(doc.cells) do
		if c.first <= row and row <= c.last then
			return c
		end
	end
end

local function eligible(c, mode, selection)
	return c.code and (selection or mode == "current" or c.eval ~= false)
end

-- arf tracks edits within the range. Check the surrounding document here.
function M.valid_range(doc, first, last, mode, selection)
	local c = M.at(doc, first)
	if not c or not eligible(c, mode, selection) then
		return false
	end
	if selection then
		return first > c.first and last < c.last
	end
	return first == c.first + 1 and last == c.last - 1
end

function M.ranges(doc, row, mode, selection)
	local ranges = {}
	for _, c in ipairs(doc.cells) do
		local in_scope = selection
			or mode == "all"
			or (mode == "above" and c.last < row)
			or (mode == "below" and c.last >= row)
			or (mode == "current" and c.first <= row and row <= c.last)
		if in_scope and eligible(c, mode, selection) then
			local first, last = c.first + 1, c.last - 1
			if selection then
				first = math.max(first, selection[1])
				last = math.min(last, selection[2])
			end
			for i = math.max(first, c.code.first), math.min(last, c.code.last) do
				if doc.lines[i]:match("%S") and not doc.lines[i]:match("^%s*#") then
					table.insert(ranges, { first = first, last = last })
					break
				end
			end
		end
	end
	return ranges
end
return M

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
					table.insert(out, { row = row, left = start - 1, right = i - 1, tex = line:sub(start + 1, i - 1) })
					start = nil
				elseif not start and next_char:match("%S") then
					start = i
				end
			end
			i = i + 1
		end
	end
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
				yaml = false
			end
		elseif comment then
			doc.protected[row] = true
			if trim:find("-->", 1, true) then
				comment = false
			end
		elseif fence then
			doc.protected[row] = true
			if #trim >= #fence.mark and trim:match("^" .. fence.mark:sub(1, 1) .. "+$") then
				fence.last = row
				if fence.r then
					table.insert(doc.cells, fence)
				end
				fence = nil
			elseif fence.r then
				local label = line:match("^%s*#|%s*label:%s*(.-)%s*$")
				if label then
					fence.label = label:gsub("%s+#.*$", ""):gsub("^['\"]", ""):gsub("['\"]$", "")
				end
			end
		elseif math_start then
			doc.protected[row] = true
			if trim:match("^%$%$%s*$") or trim:match("^%$%$%s*{#.-}$") then
				table.insert(doc.blocks, { row = row, tex = table.concat(lines, "\n", math_start + 1, row - 1) })
				math_start = nil
			end
		else
			local mark = trim:match("^````*") or trim:match("^~~~~*")
			if trim:match("^<!%-%-") then
				comment = not trim:find("-->", 1, true)
				doc.protected[row] = true
			elseif mark then
				local info = vim.trim(trim:sub(#mark + 1))
				local tail = info:match("^{%s*[rR](.-)}$")
				fence = {
					first = row,
					mark = mark,
					r = tail and (tail == "" or tail:match("^[%s,]") ~= nil),
					label = tail and tail:match("^%s*,?%s*([%w_.-]+)%s*,?") or nil,
				}
				doc.protected[row] = true
			elseif trim == "$$" then
				math_start = row
				doc.protected[row] = true
			elseif trim:match("^%$%$.+%$%$") then
				table.insert(doc.blocks, { row = row, tex = trim:match("^%$%$(.-)%$%$") })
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

function M.ranges(doc, row, mode, selection)
	local ranges = {}
	for _, c in ipairs(doc.cells) do
		local first, last = c.first + 1, c.last - 1
		if selection then
			first = math.max(first, selection[1])
			last = math.min(last, selection[2])
		end
		if
			selection
			or mode == "all"
			or (mode == "above" and c.last < row)
			or (mode == "below" and c.last >= row)
			or (mode == "current" and row >= c.first and row <= c.last)
		then
			for i = first, last do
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

local cell = require("quarf.cell")
local quarf = require("quarf")
local api = vim.api
local M = {}
local function warn(msg)
	vim.notify("quarf: " .. msg, vim.log.levels.WARN)
end
local function move(row)
	api.nvim_win_set_cursor(0, { row, 0 })
end
local function neighbor(doc, row, dir)
	local target
	for _, c in ipairs(doc.cells) do
		if dir == 1 and c.first > row then
			target = c
			break
		end
		if dir == -1 and c.last < row then
			target = c
		end
	end
	return target
end

local function jump(doc, row, dir)
	local target = neighbor(doc, row, dir)
	if target then
		move(cell.destination(target))
	end
end

local function list_cells(buf, doc)
	if #doc.cells == 0 then
		return warn("No R cells")
	end
	local win = api.nvim_get_current_win()
	local tick = api.nvim_buf_get_changedtick(buf)
	local items = {}
	for i, c in ipairs(doc.cells) do
		local preview = c.code and vim.trim(doc.lines[c.code.first]) or "(empty)"
		items[i] = ("%d  %s  %s"):format(i, c.label or "(unnamed)", preview)
	end
	vim.ui.select(items, { prompt = "R cells" }, function(_, index)
		if not index or not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf then
			return
		end
		if api.nvim_buf_get_changedtick(buf) ~= tick then
			return warn("Document changed. Reopen the cell list")
		end
		api.nvim_win_set_cursor(win, { cell.destination(doc.cells[index]), 0 })
	end)
end

local function header(doc, indent, mark)
	local lines = { indent .. mark .. "{r}" }
	local format = quarf.config.cell.label
	if format then
		table.insert(lines, indent .. "#| label: " .. cell.next_label(doc, format))
	end
	return lines
end

local function insert_cell(buf, doc, row)
	local c = cell.at(doc, row)
	if not c and doc.protected[row] then
		return warn("Outside prose or an R cell")
	end
	local pos = c and c.last or row
	local replace = not c and doc.lines[row] == ""
	local start = replace and pos - 1 or pos
	local lines = header(doc, "", "```")
	vim.list_extend(lines, { "", "```" })
	api.nvim_buf_set_lines(buf, start, pos, false, lines)
	move(start + #lines - 1)
	return vim.cmd.startinsert()
end

local function split(buf, doc, c, row)
	if not c.code or row < c.code.first or row > c.code.last then
		return warn("Split on a code line")
	end
	-- A body comment must not become an option in the new cell.
	local first = row
	while not doc.lines[first]:match("%S") do
		first = first + 1
	end
	if cell.option_text(doc.lines[first]) then
		return warn("Splitting here would turn a comment into a cell option")
	end
	local indent = doc.lines[c.first]:match("^%s*")
	local lines = { indent .. c.mark, "" }
	vim.list_extend(lines, header(doc, indent, c.mark))
	api.nvim_buf_set_lines(buf, row - 1, row - 1, false, lines)
	move(row + #lines)
end

local function delete_cell(buf, doc, c)
	local first, last = c.first, c.last
	local function blank(i)
		return doc.lines[i] and not doc.lines[i]:match("%S")
	end
	-- Remove only the separator made redundant by this deletion.
	if blank(last + 1) and (first == 1 or blank(first - 1)) then
		last = last + 1
	elseif last == #doc.lines and blank(first - 1) then
		first = first - 1
	end
	api.nvim_buf_set_lines(buf, first - 1, last, false, {})
	local target = last + 1
	while blank(target) do
		target = target + 1
	end
	local removed = last - first + 1
	move(doc.lines[target] and target - removed or math.max(1, first - 1))
end

local function merge(buf, doc, c)
	local other = neighbor(doc, c.last, 1)
	if not other then
		return warn("No next R cell")
	end
	for i = c.last + 1, other.first - 1 do
		if doc.lines[i]:match("%S") then
			return warn("Only blank lines may separate cells")
		end
	end
	if other.has_fence_options then
		return warn("Next cell has fence options")
	end
	for _, key in pairs(other.options.rows) do
		if key ~= "label" then
			return warn("Next cell has options other than label")
		end
	end
	local lines = {}
	if other.code then
		for i = other.code.first, other.code.last do
			if cell.closes(c.mark, vim.trim(doc.lines[i])) then
				return warn("Next cell contains the closing fence of this cell")
			end
			table.insert(lines, doc.lines[i])
		end
	end
	table.insert(lines, doc.lines[c.last])
	api.nvim_buf_set_lines(buf, c.last - 1, other.last, false, lines)
	move(other.code and c.last or cell.destination(c))
end

local function run(buf, doc, row, action, opts)
	local selection = opts.range > 0 and { opts.line1, opts.line2 } or nil
	local mode = ({ RunAbove = "above", RunBelow = "below", RunAll = "all" })[action] or "current"
	local ranges = cell.ranges(doc, row, mode, selection)
	if #ranges == 0 then
		return warn("No R code in range")
	end
	local ok, arf = pcall(require, "arf")
	if not ok then
		return warn("arf.nvim is required to run R cells")
	end
	if type(arf.run_ranges) ~= "function" or not arf.supports_range_validation then
		return warn("Cannot validate R cell ranges")
	end
	local accepted = arf.run_ranges(buf, ranges, {
		inline = quarf.config.inline,
		validate = function(source, _, first, last)
			local current = quarf.document(source)
			return current == doc or cell.valid_range(current, first, last, mode, selection)
		end,
	})
	if accepted and action == "RunNext" then
		jump(doc, row, 1)
	end
end

function M.perform(action, opts)
	local buf = api.nvim_get_current_buf()
	local row = api.nvim_win_get_cursor(0)[1]
	local doc = quarf.document(buf)
	if action == "NextCell" or action == "PrevCell" then
		return jump(doc, row, action == "NextCell" and 1 or -1)
	elseif action == "ListCells" then
		return list_cells(buf, doc)
	elseif action == "InsertCell" then
		return insert_cell(buf, doc, row)
	elseif action == "DeleteCell" or action == "SplitCell" or action == "MergeCell" then
		local c = cell.at(doc, row)
		if not c then
			return warn("No R cell here")
		end
		if action == "DeleteCell" then
			return delete_cell(buf, doc, c)
		elseif action == "MergeCell" then
			return merge(buf, doc, c)
		end
		return split(buf, doc, c, row)
	end
	return run(buf, doc, row, action, opts)
end
return M

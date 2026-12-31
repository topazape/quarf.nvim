local cell = require("quarf.cell")
local api = vim.api
local M = {}
local function warn(msg)
	vim.notify("quarf: " .. msg, vim.log.levels.WARN)
end
local function move(row)
	api.nvim_win_set_cursor(0, { row, 0 })
end
local function jump(doc, row, dir)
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
	if target then
		move(target.first + 1)
	end
end

function M.perform(action, opts)
	local buf = api.nvim_get_current_buf()
	local row = api.nvim_win_get_cursor(0)[1]
	local doc = require("quarf").document(buf)
	local c = cell.at(doc, row)
	if action == "NextCell" or action == "PrevCell" then
		return jump(doc, row, action == "NextCell" and 1 or -1)
	elseif action == "InsertCell" then
		if not c and doc.protected[row] then
			return warn("Outside prose or an R cell")
		end
		local pos = c and c.last or row
		local replace = not c and doc.lines[row] == ""
		local start = replace and pos - 1 or pos
		local format = require("quarf").config.cell.label
		local lines = { "```{r}", "", "```" }
		if format then
			table.insert(lines, 2, "#| label: " .. cell.next_label(doc, format))
		end
		api.nvim_buf_set_lines(buf, start, pos, false, lines)
		move(start + #lines - 1)
		return vim.cmd.startinsert()
	elseif action == "DeleteCell" or action == "SplitCell" then
		if not c then
			return warn("No R cell here")
		end
		if action == "DeleteCell" then
			api.nvim_buf_set_lines(buf, c.first - 1, c.last, false, {})
			return move(math.min(c.first, api.nvim_buf_line_count(buf)))
		end
		if row <= c.first or row >= c.last then
			return warn("Split on a code line")
		end
		api.nvim_buf_set_lines(buf, row - 1, row - 1, false, { c.mark, "", c.mark .. "{r}" })
		return move(row + 3)
	end
	local selection = opts.range > 0 and { opts.line1, opts.line2 } or nil
	local mode = ({ RunAbove = "above", RunBelow = "below", RunAll = "all" })[action] or "current"
	local ranges = cell.ranges(doc, row, mode, selection)
	if #ranges == 0 then
		return warn("No R code in range")
	end
	local ok, arf = pcall(require, "arf")
	if not ok or not arf.run_ranges or not arf.supports_range_validation then
		return warn("Update arf.nvim for run_ranges() validation")
	end
	local quarf = require("quarf")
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
return M

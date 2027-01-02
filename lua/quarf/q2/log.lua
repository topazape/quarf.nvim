local api = vim.api
local M = {}
local buf

function M.open()
	if not buf or not api.nvim_buf_is_valid(buf) then
		return vim.notify("quarf: No q2 log", vim.log.levels.WARN)
	end
	vim.cmd("botright 12split")
	api.nvim_win_set_buf(0, buf)
end

-- A job channel may deliver the same line across several callbacks.
-- Keep the unfinished row for each stream so stderr cannot split stdout.
function M.new()
	if buf and api.nvim_buf_is_valid(buf) then
		api.nvim_buf_delete(buf, { force = true })
	end
	buf = api.nvim_create_buf(false, true)
	vim.bo[buf].modifiable = false
	local target, pending, count = buf, {}, 0
	return function(_, data, stream)
		if target ~= buf or not api.nvim_buf_is_loaded(target) then
			return
		end
		local row = pending[stream]
		local complete = data[#data] == ""
		if complete then
			table.remove(data)
		end
		vim.bo[target].modifiable = true
		if row and #data > 0 then
			local line = api.nvim_buf_get_lines(target, row, row + 1, false)[1]
			api.nvim_buf_set_lines(target, row, row + 1, false, { line .. table.remove(data, 1) })
		end
		if #data > 0 then
			api.nvim_buf_set_lines(target, count, -1, false, data)
			count = count + #data
			row = count - 1
		end
		if complete then
			row = nil
		end
		pending[stream] = row
		vim.bo[target].modifiable = false
	end
end

return M

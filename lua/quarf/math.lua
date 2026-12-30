local api = vim.api
local formula = require("quarf.formula")
local ns = api.nvim_create_namespace("quarf.math")
local M = {}
local states = {}

-- Snacks can read PNG dimensions itself. Populate its identify cache for
-- Typst PNGs on machines without ImageMagick.
local function prepare(path)
	local image = require("snacks").image
	if vim.fn.executable("magick") + vim.fn.executable("identify") == 0 then
		local convert = image.convert.convert({ src = path })
		local size = image.util.dim(path)
		vim.fn.writefile({ ("PNG %dx%d 144x144"):format(size.width, size.height) }, convert:tmpfile("png.info"))
	end
	return image
end

local function release(item)
	if item.image then
		item.image:close()
	end
	if item.win and api.nvim_win_is_valid(item.win) then
		api.nvim_win_close(item.win, true)
	end
end
function M.close(buf)
	local state = states[buf]
	if state then
		state.request = nil
	end
	if state and state.hover then
		local hover = state.hover
		state.hover = nil
		release(hover)
	end
end
function M.clear(buf)
	M.close(buf)
	local state = states[buf]
	states[buf] = nil
	if state then
		for _, item in pairs(state.items) do
			release(item)
		end
		api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	end
end

function M.moved(buf)
	local state = states[buf]
	if not state or api.nvim_get_current_buf() ~= buf then
		return
	end
	local pos = api.nvim_win_get_cursor(0)
	local match
	for _, item in ipairs(state.doc.inline) do
		if item.row == pos[1] and pos[2] >= item.left and pos[2] <= item.right then
			match = item
			break
		end
	end
	if not match then
		return M.close(buf)
	end
	state.request = nil
	local old = state.hover
	if old and (old.row ~= match.row or old.left ~= match.left) then
		M.close(buf)
		old = nil
	end
	if old and old.row == match.row and old.left == match.left and old.tex == match.tex then
		return
	end
	state.request = match
	vim.defer_fn(function()
		if states[buf] ~= state or state.request ~= match then
			return
		end
		formula.png(match.tex, function(path)
			if not path or states[buf] ~= state or state.request ~= match or api.nvim_get_current_buf() ~= buf then
				return
			end
			local image = prepare(path)
			local size = image.util.pixels_to_cells(image.util.dim(path))
			M.close(buf)
			local scratch = api.nvim_create_buf(false, true)
			vim.bo[scratch].bufhidden = "wipe"
			match.win = api.nvim_open_win(scratch, false, {
				relative = "cursor",
				row = 1,
				col = 0,
				style = "minimal",
				focusable = false,
				width = math.min(size.width, vim.o.columns),
				height = math.min(size.height, math.floor(vim.o.lines / 2)),
			})
			state.hover = match
			match.image = image.placement.new(scratch, path, {})
		end)
	end, 120)
end

function M.refresh(buf, doc)
	if #doc.blocks == 0 and #doc.inline == 0 then
		return M.clear(buf)
	end
	if not formula.available() then
		return vim.notify_once("quarf: math preview requires Pandoc 3 and Typst", vim.log.levels.WARN)
	end
	local ok, backend = pcall(require, "arf.snacks")
	if not ok or not backend.available() then
		return vim.notify_once("quarf: math preview requires arf.nvim and Snacks inline images", vim.log.levels.WARN)
	end
	local state = states[buf] or { items = {} }
	states[buf] = state
	state.doc = doc
	state.request = nil
	M.moved(buf)
	-- Track the closing delimiter through edits so an invalid formula can
	-- keep its last successful preview without reusing another block's image.
	local by_row = {}
	for _, item in pairs(state.items) do
		local pos = api.nvim_buf_get_extmark_by_id(buf, ns, item.id, {})
		if pos[1] then
			by_row[pos[1] + 1] = item
		end
	end
	local items, ordered = {}, {}
	for _, block in ipairs(doc.blocks) do
		local item = by_row[block.row] or {}
		item.row = block.row
		item.id = api.nvim_buf_set_extmark(buf, ns, item.row - 1, 0, { id = item.id, virt_lines = item.grid or {} })
		items[item.id] = item
		ordered[#ordered + 1] = item
	end
	for id, item in pairs(state.items) do
		if not items[id] then
			release(item)
			api.nvim_buf_del_extmark(buf, ns, id)
		end
	end
	state.items = items
	local function next_block(i)
		if states[buf] ~= state or state.doc ~= doc or not doc.blocks[i] then
			return
		end
		local block = doc.blocks[i]
		local item = ordered[i]
		formula.png(block.tex, function(path)
			if states[buf] ~= state or state.doc ~= doc then
				return
			end
			if path and path ~= item.path then
				prepare(path)
				release(item)
				item.path = path
				item.image = backend.new(buf, item.row - 1, path, function(grid)
					if states[buf] ~= state or state.items[item.id] ~= item or item.path ~= path then
						return
					end
					item.grid = grid
					local pos = api.nvim_buf_get_extmark_by_id(buf, ns, item.id, {})
					if pos[1] then
						api.nvim_buf_set_extmark(buf, ns, pos[1], 0, { id = item.id, virt_lines = grid })
					end
				end)
			end
			next_block(i + 1)
		end)
	end
	next_block(1)
end
return M

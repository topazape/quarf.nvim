local api = vim.api
local formula = require("quarf.formula")
local ns = api.nvim_create_namespace("quarf.math")
local M = {}
local states = {}
local warning = { { " ⚠ Outdated", "DiagnosticWarn" } }

local function current(buf, state)
	return states[buf] == state and api.nvim_buf_is_loaded(buf) and state.tick == api.nvim_buf_get_changedtick(buf)
end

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
		if item.backend then
			item.backend.close(item.image)
		else
			item.image:close()
		end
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
		if hover.warning then
			api.nvim_buf_del_extmark(buf, ns, hover.warning)
		end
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
	if not state or not current(buf, state) or api.nvim_get_current_buf() ~= buf then
		return
	end
	local pos = api.nvim_win_get_cursor(0)
	local equations = state.doc.inline[pos[1]]
	if not equations then
		return M.close(buf)
	end
	local match
	for _, item in ipairs(equations) do
		if pos[2] >= item.left and pos[2] <= item.right then
			match = item
			break
		end
	end
	if not match then
		return M.close(buf)
	end
	if state.request == match then
		return
	end
	state.request = nil
	local old = state.hover
	if old and (old.row ~= match.row or old.left ~= match.left) then
		M.close(buf)
		old = nil
	end
	if old and old.source == match.source and old.background == vim.o.background then
		if old.warning then
			api.nvim_buf_del_extmark(buf, ns, old.warning)
			old.warning = nil
		end
		return
	end
	state.request = match
	vim.defer_fn(function()
		if not current(buf, state) or state.request ~= match then
			return
		end
		formula.png(match, function(path)
			if not current(buf, state) or state.request ~= match or api.nvim_get_current_buf() ~= buf then
				return
			end
			if not path then
				if old then
					old.warning = api.nvim_buf_set_extmark(
						buf,
						ns,
						old.row - 1,
						0,
						{ id = old.warning, virt_text = warning, right_gravity = false }
					)
				end
				return
			end
			local image = prepare(path)
			local size = image.util.pixels_to_cells(image.util.dim(path))
			M.close(buf)
			local scratch = api.nvim_create_buf(false, true)
			vim.bo[scratch].bufhidden = "wipe"
			local hover = { row = match.row, left = match.left, source = match.source, background = vim.o.background }
			hover.win = api.nvim_open_win(scratch, false, {
				relative = "cursor",
				row = 1,
				col = 0,
				style = "minimal",
				focusable = false,
				width = math.min(size.width, vim.o.columns),
				height = math.min(size.height, math.floor(vim.o.lines / 2)),
			})
			state.hover = hover
			hover.image = image.placement.new(scratch, path, {})
		end)
	end, 120)
end

local function paint(buf, item)
	local pos = api.nvim_buf_get_extmark_by_id(buf, ns, item.id, {})
	if pos[1] then
		api.nvim_buf_set_extmark(buf, ns, pos[1], 0, {
			id = item.id,
			virt_lines = item.grid or {},
			virt_text = item.stale and warning or nil,
		})
	end
end

function M.refresh(buf, doc)
	if #doc.blocks == 0 and not next(doc.inline) then
		return M.clear(buf)
	end
	if not formula.available() then
		return vim.notify_once("quarf: math preview requires Typst", vim.log.levels.WARN)
	end
	local ok, arf = pcall(require, "arf")
	local backend = ok and arf.image
	if not backend or not backend.available() then
		return vim.notify_once("quarf: math preview requires arf.image and Snacks inline images", vim.log.levels.WARN)
	end
	local state = states[buf] or { items = {} }
	states[buf] = state
	state.tick = api.nvim_buf_get_changedtick(buf)
	state.doc = doc
	state.request = nil
	M.moved(buf)
	-- Track the closing delimiter through edits so an invalid formula can
	-- keep its last successful preview without reusing another block's image.
	local by_row = {}
	for _, mark in ipairs(api.nvim_buf_get_extmarks(buf, ns, 0, -1, {})) do
		if state.items[mark[1]] then
			by_row[mark[2] + 1] = state.items[mark[1]]
		end
	end
	local items, pending = {}, {}
	local background = vim.o.background
	for _, block in ipairs(doc.blocks) do
		local item = by_row[block.row]
		if not item then
			item = { id = api.nvim_buf_set_extmark(buf, ns, block.row - 1, 0, {}), backend = backend }
		elseif item.image and item.row ~= block.row then
			backend.update(item.image, buf, block.row - 1)
		end
		item.row = block.row
		items[item.id] = item
		if item.source ~= block.source or item.kind ~= block.kind or item.background ~= background then
			pending[#pending + 1] = { item = item, block = block }
		elseif item.stale then
			item.stale = false
			paint(buf, item)
		end
	end
	for id, item in pairs(state.items) do
		if not items[id] then
			release(item)
			api.nvim_buf_del_extmark(buf, ns, id)
		end
	end
	state.items = items
	local function next_block(i)
		local job = pending[i]
		if not job then
			return
		end
		local item = job.item
		formula.png(job.block, function(path)
			if not current(buf, state) or state.items ~= items then
				return
			end
			if not path then
				if item.image then
					item.stale = true
					paint(buf, item)
				end
			else
				item.source, item.kind = job.block.source, job.block.kind
				item.background, item.stale = background, false
				if path == item.path then
					paint(buf, item)
				else
					prepare(path)
					release(item)
					item.path = path
					item.image = backend.new(buf, item.row - 1, path, function(grid)
						if states[buf] == state and state.items[item.id] == item and item.path == path then
							item.grid = grid
							paint(buf, item)
						end
					end, require("quarf").config.math_size)
				end
			end
			next_block(i + 1)
		end)
	end
	next_block(1)
end
return M

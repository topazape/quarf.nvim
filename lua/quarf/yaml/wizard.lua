local api = vim.api
local M = {}
local ns = api.nvim_create_namespace("quarf.yaml")

local function pane(row, col, width, height, title, footer)
	local buf = api.nvim_create_buf(false, true)
	vim.bo[buf].bufhidden = "wipe"
	local win = api.nvim_open_win(buf, false, {
		relative = "editor",
		style = "minimal",
		border = "rounded",
		row = row,
		col = col,
		width = width,
		height = height,
		title = " " .. title .. " ",
		footer = footer,
	})
	vim.wo[win].wrap = false
	local function write(lines)
		vim.bo[buf].modifiable = true
		api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		vim.bo[buf].modifiable = false
		vim.bo[buf].modified = false
	end
	return { buf = buf, win = win, write = write }
end

local function prompt(field, set)
	local function prompt_value(prompt, default)
		vim.ui.input({ prompt = prompt .. ": ", default = default }, function(input)
			if not input then
				return
			end
			if input == "" then
				return set(nil)
			end
			if field.kind == "number" then
				set(tonumber(input) or input)
			else
				set(input)
			end
		end)
	end
	local kind = field.kind
	if kind == "bool" then
		set(not field.value)
	elseif type(kind) == "table" then
		vim.ui.select(kind.items or kind, {
			prompt = field.key,
			format_item = function(value)
				return kind.labels and kind.labels[value] or tostring(value)
			end,
		}, function(value)
			if value == nil then
				return
			end
			if value == "" and kind.prompt then
				local current = field.value or ""
				if kind.clear_preset and kind.labels[current] then
					current = ""
				end
				prompt_value(kind.prompt, tostring(current))
			else
				set(value)
			end
		end)
	else
		prompt_value(field.key, tostring(field.value or ""))
	end
end

function M.open(buf, model, insert)
	local width = math.min(vim.o.columns, 108)
	local height = math.min(vim.o.lines - vim.o.cmdheight - 2, 34)
	if width < 40 or height < 12 then
		return vim.notify("quarf: Enlarge the editor to open the YAML wizard", vim.log.levels.WARN)
	end
	local row = math.floor((vim.o.lines - vim.o.cmdheight - height) / 2)
	local col = math.floor((vim.o.columns - width) / 2)
	local side = width >= 78
	local left = side and math.floor(width / 2) or width
	local top = side and height or math.ceil(height * 0.6)
	local menu = pane(row, col, left - 2, top - 2, (model.format or "YAML") .. "  Enter edit  x unset  r restore", " ")
	local yaml = pane(
		side and row or row + top,
		side and col + left or col,
		(side and width - left or width) - 2,
		(side and height or height - top) - 2,
		"YAML   e edit",
		" Tab switch   i insert   q cancel "
	)
	vim.wo[menu.win].cursorline = true
	vim.wo[yaml.win].wrap = true
	api.nvim_set_current_win(menu.win)

	local closed, raw = false, false
	local function close()
		if closed then
			return
		end
		closed = true
		for _, p in ipairs({ menu, yaml }) do
			if api.nvim_win_is_valid(p.win) then
				api.nvim_win_close(p.win, true)
			end
		end
	end
	local rows, headers = {}, {}
	local function describe()
		if raw then
			return
		end
		local row = api.nvim_win_get_cursor(menu.win)[1]
		local field = rows[row]
		local help = field and field.help or headers[row] or "j/k move   Space edit"
		api.nvim_win_set_config(menu.win, { footer = " " .. help .. " " })
	end
	local function draw(changed)
		local lines, group = {}
		for _, field in ipairs(model.fields) do
			if field.group ~= group then
				group = field.group
				table.insert(lines, group)
				headers[#lines] = field.group_help or false
			end
			local value = field.value == nil and "-" or tostring(field.value):gsub("[\r\n]", " ")
			if type(field.kind) == "table" and field.kind.show_label then
				value = field.kind.labels[value] or value
			end
			table.insert(lines, ("  %-19s %s"):format(field.key, value))
			rows[#lines] = field
		end
		if #lines == 0 then
			lines = { "Literal YAML", "  e   Edit the preview" }
		end
		menu.write(lines)
		api.nvim_buf_clear_namespace(menu.buf, ns, 0, -1)
		for line in pairs(headers) do
			api.nvim_buf_set_extmark(menu.buf, ns, line - 1, 0, { line_hl_group = "Title" })
		end
		local output, cursor = model.preview(changed)
		yaml.write(output)
		if cursor then
			api.nvim_win_set_cursor(yaml.win, { cursor, 0 })
		end
		describe()
	end
	local function edit(action)
		if raw then
			return vim.notify("quarf: Edit the YAML preview directly")
		end
		local field = rows[api.nvim_win_get_cursor(menu.win)[1]]
		if not field then
			return
		end
		local function set(value)
			if closed or raw then
				return
			end
			field.value = value
			draw(field)
		end
		if action == "restore" then
			set(field.default)
		elseif action == "unset" then
			set(nil)
		else
			prompt(field, set)
		end
	end
	local function current()
		return api.nvim_buf_get_lines(yaml.buf, 0, -1, false)
	end
	local function submit()
		local lines = current()
		close()
		insert(lines)
	end
	local function direct()
		api.nvim_set_current_win(yaml.win)
		if raw then
			return
		end
		raw = true
		vim.bo[yaml.buf].modifiable = true
		vim.keymap.del("n", "i", { buffer = yaml.buf })
		api.nvim_win_set_config(yaml.win, { title = " YAML source ", footer = " Ctrl-S insert   q cancel " })
		menu.write({
			"Editing YAML directly",
			"",
			"  Tab     Switch panes",
			"  Ctrl-S  Insert header",
			"  q       Cancel",
		})
		api.nvim_win_set_config(menu.win, { title = " Quarf ", footer = " YAML source mode " })
	end
	for _, p in ipairs({ menu, yaml }) do
		api.nvim_create_autocmd("WinClosed", {
			pattern = tostring(p.win),
			once = true,
			callback = function()
				if not closed then
					vim.schedule(close)
				end
			end,
		})
		local function map(key, fn)
			vim.keymap.set("n", key, fn, { buffer = p.buf, silent = true, nowait = true })
		end
		map("q", close)
		map("<Esc>", close)
		map("<Tab>", function()
			api.nvim_set_current_win(p == menu and yaml.win or menu.win)
		end)
		map("i", submit)
		map("<C-s>", submit)
		map("e", direct)
		if p == menu then
			map("<CR>", function()
				edit()
			end)
			map("<Space>", function()
				edit()
			end)
			map("r", function()
				edit("restore")
			end)
			map("x", function()
				edit("unset")
			end)
		end
	end
	draw()
	api.nvim_win_set_cursor(menu.win, { 2, 0 })
	describe()
	api.nvim_create_autocmd("CursorMoved", { buffer = menu.buf, callback = describe })
end

return M

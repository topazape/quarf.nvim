local api = vim.api
local M = {}
local ns = api.nvim_create_namespace("quarf.cells")
local views = {}
local managed = {}

local function define(name, style)
	local current = api.nvim_get_hl(0, { name = name, link = true })
	-- Only replace definitions that are still ours or were cleared by the theme.
	if not vim.tbl_isempty(current) and not vim.deep_equal(current, managed[name]) then
		managed[name] = nil
		return
	end
	api.nvim_set_hl(0, name, style)
	managed[name] = api.nvim_get_hl(0, { name = name, link = true })
end

local function colors(name)
	return api.nvim_get_hl(0, { name = name, link = false, create = false })
end

local function cell_background(normal, info)
	if not normal.bg then
		return nil
	end
	if info.bg and info.bg ~= normal.bg then
		return info.bg
	end
	if not info.fg then
		return colors("NormalFloat").bg
	end
	-- Use a subtle tint when the theme has no dedicated information background.
	local bg = 0
	for _, unit in ipairs({ 65536, 256, 1 }) do
		local base = math.floor(normal.bg / unit) % 256
		local accent = math.floor(info.fg / unit) % 256
		bg = bg + math.floor(base + (accent - base) * 0.05 + 0.5) * unit
	end
	return bg
end

function M.highlights()
	local normal = colors("Normal")
	local border = colors("FloatBorder")
	local info = colors("DiagnosticInfo")
	define("QuarfCell", { bg = cell_background(normal, info), ctermbg = normal.ctermbg and info.ctermbg })
	define("QuarfBorder", { fg = border.fg, ctermfg = border.ctermfg, bold = true })
	define("QuarfIcon", { fg = info.fg, ctermfg = info.ctermfg, bold = true })
	define("QuarfLabel", { link = "Title" })
	define("QuarfHeading", { link = "Title" })
	define("QuarfOption", { link = "Comment" })
end

local function border_text(edge, width, style)
	local minimal = style == "minimal"
	local fill = minimal and " " or "─"
	local border = minimal and "QuarfCell" or "QuarfBorder"
	local chunks = {}
	if edge.icon then
		local prefix = fill .. " "
		local icon = edge.icon .. " "
		chunks = { { prefix, border }, { icon, minimal and { "QuarfCell", "QuarfIcon" } or "QuarfIcon" } }
		width = width - vim.fn.strdisplaywidth(prefix .. icon)
	end
	local label = edge.label and (" " .. edge.label .. " ")
	local tail = fill .. fill
	local size = label and vim.fn.strdisplaywidth(label) + vim.fn.strdisplaywidth(tail)
	local fits = size and size + 2 <= width
	table.insert(chunks, { string.rep(fill, math.max(0, width - (fits and size or 0))), border })
	if fits then
		table.insert(chunks, { label, minimal and { "QuarfCell", "QuarfLabel" } or "QuarfLabel" })
		table.insert(chunks, { tail, border })
	end
	return chunks
end

-- Paint each window independently. No conceal or insert-mode toggling.
api.nvim_set_decoration_provider(ns, {
	on_win = function(_, win, buf, top, bottom)
		local view = views[buf]
		if not view then
			return false
		end
		local width = api.nvim_win_get_width(win) - vim.fn.getwininfo(win)[1].textoff
		for row = top, math.min(bottom, api.nvim_buf_line_count(buf) - 1) do
			local edge = view.edges[row]
			if edge then
				api.nvim_buf_set_extmark(buf, ns, row, 0, {
					ephemeral = true,
					virt_text = border_text(edge, width, view.style),
					virt_text_win_col = 0,
					priority = 180,
				})
			elseif view.body[row] then
				api.nvim_buf_set_extmark(buf, ns, row, 0, {
					ephemeral = true,
					hl_group = "QuarfCell",
					end_row = row + 1,
					end_col = 0,
					hl_eol = true,
					hl_mode = "combine",
					priority = 30,
				})
			end
			local group = view.text[row]
			if group then
				api.nvim_buf_set_extmark(buf, ns, row, 0, {
					ephemeral = true,
					end_col = #view.doc.lines[row + 1],
					strict = false,
					hl_group = group,
					priority = group == "QuarfOption" and 150 or nil,
				})
			end
		end
		return false
	end,
})

function M.clear(buf)
	views[buf] = nil
end

function M.draw(buf, doc, style)
	style = style or "classic"
	if views[buf] and views[buf].doc == doc then
		views[buf].style = style
		return
	end
	local edges, body, text = {}, {}, {}
	local function block(first, last, icon, label)
		edges[first - 1] = { icon = icon, label = label }
		edges[last - 1] = {}
		for row = first + 1, last - 1 do
			body[row - 1] = true
		end
	end
	if doc.yaml_end then
		block(1, doc.yaml_end, "󰈙", "YAML")
	end
	for _, c in ipairs(doc.cells) do
		block(c.first, c.last, "󰟔", c.label)
		for row in pairs(c.options.rows) do
			text[row - 1] = "QuarfOption"
		end
	end
	for _, row in ipairs(doc.headings) do
		text[row - 1] = "QuarfHeading"
	end
	views[buf] = { style = style, edges = edges, body = body, text = text, doc = doc }
end
return M

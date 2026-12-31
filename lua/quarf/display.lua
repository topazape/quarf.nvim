local api = vim.api
local M = {}
local ns = api.nvim_create_namespace("quarf.cells")
local borders = {}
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

local function border_text(edge, width)
	local chunks = {}
	if edge.open then
		chunks = { { "─ ", "QuarfBorder" }, { "󰟔 R ", "QuarfIcon" } }
		width = width - vim.fn.strdisplaywidth("─ 󰟔 R ")
	end
	local label = edge.label and (" " .. edge.label .. " ")
	local size = label and vim.fn.strdisplaywidth(label) + 2
	local fits = size and size + 2 <= width
	table.insert(chunks, { string.rep("─", math.max(0, width - (fits and size or 0))), "QuarfBorder" })
	if fits then
		table.insert(chunks, { label, "QuarfLabel" })
		table.insert(chunks, { "──", "QuarfBorder" })
	end
	return chunks
end

-- Paint each window independently. No conceal or insert-mode toggling.
api.nvim_set_decoration_provider(ns, {
	on_win = function(_, win, buf, top, bottom)
		local rows = borders[buf]
		if not rows then
			return false
		end
		local width = api.nvim_win_get_width(win) - vim.fn.getwininfo(win)[1].textoff
		for row = top, math.min(bottom, api.nvim_buf_line_count(buf) - 1) do
			local edge = rows[row]
			if edge then
				api.nvim_buf_set_extmark(buf, ns, row, 0, {
					ephemeral = true,
					virt_text = border_text(edge, width),
					virt_text_win_col = 0,
					priority = 180,
				})
			end
		end
		return false
	end,
})

function M.clear(buf)
	borders[buf] = nil
	api.nvim_buf_clear_namespace(buf, ns, 0, -1)
end
function M.draw(buf, doc)
	M.clear(buf)
	local edges = {}
	borders[buf] = edges
	for _, c in ipairs(doc.cells) do
		edges[c.first - 1] = { open = true, label = c.label }
		edges[c.last - 1] = {}
		for row = c.first + 1, c.last - 1 do
			local line = doc.lines[row]
			api.nvim_buf_set_extmark(buf, ns, row - 1, 0, { line_hl_group = "QuarfCell", priority = 30 })
			if line:match("^%s*#|") then
				api.nvim_buf_set_extmark(
					buf,
					ns,
					row - 1,
					0,
					{ end_col = #line, hl_group = "QuarfOption", priority = 150 }
				)
			end
		end
	end
	for _, row in ipairs(doc.headings) do
		api.nvim_buf_set_extmark(buf, ns, row - 1, 0, { end_col = #doc.lines[row], hl_group = "QuarfHeading" })
	end
end
return M

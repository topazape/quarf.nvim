-- Controlled async conversions exercise changes between refresh and completion.
local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
local buf = api.nvim_get_current_buf()
local mathview = require("quarf.math")
local formula = require("quarf.formula")
local quarf = require("quarf")
local pending, created, moved, closed = {}, {}, {}, {}
formula.available = function()
	return true
end
formula.png = function(block, cb)
	table.insert(pending, { tex = block.source, kind = block.kind, cb = cb })
end
local prepared = {}
local fail_path
package.loaded.arf = {
	image = {
		available = formula.available,
		prepare = function(path, dpi)
			if path == fail_path then
				error("metadata cache unavailable")
			end
			prepared[path] = dpi
		end,
		new = function(_, _, path, cb)
			assert(prepared[path] == 144, "prepare the block at the Typst resolution before placement")
			table.insert(created, path)
			cb({ { { path } } })
			return path
		end,
		update = function(_, _, row)
			table.insert(moved, row)
		end,
		close = function(path)
			table.insert(closed, path)
		end,
	},
}
local function change(tex)
	api.nvim_buf_set_lines(buf, 1, 2, false, { tex })
end
local function refresh()
	mathview.refresh(buf, quarf.document(buf))
end
local function finish(tex, path)
	local job = table.remove(pending, 1)
	assert(job and job.tex == tex)
	job.cb(path)
end
api.nvim_buf_set_lines(buf, 0, -1, false, { "$$", "x", "$$", "text" })
local backend = package.loaded.arf.image
local prepare, notify = backend.prepare, vim.notify_once
local warning
backend.prepare = nil
vim.notify_once = function(message)
	warning = message
end
refresh()
backend.prepare, vim.notify_once = prepare, notify
assert(#pending == 0 and not warning, "skip unsupported previews silently")
refresh()
change("y")
finish("x", "late")
assert(#created == 0, "a response before the next refresh must still check changedtick")
assert(not prepared.late, "ignore stale images before preparing metadata")
refresh()
finish("y", "good")
refresh()
assert(#pending == 0, "skip unchanged formulas")
change("z")
refresh()
finish("z", nil)
assert(#closed == 0)
change("w")
refresh()
finish("w", "new")
assert(vim.deep_equal(created, { "good", "new" }) and vim.deep_equal(closed, { "good" }))
local ns = api.nvim_get_namespaces()["quarf.math"]
local mark = api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })[1]
assert(not mark[4].virt_text and mark[4].virt_lines[1][1][1] == "new")
api.nvim_buf_set_lines(buf, 0, 0, false, { "intro" })
refresh()
assert(#pending == 0 and moved[1] == 3)
mathview.clear(buf)
assert(closed[2] == "new")
quarf.setup({ delay = 15 })
quarf.attach(buf)
for _ = 1, 5 do
	api.nvim_exec_autocmds("BufWinEnter", { buffer = buf })
end
vim.wait(100)
assert(#pending == 1, "one delayed refresh per buffer")
vim.cmd.QuarfToggle()
finish("w", "after toggle")
assert(#created == 2)
api.nvim_buf_set_lines(buf, 0, -1, false, { "```{=typst}", "$ x $", "```" })
refresh()
assert(pending[1].kind == "typst")
finish("$ x $", "native")
change("$ (x $")
refresh()
finish("$ (x $", nil)
local stale = api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })[1]
assert(stale[4].virt_text and stale[4].virt_lines[1][1][1] == "native")
change("$ x $")
refresh()
assert(not api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })[1][4].virt_text)
change("$ y $")
api.nvim_buf_set_lines(buf, -1, -1, false, { "$$z$$" })
refresh()
fail_path = "replacement"
finish("$ y $", "replacement")
finish("z", "later")
stale = api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })[1]
assert(stale[4].virt_text and stale[4].virt_lines[1][1][1] == "native")
assert(created[#created] == "later" and closed[#closed] ~= "native")
fail_path = nil
refresh()
finish("$ y $", "replacement")
assert(created[#created] == "replacement" and closed[#closed] == "native" and #pending == 0)
assert(not api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })[1][4].virt_text)
mathview.clear(buf)
api.nvim_buf_set_lines(buf, 0, -1, false, { "intro", "$a$ and $b$", "end" })
api.nvim_win_set_cursor(0, { 2, 9 })
refresh()
assert(
	vim.wait(1000, function()
		return #pending == 1
	end),
	"missing inline preview on a later line"
)
finish("b", nil)
api.nvim_win_set_cursor(0, { 3, 0 })
mathview.moved(buf)
api.nvim_win_set_cursor(0, { 2, 1 })
mathview.moved(buf)
assert(vim.wait(1000, function()
	return #pending == 1
end))
local hovered, hover_buf
package.loaded.snacks = {
	image = {
		util = {
			dim = function()
				return { width = 96, height = 48 }
			end,
			pixels_to_cells = function()
				return { width = 8, height = 2 }
			end,
		},
		placement = {
			new = function(scratch, path)
				assert(prepared[path] == 144, "prepare the hover at the Typst resolution before placement")
				hover_buf = scratch
				hovered = path
				return { close = function() end }
			end,
		},
	},
}
finish("a", "hover")
assert(hovered == "hover")
local hover_win = vim.fn.bufwinid(hover_buf)
local function refresh_hover()
	refresh()
	assert(vim.wait(1000, function()
		return #pending == 1
	end))
end
api.nvim_buf_set_text(buf, 1, 1, 1, 2, { "c" })
fail_path = "new-hover"
refresh_hover()
finish("c", "new-hover")
assert(api.nvim_win_is_valid(hover_win) and hovered == "hover")
assert(api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })[1][4].virt_text)
fail_path = nil
refresh_hover()
finish("c", "new-hover")
assert(hovered == "new-hover" and not api.nvim_win_is_valid(hover_win))
assert(#api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}) == 0)
mathview.clear(buf)
print("math callback validation, reuse and cleanup OK")

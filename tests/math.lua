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
local cache = vim.fn.tempname()
vim.fn.mkdir(cache, "p")
local function convert(opts)
	return {
		tmpfile = function(_, suffix)
			return cache .. "/" .. opts.src .. "." .. suffix
		end,
	}
end
local function dim(path)
	assert(path ~= "new", "a cache hit must not read PNG dimensions")
	return { width = 96, height = 48 }
end
package.loaded.snacks = { image = { convert = { convert = convert }, util = { dim = dim } } }
package.loaded.arf = {
	image = {
		available = formula.available,
		new = function(_, _, path, cb)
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
refresh()
change("y")
finish("x", "late")
assert(#created == 0, "a response before the next refresh must still check changedtick")
assert(vim.fn.filereadable(cache .. "/late.png.info") == 0)
refresh()
finish("y", "good")
assert(vim.fn.readfile(cache .. "/good.png.info")[1] == "PNG 96x48 144x144")
refresh()
assert(#pending == 0, "skip unchanged formulas")
change("z")
refresh()
finish("z", nil)
assert(#closed == 0)
change("w")
refresh()
local cached = cache .. "/new.png.info"
vim.fn.writefile({ "PNG 80x40 144x144" }, cached)
finish("w", "new")
assert(vim.fn.readfile(cached)[1] == "PNG 80x40 144x144")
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
vim.fn.writefile({}, cache .. "/native.png.info")
finish("$ x $", "native")
assert(vim.fn.readfile(cache .. "/native.png.info")[1] == "PNG 96x48 144x144")
change("$ (x $")
refresh()
finish("$ (x $", nil)
local stale = api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })[1]
assert(stale[4].virt_text and stale[4].virt_lines[1][1][1] == "native")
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
finish("a", nil)
mathview.clear(buf)
vim.fn.delete(cache, "rf")
print("math callback validation, reuse and cleanup OK")

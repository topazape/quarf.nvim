vim.opt.rtp:prepend(vim.fn.getcwd())
local cell = require("quarf.cell")

local native = cell.parse({ "```{=typst}", "$", "  bar(x)", "$", "```" })
assert(not next(native.inline) and #native.cells == 0 and #native.blocks == 1)
assert(native.blocks[1].kind == "typst" and native.blocks[1].row == 5)
assert(native.blocks[1].source == "$\n  bar(x)\n$")
for _, body in ipairs({ "#let x = 1", '$ #read("file") $', "$ x $ $ y $", "$ $", "$ x", "text $ x $" }) do
	local parsed = cell.parse({ "```{=typst}", body, "```" })
	assert(#parsed.blocks == 0 and not next(parsed.inline))
end
assert(#cell.parse({ "```{=typst}", "$ x $" }).blocks == 0)
assert(#cell.parse({ "```typst", "$ x $", "```" }).blocks == 0)

local doc = cell.parse({
	"```{r}",
	"#| label: 'cell-001' # original",
	"",
	"  #| eval: false # skip in batch",
	"#| echo: true",
	"",
	"x <- 1",
	"#| label: cell-090",
	"#| eval: true",
	"",
	"```",
})
local c = doc.cells[1]
assert(c.label == "cell-001" and cell.next_label(doc, "cell-%03d") == "cell-002")
assert(c.eval == false and c.options.last == 5)
assert(c.options.rows[5] == "echo" and not c.options.rows[3] and not c.options.rows[8])
assert(c.code.first == 7 and c.code.last == 9)
-- Preserve the existing interactive range, including option comments.
assert(vim.deep_equal(cell.ranges(doc, 1, "current"), { { first = 2, last = 10 } }))
assert(#cell.ranges(doc, 1, "current", { 2, 6 }) == 0)
assert(#cell.ranges(doc, 1, "current", { 7, 7 }) == 1)
assert(#cell.ranges(doc, 1, "all") == 0)
assert(#cell.ranges(doc, 12, "above") == 0)
assert(#cell.ranges(doc, 1, "below") == 0)

local function parse(header, ...)
	return cell.parse({ "~~~" .. header, ..., "~~~" }).cells[1]
end
assert(not parse("{r, echo=FALSE}", "").label)
local legacy = parse("{R, eval=FALSE}", "x")
assert(not legacy.label and legacy.eval == false)
assert(parse("{r fit, echo=FALSE}", "x").label == "fit")
assert(parse('{r, fig.cap="a, eval=FALSE, b"}', "x").eval == nil)
local override = parse("{r fit, eval=FALSE}", "#| eval: true")
assert(override.eval == true and not override.code)
assert(parse("{r}", '#| eval: "false"').eval == nil)
assert(not parse("{r}", "").code)
assert(not cell.parse({ "```{r}", "```" }).cells[1].code)

local recovered = cell.parse({
	"$$",
	"broken",
	"```{r}",
	"x",
	"```",
	"$$",
	"y",
	"$$ {#eq-y}",
})
assert(#recovered.cells == 1 and #recovered.blocks == 1 and recovered.blocks[1].source == "y")
assert(#cell.parse({ "$$", "<!--", "```{r}", "x", "```", "-->" }).cells == 0)
assert(#cell.parse({ "$$", "~~~~md", "```{r}", "x", "```", "~~~~" }).cells == 0)
print("cell structure and math recovery OK")

local api = vim.api
local quarf = require("quarf")
quarf.setup({ math = false })
local buf = api.nvim_get_current_buf()
api.nvim_buf_set_lines(buf, 0, -1, false, doc.lines)
quarf.attach(buf)
local cached = quarf.document(buf)
-- Inspect the rendered cells, including the background beyond the text.
api.nvim_set_hl(0, "QuarfCell", { bg = 0x142536 })
api.nvim_set_hl(0, "QuarfOption", { fg = 0xFEDCBA })
vim.cmd("redraw!")
local attr = vim.fn.screenattr
local code, option = attr(7, 1), attr(2, 1)
assert(code ~= option and code == attr(7, 40) and code == attr(3, 1))
assert(option == attr(4, 3) and option == attr(5, 1))
assert(code == attr(8, 1) and code == attr(9, 1))
local function screen(row, width)
	local chars = {}
	for col = 1, width or 80 do
		table.insert(chars, vim.fn.screenstring(row, col))
	end
	return vim.trim(table.concat(chars))
end
assert(quarf.config.cell.style == "classic")
assert(screen(1):match("^─ 󰟔 ─.*cell%-001 ──$"))
assert(vim.fn.screenstring(1, 70) == "c")
assert(not pcall(quarf.setup, { cell = { style = "unknown" } }))
quarf.setup({ cell = { style = "minimal" } })
vim.cmd("redraw!")
assert(screen(1):match("^󰟔 +cell%-001$") and screen(11) == "")
assert(vim.fn.screenstring(1, 70) == "c" and vim.fn.screenstring(1, 78) == " ")
vim.cmd("12vsplit")
vim.cmd("redraw!")
assert(screen(1, 12) == "󰟔")
vim.cmd("close")
vim.cmd("redraw!")
assert(attr(1, 40) == code and attr(11, 40) == code)
assert(screen(7) == "x <- 1" and attr(7, 40) == code)
assert(vim.deep_equal(api.nvim_buf_get_lines(buf, 0, -1, false), doc.lines))
vim.cmd.QuarfToggle()
vim.cmd("redraw!")
assert(screen(1) == doc.lines[1] and attr(7, 40) ~= code)
vim.cmd.QuarfToggle()
quarf.setup({ cell = { style = "classic" } })
vim.cmd("redraw!")
assert(screen(1):match("^─ 󰟔 ─.*cell%-001 ──$"))
vim.cmd.QuarfToggle()
vim.cmd("redraw!")
assert(attr(7, 1) ~= code and attr(2, 1) ~= option)
vim.cmd.QuarfToggle()
local read = cell.read
cell.read = function()
	error("unexpected reparse of unchanged document")
end
local at = cell.at
cell.at = function()
	error("navigation should not search for the current cell")
end
vim.cmd.QuarfNextCell()
cell.at = at
cell.read = read
api.nvim_buf_set_lines(buf, 1, 2, false, { "#| label: updated" })
local updated = quarf.document(buf)
assert(updated ~= cached and updated.cells[1].label == "updated")
print("shared option highlighting and document cache OK")

local yaml = { "---", "title: Test", "...", "Body", "---" }
api.nvim_buf_set_lines(buf, 0, -1, false, yaml)
vim.cmd("doautocmd TextChanged")
vim.cmd("redraw!")
assert(screen(1):match("^─ 󰈙 ─.* YAML ──$") and screen(3) == string.rep("─", 80))
assert(screen(2) == yaml[2] and screen(5) == "---")
quarf.setup({ cell = { style = "minimal" } })
vim.cmd("redraw!")
assert(screen(1):match("^󰈙 +YAML$") and screen(3) == "")
assert(attr(2, 40) == code and attr(3, 40) == code and attr(4, 40) ~= code)
vim.cmd.QuarfToggle()
vim.cmd("redraw!")
assert(screen(1) == "---" and screen(3) == "..." and attr(2, 40) ~= code)
assert(vim.deep_equal(api.nvim_buf_get_lines(buf, 0, -1, false), yaml))
assert(cell.parse({ "---", "title: Test", "---" }).yaml_end == 3)
assert(not cell.parse({ "---", "title: Test" }).yaml_end)
print("YAML front matter decorations OK")

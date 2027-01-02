local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("runtime plugin/quarf.lua")
require("quarf").setup({ math = false })
vim.bo.filetype = "quarto"
local buf = api.nvim_get_current_buf()
local function lines()
	return api.nvim_buf_get_lines(0, 0, -1, false)
end
local function keys(s)
	api.nvim_feedkeys(vim.keycode(s), "xt", false)
end
local function field(key)
	for i, line in ipairs(lines()) do
		if line:match("^  (%S+)") == key then
			api.nvim_win_set_cursor(0, { i, 0 })
			return true
		end
	end
	return false
end
local function edit(key, value, custom)
	assert(field(key), key)
	vim.ui.input = function(_, cb)
		cb(value)
	end
	vim.ui.select = function(items, opts, cb)
		local choice = value
		if custom then
			choice = ""
		end
		assert(vim.tbl_contains(items, choice))
		assert(opts.format_item(choice))
		cb(choice)
	end
	keys("<CR>")
end
local function check(expected)
	assert(vim.deep_equal(lines(), expected), vim.inspect(lines()))
end
local warnings = {}
vim.notify = function(message, level)
	assert(level == vim.log.levels.WARN, message)
	table.insert(warnings, message)
end
api.nvim_buf_set_lines(buf, 0, -1, false, { "Intro", "Body" })
api.nvim_win_set_cursor(0, { 2, 0 })
vim.cmd.QuarfInsertYaml("html")
assert(not field("papersize"))
edit("title", 'A: "test" # 日本')
edit("lang", "false", true)
edit("theme", "cosmo")
edit("code-fold", false)
edit("fig-width", "6.5")
edit("fig-width", "-1")
assert(#warnings == 0)
edit("fig-width", "6.5")
edit("toc-depth", "3")
keys("x")
assert(field("echo"))
keys("<Space><Space>")
keys("<Tab>")
assert(vim.fn.getline(".") == "  echo: false")
local expected = {
	"---",
	[[title: "A: \"test\" # 日本"]],
	[[lang: "false"]],
	"format:",
	"  html:",
	'    theme: "cosmo"',
	"    code-fold: false",
	"    fig-width: 6.5",
	"execute:",
	"  echo: false",
	"---",
}
check(expected)
keys("i")
assert(api.nvim_get_current_buf() == buf and #api.nvim_list_wins() == 1)
vim.list_extend(expected, { "", "Intro", "Body" })
check(expected)
vim.cmd.QuarfInsertYaml("typst")
assert(#warnings == 1)
check(expected)

api.nvim_buf_set_lines(buf, 0, -1, false, { "" })
vim.o.columns = 64
vim.ui.select = function(items, opts, cb)
	assert(vim.deep_equal(items, { "html", "typst" }))
	assert(opts.format_item("typst"):find("PDF"))
	cb("typst")
end
vim.cmd.QuarfInsertYaml()
assert(not field("theme"))
edit("papersize", "a4")
edit("left", "2cm")
edit("top", "oops")
assert(#warnings == 1)
keys("x")
keys("i")
check({ "---", "format:", "  typst:", '    papersize: "a4"', "    margin:", '      left: "2cm"', "---", "" })

api.nvim_buf_set_lines(buf, 0, -1, false, { "", "Existing" })
vim.cmd.QuarfInsertYaml("html")
keys("q")
check({ "", "Existing" })
vim.cmd.QuarfInsertYaml("pdf")
keys("i")
check({ "---", [[format: "pdf"]], "---", "", "Existing" })
api.nvim_buf_set_lines(buf, 0, -1, false, { "", "Existing" })
vim.cmd.QuarfInsertYaml("html")
api.nvim_buf_set_lines(buf, 0, 1, false, { "---" })
keys("i")
assert(#warnings == 2)
check({ "---", "Existing" })
api.nvim_buf_set_lines(buf, 0, 1, false, { "" })
vim.cmd.QuarfInsertYaml("typst")
keys("i")
check({ "---", [[format: "typst"]], "---", "", "Existing" })
local quarf = require("quarf")
local defaults = {
	author = { name = "山田 太郎", affiliation = '研究所 "A"' },
	date = "today",
	execute = { echo = false },
	format = {
		html = { theme = "cosmo", ["code-fold"] = false },
		typst = { fontsize = "9pt", margin = { left = "2cm" }, ["fig-height"] = 4.5 },
	},
}
quarf.setup({ yaml = { defaults = defaults } })
api.nvim_buf_set_lines(buf, 0, -1, false, { "" })
vim.cmd.QuarfInsertYaml("typst")
assert(field("author") and vim.fn.getline("."):find("山田 太郎"))
assert(field("echo") and vim.fn.getline("."):find("false"))
keys("<Space>xr")
assert(field("affiliation"))
keys("x<Tab>")
check({
	"---",
	'author: "山田 太郎"',
	'date: "today"',
	"format:",
	"  typst:",
	'    fontsize: "9pt"',
	"    fig-height: 4.5",
	"    margin:",
	'      left: "2cm"',
	"execute:",
	"  echo: false",
	"---",
})
keys("<Tab>r")
assert(field("author"))
keys("x")
keys("r")
edit("author", "Another")
keys("q")
check({ "" })
vim.cmd.QuarfInsertYaml("html")
assert(field("theme"))
keys("xr")
edit("date", "2026-12-04", true)
keys("i")
check({
	"---",
	"author:",
	[[  - name: "山田 太郎"]],
	[[    affiliation: "研究所 \"A\""]],
	'date: "2026-12-04"',
	"format:",
	"  html:",
	'    theme: "cosmo"',
	"    code-fold: false",
	"execute:",
	"  echo: false",
	"---",
	"",
})
assert(defaults.date == "today" and quarf.config.yaml.defaults.date == "today")
local custom = {
	["fig-dpi"] = 400,
	["fig-width"] = 7,
	author = { { name = "A", orcid = "1234" }, { name = "B" } },
	knitr = { opts_chunk = { dev = "ragg_png" } },
	["my:key"] = { true, false, "false", vim.NIL },
	execute = { echo = true },
	format = {
		html = { ["fig-dpi"] = 150, theme = { light = "cosmo", dark = "darkly" }, execute = { echo = false } },
		typst = { monofont = "Berkeley Mono" },
	},
}
local function reset(value)
	api.nvim_buf_set_lines(buf, 0, -1, false, { "" })
	quarf.setup({ yaml = { defaults = value } })
end
reset({ date = "today", lang = "ja", ["date-format"] = "iso" })
vim.cmd.QuarfInsertYaml("typst")
assert(not field("editor"))
assert(field("lang") and vim.fn.getline("."):find("日本語"))
keys("x")
vim.cmd("doautocmd CursorMoved")
assert(api.nvim_win_get_config(0).footer[1][1]:find("project"))
assert(field("date"))
vim.ui.select = function(items, opts, cb)
	assert(vim.deep_equal(items, { "today", "now", "last-modified", "" }))
	assert(opts.format_item(""):find("YYYY-MM-DD", 1, true))
	cb("")
end
vim.ui.input = function(opts, cb)
	assert(opts.default == "" and opts.prompt:find("YYYY-MM-DD", 1, true))
	cb(nil)
end
keys("<CR>")
assert(vim.fn.getline("."):find("today"))
edit("date", "last-modified")
edit("date", "now")
edit("date", "2026-12-04", true)
assert(field("date-format"))
vim.ui.select = function(items, opts, cb)
	assert(opts.format_item("iso"):find("2026-12-04", 1, true))
	assert(opts.format_item("YYYY年M月D日"):find("2026年12月4日", 1, true))
	cb("YYYY年M月D日")
end
keys("<CR>i")
check({ "---", 'date: "2026-12-04"', 'date-format: "YYYY年M月D日"', 'format: "typst"', "---", "" })
reset({ editor = "visual" })
vim.cmd.QuarfInsertYaml("html")
assert(not field("editor"))
edit("lang", "ja")
edit("lang", "en-GB", true)
edit("date", "today")
edit("date-format", "YYYY/MM/DD", true)
assert(field("echo"))
keys("k")
vim.cmd("doautocmd CursorMoved")
assert(api.nvim_win_get_config(0).footer[1][1]:find("#|", 1, true))
keys("i")
check({
	"---",
	'date: "today"',
	'date-format: "YYYY/MM/DD"',
	'lang: "en-GB"',
	'editor: "visual"',
	'format: "html"',
	"---",
	"",
})
-- Identical keys in different scopes must edit and locate separate rows.
local model = require("quarf.yaml.model").new(custom, "html")
local echo = vim.tbl_filter(function(f)
	return f.key == "echo"
end, model.fields)
assert(#echo == 2)
local doc_lines, doc_row = model.preview(echo[1])
local _, format_row = model.preview(echo[2])
assert(doc_lines[doc_row] == "  echo: true" and doc_lines[format_row] == "      echo: false")
echo[2].value = nil
local removed = table.concat((model.preview()), "\n")
assert(removed:find("\n  echo: true") and not removed:find("\n    execute:"))
echo[2].value = echo[2].default
assert(vim.deep_equal(doc_lines, (model.preview())))
assert(custom.format.html.execute.echo == false)
reset(custom)
vim.cmd.QuarfInsertYaml("html")
assert(not field("author") and not field("theme"))
edit("title", "Title")
keys("i")
local output = table.concat(lines(), "\n")
for _, line in ipairs({
	'title: "Title"',
	'  - name: "A"',
	'    orcid: "1234"',
	'  - name: "B"',
	'    dev: "ragg_png"',
	'"my:key":',
	"  - null",
	"fig-dpi: 400",
	"    fig-dpi: 150",
	"      echo: false",
	"  echo: true",
	'      light: "cosmo"',
}) do
	assert(output:find(line, 1, true), line .. "\n" .. output)
end
assert(not output:find("typst"))
reset(custom)
vim.ui.select = function(items, _, cb)
	assert(items[1] == "")
	cb("")
end
vim.cmd.QuarfInsertYaml()
keys("i")
output = table.concat(lines(), "\n")
assert(output:find("typst:") and output:find("html:") and output:find("Berkeley Mono"))
reset({ format = { revealjs = { transition = "fade" } } })
assert(vim.deep_equal(vim.fn.getcompletion("QuarfInsertYaml rev", "cmdline"), { "revealjs" }))
vim.cmd.QuarfInsertYaml("revealjs")
keys("i")
check({ "---", "format:", "  revealjs:", '    transition: "fade"', "---", "" })
reset([[# keep comments
format: typst
custom: !expr 1 + 1]])
vim.cmd.QuarfInsertYaml()
keys("e")
api.nvim_buf_set_lines(0, 2, 3, false, { "format: docx" })
keys("<C-s>")
check({ "---", "# keep comments", "format: docx", "custom: !expr 1 + 1", "---", "" })
print("YAML wizard OK")

local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append(vim.fn.getcwd() .. "/../arf.nvim")
vim.cmd("runtime plugin/quarf.lua")
local formula = require("quarf.formula")
assert(formula.available())
local function render(block)
	local png, done
	formula.png(block, function(p)
		png, done = p, true
	end)
	assert(vim.wait(17000, function()
		return done
	end) and png, "PNG failed: " .. block.source)
	assert(vim.fn.readblob(png, 0, 4) == "\137PNG")
	return png
end
local doc = require("quarf.cell").parse({
	[[$\hat{\beta}=(X^\top X)^{-1} X^\top y$]],
	"$$",
	[[\hat{\beta}=(X^\top X)^{-1} X^\top y]],
	"$$",
	"```{=typst}",
	"$ bar(x) = 1/n sum_(i=1)^n x_i $",
	"```",
})
local png = render(doc.blocks[1])
assert(render(doc.blocks[1]) == png)
assert(render(doc.inline[1][1]) ~= png)
assert(render(doc.blocks[2]) ~= png)
print("math PNG OK")
local root = vim.fn.tempname()
vim.fn.mkdir(root, "p")
local path = root .. "/test file.qmd"
local has_knitr = vim.system({
	"Rscript",
	"--vanilla",
	"-e",
	[[quit(status=if (requireNamespace("knitr", quietly=TRUE) && requireNamespace("rmarkdown", quietly=TRUE)) 0 else 1)]],
})
	:wait().code == 0
local document = { "---", "title: Quarf", "format: html", "---", "", "Sample." }
if has_knitr then
	vim.list_extend(document, { "", "```{r}", "cat(12345 + 1)", "```" })
elseif vim.env.CI == "true" then
	error("q2 R cell execution requires knitr and rmarkdown in CI")
else
	print("SKIP q2 knitr execution (requires knitr and rmarkdown)")
end
vim.fn.writefile(document, path)
vim.cmd.edit(vim.fn.fnameescape(path))
vim.cmd("set ft=quarto")
local exit
vim.notify = function(msg)
	print(msg)
	if msg:find("exited") or msg:find("stopped") then
		exit = msg
	end
end
vim.cmd.QuarfRender()
assert(vim.wait(30000, function()
	return exit
end))
vim.cmd.QuarfLog()
print(table.concat(api.nvim_buf_get_lines(0, 0, 10, false), "\n"))
assert(exit:find("%(0%)") and vim.fn.filereadable(root .. "/test file.html") == 1)
if has_knitr then
	assert(table.concat(vim.fn.readfile(root .. "/test file.html")):find("12346"))
end
print("q2 OK")
vim.cmd.close()
exit = nil
vim.cmd("QuarfRender html")
assert(vim.wait(30000, function()
	return exit
end) and exit:find("%(0%)"))
local start = vim.fn.jobstart
vim.fn.jobstart = function(args, opts)
	assert(args[2] == "preview" and vim.uv.fs_realpath(args[3]) == vim.uv.fs_realpath(path))
	table.insert(args, "--no-browser")
	return start(args, opts)
end
exit = nil
vim.cmd.QuarfPreview()
vim.fn.jobstart = start
vim.cmd.QuarfLog()
local started = vim.wait(10000, function()
	return table.concat(api.nvim_buf_get_lines(0, 0, -1, false), ""):find("http://")
end)
if not started then
	print(vim.inspect(api.nvim_buf_get_lines(0, 0, -1, false)))
end
vim.cmd.close()
vim.cmd.QuarfStop()
assert(vim.wait(5000, function()
	return exit
end) and started, "preview failed")
print("preview/stop OK")
vim.cmd("cd " .. vim.fn.fnameescape(root))
api.nvim_buf_set_lines(0, 0, -1, false, { "```{r}", "a <- 21", "```", "text", "```{r}", "a * 2", "```" })
local results = require("arf.results")
local buf = api.nvim_get_current_buf()
require("arf").setup({ inline = { border = "rounded" } })
vim.cmd.QuarfRunAll()
local success = vim.wait(12000, function()
	local entries = results.entries(buf)
	return entries[2] and entries[2].result.text:find("42")
end)
local entries = results.entries(buf)
require("arf").stop()
assert(#entries == 2 and entries[1].border == "none" and entries[2].border == "none")
assert(require("arf").config.inline.border == "rounded")
assert(success, "arf failed")
print("arf OK")

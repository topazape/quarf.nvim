-- Check the preview against the actual q2 CLI, including project metadata.
local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("runtime plugin/quarf.lua")
local root = vim.fn.tempname()
vim.fn.mkdir(root, "p")
vim.fn.writefile({ "project:", "  type: default", "lang: ja" }, root .. "/_quarto.yml")
local file = root .. "/preview.qmd"
api.nvim_buf_set_name(0, file)
local buf = api.nvim_get_current_buf()
local quarf = require("quarf")
quarf.setup({
	math = false,
	yaml = {
		defaults = {
			["fig-dpi"] = 400,
			execute = { warning = false },
			format = {
				html = { ["fig-dpi"] = 150, execute = { echo = false } },
				typst = { monofont = "Berkeley Mono" },
			},
		},
	},
})
vim.bo.filetype = "quarto"
local function inspect(header, method)
	local result
	require("quarf.q2.lsp").inspect(buf, header, method, function(err, response)
		result = err or response
	end)
	assert(vim.wait(12000, function()
		return result ~= nil
	end))
	assert(type(result) == "table", result)
	return result
end
for _, format in ipairs({ "html", "typst" }) do
	api.nvim_buf_set_lines(buf, 0, -1, false, { "Body" })
	vim.cmd.QuarfInsertYaml(format)
	api.nvim_feedkeys(vim.keycode("<Tab>"), "xt", false)
	local lines = api.nvim_buf_get_lines(0, 0, -1, false)
	local metadata = inspect(lines, "documentMetadata")
	assert(metadata.format == format and metadata.value.lang == "ja", vim.inspect(metadata))
	assert(metadata.value["fig-dpi"] == (format == "html" and 150 or 400))
	assert(metadata.value.execute.warning == false)
	if format == "html" then
		assert(metadata.value.execute.echo == false)
		local preview = api.nvim_get_current_win()
		api.nvim_feedkeys("m", "xt", false)
		assert(vim.wait(12000, function()
			return api.nvim_get_current_win() ~= preview
		end))
		assert(table.concat(api.nvim_buf_get_lines(0, 0, -1, false)):find("150"))
		api.nvim_feedkeys("q", "xt", false)
		assert(api.nvim_get_current_win() == preview and #api.nvim_list_wins() == 3)
	end
	api.nvim_feedkeys("i", "xt", false)
	assert(api.nvim_get_current_buf() == buf)
	vim.fn.writefile(api.nvim_buf_get_lines(buf, 0, -1, false), file)
	local cli = vim.system({ "q2", "get-config", file, "--to", format }, { text = true }):wait()
	assert(cli.code == 0, cli.stderr)
	assert(vim.deep_equal(metadata.value, vim.json.decode(cli.stdout)), cli.stdout .. vim.inspect(metadata.value))
end
local invalid = inspect({ "---", "bad: [", "---" }, "documentProfile")
assert(#invalid.diagnostics > 0)
print("q2 preview metadata and diagnostics OK")

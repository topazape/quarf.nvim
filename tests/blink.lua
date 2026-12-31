-- Run with nvim --headless -u NONE -c 'luafile tests/blink.lua'
local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append(vim.fn.stdpath("data") .. "/lazy/blink.cmp")
local cmp = require("blink.cmp")
cmp.setup({
	completion = { documentation = { auto_show = true, auto_show_delay_ms = 50 } },
	fuzzy = { implementation = "lua" },
	sources = { default = { "buffer" } },
	keymap = {
		preset = "none",
		["<C-n>"] = { "select_next", "fallback" },
		["<C-p>"] = { "select_prev", "fallback" },
		["<C-f>"] = { "accept", "fallback" },
	},
})
vim.cmd("runtime plugin/quarf.lua")
api.nvim_buf_set_lines(0, 0, -1, false, { "```{r}", "#| label: cell-001", "", "", "```" })
vim.cmd("set ft=quarto")
api.nvim_win_set_cursor(0, { 3, 0 })
local function index(key)
	for i, item in ipairs(cmp.get_items()) do
		if item.source_id == "quarf" and item.label == key then
			return i
		end
	end
end
local function type_keys(s)
	api.nvim_feedkeys(vim.keycode(s), "m", false)
end
local second
local steps = {
	function()
		type_keys("i#| ")
	end,
	function()
		assert(cmp.is_visible() and index("echo") and not index("label"), "key menu")
		assert(cmp.is_documentation_visible(), "documentation")
		type_keys("fig-")
	end,
	function()
		assert(index("fig-align") and not index("echo"), "figure options")
		assert(cmp.accept({ index = index("fig-align") }))
	end,
	function()
		assert(api.nvim_get_current_line() == "#| fig-align: ", "insert key")
		assert(index("center") and cmp.accept({ index = index("center") }), "value menu")
	end,
	function()
		assert(api.nvim_get_current_line() == "#| fig-align: center", "insert value")
		type_keys("<Esc>ji#| echo: ")
	end,
	function()
		assert(index("false") and index("fenced"), "echo choices")
		assert(cmp.accept({ index = index("false") }))
	end,
	function()
		assert(api.nvim_get_current_line() == "#| echo: false")
		type_keys("<Esc>o#| e")
	end,
	function()
		assert(index("error") and index("eval") and not index("echo"), "remaining keys")
		second = cmp.get_items()[2].label
		type_keys("<C-n>")
	end,
	function()
		assert(cmp.get_selected_item_idx() == 2 and index("eval") and index("error"), "next stays in key menu")
		type_keys("<C-p>")
	end,
	function()
		assert(cmp.get_selected_item_idx() == 1 and index("eval") and index("error"), "previous stays in key menu")
		type_keys("<C-n>")
	end,
	function()
		assert(cmp.get_selected_item().label == second, "next selects the same key again")
		type_keys("<C-f>")
	end,
	function()
		assert(api.nvim_get_current_line() == "#| " .. second .. ": ", "accept key")
		assert(index("true") and index("false") and not index("eval"), "values after confirmation")
	end,
}
local function step(i)
	if not steps[i] then
		print("blink.cmp OK")
		vim.cmd("qa!")
		return
	end
	local ok, err = pcall(steps[i])
	if not ok then
		print(i, err, api.nvim_get_current_line(), #cmp.get_items())
		vim.cmd("cquit")
	end
	vim.defer_fn(function()
		step(i + 1)
	end, 200)
end
vim.defer_fn(function()
	step(1)
end, 100)
vim.defer_fn(function()
	vim.cmd("cquit")
end, 5000)

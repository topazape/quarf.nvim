if vim.g.loaded_quarf then
	return
end
vim.g.loaded_quarf = true
local api = vim.api
local group = api.nvim_create_augroup("quarf", { clear = true })
api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = "quarto",
	callback = function(ev)
		require("quarf").attach(ev.buf)
	end,
})
api.nvim_create_autocmd("ColorScheme", {
	group = group,
	callback = function()
		require("quarf.display").highlights()
	end,
})
for _, buf in ipairs(api.nvim_list_bufs()) do
	if api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "quarto" then
		require("quarf").attach(buf)
	end
end

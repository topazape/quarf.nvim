-- A private LSP session lets q2 inspect the proposed front matter at the
-- real document URI without changing the user's buffer or attached clients.
local M = {}

function M.inspect(buf, lines, method, callback)
	local cmd = require("quarf").config.cmd
	if vim.fn.executable(cmd) == 0 then
		return callback("Cannot find " .. cmd)
	end
	local path = vim.api.nvim_buf_get_name(buf)
	if path == "" then
		path = vim.fs.joinpath(vim.fn.getcwd(), "untitled.qmd")
	end
	local uri = vim.uri_from_fname(path)
	local body = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	local text = table.concat(lines, "\n") .. (body[1] == "" and "\n" or "\n\n") .. table.concat(body, "\n")
	local client, timer, done
	local function finish(err, result)
		if done then
			return
		end
		done = true
		if timer and not timer:is_closing() then
			timer:close()
		end
		if client and not client.is_closing() then
			client.terminate()
		end
		callback(err, result)
	end
	local ok, rpc = pcall(vim.lsp.rpc.start, { cmd, "lsp" }, {
		on_exit = vim.schedule_wrap(function()
			finish("q2 lsp exited before responding")
		end),
	})
	if not ok then
		return finish(tostring(rpc))
	end
	client = rpc
	timer = vim.defer_fn(function()
		finish("q2 lsp timed out")
	end, 10000)
	client.request("initialize", {
		processId = vim.fn.getpid(),
		rootUri = vim.uri_from_fname(vim.fs.dirname(path)),
		capabilities = vim.empty_dict(),
		initializationOptions = { sweep = false },
	}, function(err, response)
		if done then
			return
		end
		if err then
			return finish(err.message)
		end
		local version = vim.tbl_get(response, "capabilities", "experimental", "quarto", method)
		if version ~= 1 then
			return finish("Unsupported q2 lsp method: " .. method)
		end
		client.notify("initialized", vim.empty_dict())
		client.notify("textDocument/didOpen", {
			textDocument = { uri = uri, languageId = "quarto", version = 1, text = text },
		})
		client.request("quarto/" .. method, { textDocument = { uri = uri } }, function(problem, result)
			if problem then
				return finish(problem.message)
			end
			if not result or result.version ~= 1 then
				return finish("q2 did not read the preview")
			end
			finish(nil, result)
		end)
	end)
	return function()
		finish("Cancelled")
	end
end

return M

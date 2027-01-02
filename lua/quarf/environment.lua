local M = {}

-- Only q2 inherits this environment. rv may return a project-relative path.
local function library(root, result)
	local lib = vim.trim(result.stdout or "")
	if result.code ~= 0 or lib == "" then
		return nil, "rv library failed: " .. vim.trim(result.stderr or "")
	end
	if vim.fn.isabsolutepath(lib) == 0 then
		lib = vim.fs.joinpath(root, lib)
	end
	if vim.fn.isdirectory(lib) == 0 then
		return nil, "Missing rv library at " .. lib
	end
	local inherited = vim.env.R_LIBS
	if inherited and inherited ~= "" then
		lib = lib .. (vim.fn.has("win32") == 1 and ";" or ":") .. inherited
	end
	return { R_LIBS = lib }
end

function M.resolve(dir, callback)
	local root = vim.fs.root(dir, "rproject.toml")
	if not root then
		return callback()
	end
	local rv = vim.fn.exepath("rv")
	if rv == "" then
		return callback(nil, "Found rproject.toml but rv is not on PATH")
	end
	local ok, process = pcall(
		vim.system,
		{ rv, "library" },
		{ cwd = root, text = true, timeout = 2000 },
		vim.schedule_wrap(function(result)
			callback(library(root, result))
		end)
	)
	if not ok then
		return callback(nil, "Cannot start rv: " .. tostring(process))
	end
	return process
end

return M

local M = { PPI = 144 }
local cache = {}
local pending = {}

function M.available()
	return vim.fn.executable("typst") == 1
end

local function equation(block)
	if block.kind == "typst" then
		return block.source
	end
	local fn = block.kind == "inline" and "mi" or "mitex"
	-- Pass LaTeX as a quoted string, including any quotes and line breaks.
	return '#import "@preview/mitex:0.2.8": mi, mitex\n#' .. fn .. "(" .. vim.json.encode(block.source) .. ")"
end

function M.png(block, callback)
	local color = vim.o.background == "dark" and "white" or "black"
	local key = color .. ":" .. block.kind .. ":" .. block.source
	if cache[key] then
		return vim.schedule(function()
			callback(cache[key])
		end)
	end
	if pending[key] then
		table.insert(pending[key], callback)
		return
	end
	pending[key] = { callback }
	local function finish(file)
		cache[key] = file
		local callbacks = pending[key]
		pending[key] = nil
		for _, cb in ipairs(callbacks) do
			cb(file)
		end
	end
	local file = vim.fn.tempname() .. ".png"
	local source = "#set page(width:auto,height:auto,margin:4pt,fill:none)\n#set text(size:14pt,fill:"
		.. color
		.. ")\n"
		.. equation(block)
	vim.system(
		{ "typst", "compile", "--format", "png", "--ppi", tostring(M.PPI), "-", file },
		{ cwd = vim.fs.dirname(file), stdin = source, timeout = 15000 },
		vim.schedule_wrap(function(result)
			finish(result.code == 0 and file or nil)
		end)
	)
end
return M

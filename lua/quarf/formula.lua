local M = {}
local cache = {}
local pending = {}
local function pandoc()
	local configured = require("quarf").config.pandoc
	if configured then
		return configured
	end
	if vim.fn.executable("pandoc") == 1 then
		return "pandoc"
	end
	local arch = vim.uv.os_uname().machine == "arm64" and "aarch64" or "x86_64"
	return "/Applications/Positron.app/Contents/Resources/app/quarto/bin/tools/" .. arch .. "/pandoc"
end

function M.available()
	return vim.fn.executable(pandoc()) == 1 and vim.fn.executable("typst") == 1
end

-- Pass only a single math node. Never interpret document Markdown as Typst.
function M.png(tex, callback)
	local color = vim.o.background == "dark" and "white" or "black"
	local key = color .. ":" .. tex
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
	local input = vim.json.encode({
		["pandoc-api-version"] = { 1, 23, 1 },
		meta = vim.empty_dict(),
		blocks = { { t = "Para", c = { { t = "Math", c = { { t = "DisplayMath" }, tex } } } } },
	})
	local function compile(result)
		if result.code ~= 0 or result.stderr ~= "" or not vim.trim(result.stdout):match("^%$.*%$$") then
			return finish()
		end
		local file = vim.fn.tempname() .. ".png"
		local source = "#set page(width:auto,height:auto,margin:4pt,fill:none)\n#set text(size:14pt,fill:"
			.. color
			.. ")\n"
			.. result.stdout
		local dir = vim.fs.dirname(file)
		vim.system(
			{ "typst", "compile", "--format", "png", "--ppi", "144", "-", file },
			{ cwd = dir, stdin = source, timeout = 8000 },
			vim.schedule_wrap(function(r)
				if r.code == 0 then
					finish(file)
				else
					finish()
				end
			end)
		)
	end
	vim.system(
		{ pandoc(), "--sandbox", "-f", "json", "-t", "typst" },
		{ stdin = input, timeout = 5000 },
		vim.schedule_wrap(compile)
	)
end
return M

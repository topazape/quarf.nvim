-- nvim -n --headless -u NONE -i NONE -l tests/benchmark.lua
local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
local cell = require("quarf.cell")
local display = require("quarf.display")
local mathview = require("quarf.math")
local buf = api.nvim_get_current_buf()
-- Model warm, asynchronous PNG cache hits. Keep real buffer and extmark costs.
local calls = 0
local info = vim.fn.tempname()
vim.fn.writefile({ "PNG 96x48 144x144" }, info)
local function tmpfile()
	return info
end
local function convert()
	return { tmpfile = tmpfile }
end
package.loaded.snacks = { image = { convert = { convert = convert } } }
local images = {
	available = function()
		return true
	end,
	new = function(_, _, _, cb)
		cb({ { { "image" } } })
		return { close = function() end }
	end,
	update = function() end,
	close = function() end,
}
package.loaded["arf.snacks"] = images
package.loaded.arf = { image = images }
local formula = require("quarf.formula")
formula.available = images.available
formula.png = function(block, cb)
	calls = calls + 1
	vim.schedule(function()
		cb(block.source)
	end)
end
local function measure(fn)
	local start = vim.uv.hrtime()
	fn()
	return (vim.uv.hrtime() - start) / 1e6
end
local function median(samples)
	table.sort(samples)
	return samples[math.ceil(#samples / 2)]
end
for _, count in ipairs({ 100, 500, 1000 }) do
	local lines = {}
	for i = 1, count do
		vim.list_extend(lines, {
			"# Section " .. i,
			"Text $x$",
			"```{r}",
			"#| label: cell-" .. i,
			"#| echo: false",
			"x <- 1",
			"print(x)",
			"```",
			"$$x^2$$",
			"",
		})
	end
	api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	local parse, draw, refresh, reuse, hover = {}, {}, {}, {}, {}
	api.nvim_win_set_cursor(0, { #lines, 0 })
	for i = 1, 19 do
		api.nvim_buf_set_lines(buf, 5, 6, false, { "x <- " .. i })
		local doc
		local p = measure(function()
			doc = cell.read(buf)
		end)
		local d = measure(function()
			display.draw(buf, doc)
			vim.cmd("redraw!")
		end)
		calls = 0
		local m = measure(function()
			mathview.refresh(buf, doc)
			-- Flush scheduled cache callbacks before the next edit.
			local drained = false
			local function sentinel()
				local n = calls
				vim.schedule(function()
					if calls == n then
						drained = true
					else
						sentinel()
					end
				end)
			end
			sentinel()
			assert(vim.wait(5000, function()
				return drained
			end))
		end)
		if i > 4 then
			table.insert(parse, p)
			table.insert(draw, d)
			table.insert(refresh, m)
			table.insert(reuse, measure(function()
				display.draw(buf, doc)
			end) * 1000)
			-- Cursor below all inline equations. Measure 1000 lookups in ms (= µs per lookup).
			table.insert(
				hover,
				measure(function()
					for _ = 1, 1000 do
						mathview.moved(buf)
					end
				end)
			)
		end
	end
	print(
		("%d lines: parse %.2f ms, draw+redraw %.2f ms, warm math %.2f ms, PNG requests %d"):format(
			#lines,
			median(parse),
			median(draw),
			median(refresh),
			calls
		)
	)
	print(("unchanged draw %.2f µs, cursor move %.2f µs"):format(median(reuse), median(hover)))
	mathview.clear(buf)
end
vim.fn.delete(info)

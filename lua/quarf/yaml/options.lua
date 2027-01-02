-- Keep the display order and YAML nesting together. A table of choices
-- contains typed values so false is distinct from an omitted option.
local M = {}

-- The empty choice opens free input. These are suggestions, not a schema.
local date = {
	clear_preset = true,
	items = { "today", "now", "last-modified", "" },
	labels = {
		today = "today          Date at render time",
		now = "now            Date and time at render",
		["last-modified"] = "last-modified  File modification time",
		[""] = "Fixed date     YYYY-MM-DD",
	},
	prompt = "Date (YYYY-MM-DD, e.g. 2026-12-04)",
}
local date_format = {
	items = { "iso", "YYYY年M月D日", "short", "medium", "long", "full", "" },
	labels = {
		iso = "iso (YYYY-MM-DD)  2026-12-04",
		["YYYY年M月D日"] = "YYYY年M月D日      2026年12月4日",
		short = "short             12/4/26",
		medium = "medium            Dec 4, 2026",
		long = "long              December 4, 2026",
		full = "full              Friday, December 4, 2026",
		[""] = "Custom format…",
	},
	prompt = "Date format (e.g. YYYY/MM/DD)",
}
local language = {
	show_label = true,
	items = { "ja", "en", "zh", "ko", "fr", "de", "es", "pt", "" },
	labels = {
		ja = "ja  日本語",
		en = "en  English",
		zh = "zh  中文",
		ko = "ko  한국어",
		fr = "fr  Français",
		de = "de  Deutsch",
		es = "es  Español",
		pt = "pt  Português",
		[""] = "Other language tag…",
	},
	prompt = "Language tag (e.g. en-GB)",
}

-- Each group describes a set of editing shortcuts, not a validation schema.
function M.each(format, group)
	local document = group("Document")
	document("title", "text", "Document title")
	document("subtitle", "text", "Text below the title")
	document("author", "text", "Author name")
	document("affiliation", "text", "Organization of the author")
	document("date", date, "Dynamic date or fixed YYYY-MM-DD")
	document("date-format", date_format, "How the date appears in output")
	document("lang", language, "Unset: inherit project or use en")

	local appearance = group("Appearance", "format")
	appearance("toc", "bool", "Include a table of contents")
	appearance("toc-depth", "number", "Heading levels in the contents")
	appearance("number-sections", "bool", "Number section headings")
	if format == "html" then
		appearance(
			"theme",
			{ "cosmo", "flatly", "darkly", "litera", "lux", "minty", "simplex", "solar", "united", "yeti" },
			"Page colors and typography"
		)
		appearance("toc-location", { "left", "right", "body" }, "Position of the contents")
		appearance("embed-resources", "bool", "Bundle assets into one HTML file")
		local code = group("Code", "format")
		code("code-fold", { true, false, "show" }, "Fold code; show starts expanded")
		code("code-summary", "text", "Label for folded code")
		code("code-copy", "bool", "Show a copy button for code")
		code("code-line-numbers", "bool", "Number lines of code")
		code("code-overflow", { "scroll", "wrap" }, "How to display long lines")
	elseif format == "typst" then
		appearance("toc-indent", "text", "Contents indent, e.g. 1.5em")
		appearance("section-numbering", "text", "Numbering pattern, e.g. 1.a.1")
		appearance("lof", "bool", "Include a list of figures")
		appearance("lot", "bool", "Include a list of tables")
		local page = group("Page", "format")
		page("papersize", { "a4", "a5", "us-letter", "us-legal" }, "Paper size for the PDF")
		page("mainfont", "text", "Installed font family for text")
		page("fontsize", "text", "Base font size, e.g. 11pt")
		page("keep-typ", "bool", "Keep the generated .typ file")
		local margin = group("Page margins", "margin")
		for _, side in ipairs({ "top", "bottom", "left", "right" }) do
			margin(side, "text", "Page margin, e.g. 2cm or 1in")
		end
	end

	local execute = group("Execution defaults", "execute", "Cell #| options override defaults")
	execute("echo", "bool", "Show source code in the output")
	execute("eval", "bool", "Run code during rendering")
	execute("warning", "bool", "Show warnings in the output")
	execute("error", "bool", "Continue rendering after errors")
	execute("cache", "bool", "Reuse cached computation results")
	execute("freeze", { true, false, "auto" }, "Reuse output in project builds")

	local figure = group("Figures", "format")
	figure("fig-width", "number", "Figure width in inches")
	figure("fig-height", "number", "Figure height in inches")
	figure("fig-format", { "png", "svg", "pdf", "jpeg" }, "File format for generated plots")
	figure("fig-dpi", "number", "Plot resolution in dots per inch")
	if format == "html" then
		figure("fig-align", { "left", "center", "right" }, "Horizontal figure alignment")
	end
end

return M

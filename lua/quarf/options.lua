-- Common Quarto and knitr cell options. Examples are YAML, not R expressions.
-- https://quarto.org/docs/reference/cells/cells-knitr.html
local boolean = { "true", "false" }
local align = { "left", "center", "right" }
local options = {}
local function add(key, description, example, values)
	options[key] = { description = description, example = example, values = values }
end

add("label", "Name this cell. Use a unique fig- or tbl- label for cross-references.", "fig-growth")
add("eval", "Run this code during rendering. Set false to show an example without running it.", "false", boolean)
add("echo", "Show the source code. Use fenced to show the cell delimiters too.", "false", { "true", "false", "fenced" })
add("output", "Show results. Use asis when the code writes Markdown directly.", "asis", { "true", "false", "asis" })
add("include", "Include code and results in the document. A hidden setup cell can still run.", "false", boolean)
add("warning", "Show warnings from this cell.", "false", boolean)
add("message", "Show R messages such as package startup notices.", "false", boolean)
add("error", "Let rendering continue and show errors from this cell.", "true", boolean)
add(
	"results",
	"Choose how knitr handles text output. Use hold to collect it at the end.",
	"hold",
	{ "markup", "asis", "hold", "hide" }
)
add("collapse", "Combine source and text output in a single block.", "true", boolean)
add("comment", "Set the prefix knitr adds to lines of text output.", '"#>"')
add("prompt", "Show R console prompts before code.", "true", boolean)
add("tidy", "Reformat R source before displaying it.", "true", boolean)
add("code-fold", "Make HTML code collapsible. Use show to start expanded.", "true", { "true", "false", "show" })
add("code-summary", "Set the text on the HTML code disclosure button.", '"Show analysis"')
add("code-overflow", "Wrap long code lines or scroll horizontally.", "wrap", { "scroll", "wrap" })
add("code-line-numbers", "Display line numbers beside the source.", "true", boolean)
add("lst-label", "Give the code listing a cross-reference identifier.", "lst-model")
add("lst-cap", "Add a caption to the code listing.", '"Fit the model"')
add("classes", "Attach CSS classes to the cell container.", "[analysis, compact]")
add("class-source", "Add a CSS class to the source block.", "example")
add("class-output", "Add a CSS class to the text output.", "summary")

add("fig-cap", "Caption the figure. Pair with a fig- label to reference it.", '"Growth by year"')
add("fig-alt", "Describe the plot for readers who cannot see it.", '"Growth rises from 2% to 6%."')
add("fig-subcap", "Caption each plot in a group, in order.", '["Observed", "Predicted"]')
add("fig-width", "Set the drawing width in inches.", "7")
add("fig-height", "Set the drawing height in inches.", "4")
add("fig-asp", "Calculate plot height as a fraction of its width.", "0.6")
add("fig-dpi", "Set the resolution of raster plots in dots per inch.", "300")
add("fig-format", "Choose the graphics format for generated plots.", "png", { "png", "svg", "pdf", "jpeg" })
add("fig-align", "Align the figure horizontally.", "center", align)
add("fig-link", "Make the figure link to a URL.", '"https://example.org/"')
add("fig-pos", "Suggest a LaTeX float position for PDF output.", '"htbp"')
add("fig-keep", "Choose which generated plots knitr keeps.", "last", { "high", "all", "first", "last", "none" })
add(
	"fig-show",
	"Choose when to display plots. Use hold to group plots after the code.",
	"hold",
	{ "asis", "hold", "hide", "animate" }
)
add("out-width", "Set the displayed width without changing the plot device.", '"80%"')
add("out-height", "Set the displayed height of a plot.", '"4in"')
add("tbl-cap", "Caption the table. Use a tbl- label for cross-references.", '"Model estimates"')
add("tbl-subcap", "Caption each table in a group.", '["Training", "Validation"]')
add("tbl-colwidths", "Assign relative widths to table columns.", "[60, 40]")
add("layout-ncol", "Arrange cell outputs in this many columns.", "2")
add("layout-nrow", "Arrange cell outputs in this many rows.", "2")
add("layout", "Specify relative widths for each row of output panels.", "[[1, 1], [2]]")
add("layout-align", "Align content horizontally within a panel.", "center", align)
add("layout-valign", "Align panels of different heights vertically.", "top", { "top", "center", "bottom" })
add("column", "Place output in a page region, such as the margin.", "margin", { "body", "page", "screen", "margin" })
add("fig-cap-location", "Choose where to show the figure caption.", "bottom", { "top", "bottom", "margin" })
add("tbl-cap-location", "Choose where to show the table caption.", "top", { "top", "bottom", "margin" })

add("cache", "Reuse saved computations when rendering unchanged code.", "true", boolean)
add("cache-vars", "List the R objects to save in the cell cache.", "[model, predictions]")
add("cache-rebuild", "Recompute this cell even when cached results exist.", "true", boolean)
add("cache-lazy", "Load cached objects only when accessed.", "true", boolean)
add("dependson", "List cell labels whose changes invalidate this cache.", "[load-data, clean-data]")
add("autodep", "Ask knitr to detect dependencies between cached cells.", "true", boolean)
add("child", "Render a child document at this point.", '"sections/model.qmd"')
return options

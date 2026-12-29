# library_tools_ellmer.R: the lookups of library_tools.R as ellmer tools. Each tool is a thin wrapper:
#   it calls its function and hands back an ellmer::ContentToolResult whose value is what the model
#   reads and whose display (shinychat::tool_result_display) is what a user may see: a row that opens
#   to the reference, with the text unless the source is a book. Every tool is marked read only.
#   Tool titles are in the present tense, result titles in the past tense.
# lib_tools(lib) returns the list; register it with chat$register_tools(), or serve it to Claude Code with
#   ragnar::mcp_serve_store(lib$store, extra_tools = lib_tools(lib)) or mcptools::mcp_server(tools = lib_tools(lib)).
# Function definitions only. Needs library_tools.R sourced, and ellmer and shinychat installed.

lib_content <- function(r) ellmer::ContentToolResult(
  value = r$value,
  extra = list(display = shinychat::tool_result_display(title = r$title, label = if (nzchar(r$label)) r$label, value_preview = r$preview,
                                                        markdown = r$card, show_request = FALSE)))

lib_tool <- function(fun, name, title, description, arguments = list()) ellmer::tool(
  fun, name = name, description = description, arguments = arguments,
  annotations = ellmer::tool_annotations(title = title, read_only_hint = TRUE, open_world_hint = FALSE))

lib_tools <- function(lib) {
  ids = "An id as the results give it in square brackets: D012 (a document), D012.s0003 (a section), D012.p0007 (a passage), D012.f002 (a formula) or D012.c004 (a code example)."
  list(
    lib_tool(function(query, kind = "passages", k = 5L) lib_content(lib_search(lib, query, kind, k)), "library_search", "Searching the library",
             paste("Search the survey methods library by words. kind \"passages\" returns whole sections of documents; \"formulas\" returns named formulas",
                   "with their symbols; \"code\" returns R code examples. Results carry ids in square brackets that the other tools take.",
                   "Several searches can be asked for in one turn."),
             list(query = ellmer::type_string("What to look for: the terms a passage on it would use, at most 300 characters."),
                  kind = ellmer::type_enum(c("passages", "formulas", "code"), "What to search. Default \"passages\".", required = FALSE),
                  k = ellmer::type_integer("How many results, 1 to 10. Default 5.", required = FALSE))),
    lib_tool(function(id) lib_content(lib_read(lib, id)), "library_read", "Reading a result",
             "Read one result in full by its id: a section, a passage, a formula, a code example, or a document's outline.",
             list(id = ellmer::type_string(ids))),
    lib_tool(function(id, before = 1L, after = 1L) lib_content(lib_around(lib, id, before, after)), "library_around", "Reading around a result",
             "Read the passages just before and after a passage, a section, a formula or a code example, in document order.",
             list(id = ellmer::type_string(ids), before = ellmer::type_integer("Passages before, 0 to 5. Default 1.", required = FALSE),
                  after = ellmer::type_integer("Passages after, 0 to 5. Default 1.", required = FALSE))),
    lib_tool(function(id) lib_content(lib_section(lib, id)), "library_section", "Reading a section",
             "Zoom out: the whole section that holds a passage, formula or code example; or, for a document id, the document's outline with the id of every section.",
             list(id = ellmer::type_string(ids))),
    lib_tool(function() lib_content(lib_topics(lib)), "library_topics", "Listing the library's topics",
             "List the topics the library is organised by, each with a definition and its other names. Useful for choosing search terms."),
    lib_tool(function(formula) lib_content(lib_formula(lib, formula)), "library_formula", "Looking up a formula",
             "Every place a formula appears, with its symbols and conditions. Takes a formula id (D012.f002) or a name or part of a name.",
             list(formula = ellmer::type_string("A formula id, or the formula's name or part of it."))),
    lib_tool(function(fn, k = 5L) lib_content(lib_examples(lib, fn, k)), "library_examples", "Finding R examples",
             "R code from the library that uses a given function, shortest first.",
             list(fn = ellmer::type_string("The name of one R function, with or without its package: svydesign, survey::svydesign."),
                  k = ellmer::type_integer("How many examples, 1 to 10. Default 5.", required = FALSE))))
}

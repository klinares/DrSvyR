# Run from inside store/, after build/library_store.R slice:  Rscript --no-init-file tests/test_library_app.R
# The chat page's wiring, with no model: an ellmer client with the library's tools, pointed at
#   library_app/replay.R, which sends back replies written by hand (library_app/recorded/). What is
#   tested is that tool calls reach the lookups, their results go back, and each carries a display for
#   the user. How well a model searches is not tested here. No key, no network beyond 127.0.0.1.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
walk(c("R/library_tools.R", "R/library_tools_ellmer.R"), source)
ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)

PORT <- httpuv::randomPort()
bg <- callr::r_bg(function(script, port) { source("library_app/replay.R"); replay_serve(script, port) },
                  args = list(script = "library_app/recorded/allocation.json", port = PORT), libpath = .libPaths())
on.exit(bg$kill(), add = TRUE)
Sys.sleep(2)
check(bg$is_alive(), "the replay server runs on 127.0.0.1")

lib <- lib_open("library/slice")
client <- ellmer::chat_openai_compatible(base_url = sprintf("http://127.0.0.1:%d", PORT), model = "replay", credentials = function() "none", echo = "none")
client$register_tools(lib_tools(lib))
answer <- client$chat("How do I allocate a stratified sample?")
turns <- client$get_turns()
contents <- unlist(map(turns, function(t) t@contents))
req <- keep(contents, function(x) S7::S7_inherits(x, ellmer::ContentToolRequest))
res <- keep(contents, function(x) S7::S7_inherits(x, ellmer::ContentToolResult))
check(identical(map_chr(req, function(x) x@name), c("library_search", "library_search", "library_section", "library_formula")),
      "the four lookups asked for were made, two per turn")
check(length(res) == 4L && all(map_lgl(res, function(x) is.null(x@error))), "each lookup returned a result with no error")
check(all(map_lgl(res, function(x) str_detect(x@value, fixed(sprintf(LIB_BEGIN, lib$token))))), "every result went back to the model between the markers")
check(all(map_lgl(res, function(x) inherits(x@extra$display, "shinychat_tool_result_display") && str_detect(x@extra$display$title, "^(Searched|Read|Looked)"))),
      "every result carries a display for the user, with a past-tense title")
book <- keep(res, function(x) str_detect(x@extra$display$markdown %||% "", "Reference only"))
check(length(book) >= 1L, "a result from the book shows the reference only in its display (", length(book), ")")
check(str_detect(answer, fixed("[D321.s0005]")) && length(turns) == 6L, "the scripted answer came back after two rounds of lookups (6 turns)")
lib_close(lib)

# the page itself loads and names no course or school
app_src <- readLines("library_app/app.R", warn = FALSE)
check(!any(str_detect(c(app_src, readLines("skills/survey-library-search/SKILL.md", warn = FALSE)), LIB_SCHOOL_RX)), "neither the page nor the skill file names a course or a school")
message("All checks passed.")

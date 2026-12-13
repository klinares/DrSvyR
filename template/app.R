# TOOLNAME -- Shiny app, one of the apps in the DrSvyR repository.
#   Run:     shiny::runApp("TOOLNAME")
#   Publish: rsconnect::deployApp("TOOLNAME", appName = "TOOLNAME")
#
# Started from template/. A plain Shiny app directory, not a package. Three
#   pages: Start here, the tool's own tab, Methodology. The chat is docked on
#   the right; it interviews the analyst and fills the fields of APP_FIELDS, and
#   R shows them in the chat for the analyst's Approve (the interview, phase T8).
#     app.R        this file: settings, packages, state, layout, server
#     R/           function definitions and constants only, sourced below.
#                  Shared, the same bytes in every tool (tests/contract.R):
#                  shell.R, fields.R, chat.R, llm.R, report.R. The tool's own:
#                  fields_<tool>.R and the code that computes.
#     www/         drsvyr.css (shared), <tool>.css (the tool's own tab only),
#                  reflexes/ (interviewer.md shared, the tool's own beside it), logo/
# The endpoint and model are APP_LLM in R/llm.R: Claude Sonnet 5.5.


# ---- 1. settings an administrator may change -------------------------------

# The marking shown above every screen and written into every report.
APP_CLASSIFICATION <- "UNCLASSIFIED"

# The office logo, a file in www/logo/, and an optional office name beside it.
APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""

# Where the Source code button in the bar goes.
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/tree/main/TOOLNAME"

APP_NAME <- "TOOLNAME"
APP_TAGLINE <- "One sentence saying what the tool does and for whom."


# ---- 2. packages ------------------------------------------------------------

library(shiny)
library(bslib)

# Called as pkg::fn() in R/ and never attached. A missing one stops the app
#   here, by name.
APP_PACKAGES <- c("ellmer", "ggplot2", "htmltools", "httr2", "jsonlite", "purrr", "rlang", "S7", "shinychat", "tibble")

local({
  missing = purrr::discard(APP_PACKAGES, requireNamespace, quietly = TRUE)
  if (length(missing))
    stop("Not installed, so the app cannot start: ", paste(missing, collapse = ", "), call. = FALSE)
})


# ---- 3. the code in R/ ------------------------------------------------------

purrr::walk(sort(list.files("R", pattern = "[.]R$", full.names = TRUE)), function(f)
  tryCatch(sys.source(f, envir = globalenv()),
           error = function(e) stop("Failed loading ", f, ": ", conditionMessage(e), call. = FALSE)))

# R/ is in the global environment and this file is not, so what R/ reads from
#   here is put there.
assign("APP_CLASSIFICATION", APP_CLASSIFICATION, envir = globalenv())

local({
  p = fields_problems(APP_FIELDS)
  if (length(p)) stop("APP_FIELDS is not right: ", paste(p, collapse = "; "), call. = FALSE)
})


# ---- 4. state ---------------------------------------------------------------

# One state object, passed to every module. fields holds every field's value
#   and status (fields.R); log is the decision log; files are the data files
#   the data field can name, starting with the made-up example.
new_state <- function() reactiveValues(fields = fields_init(APP_FIELDS), log = list(), chat_log = list(),
                                       files = list(example.csv = example_data()), key_ok = FALSE,
                                       results_shown = FALSE)


# ---- 5. layout ---------------------------------------------------------------

ui <- app_shell(
  name = APP_NAME, tagline = APP_TAGLINE,
  classification = APP_CLASSIFICATION, logo = APP_LOGO, office = APP_OFFICE,
  source_url = APP_SOURCE_URL, tool = APP_TOOL,
  chat = mod_chat_ui("chat", interview = TRUE),
  pages = list(
    nav_panel("Start here", start_page(START_WHAT, START_STEPS_TEXT, mod_key_ui("key"))),
    nav_panel(APP_TAB, mod_tool_ui("tool")),
    nav_panel("Methodology", method_page())))


# ---- 6. server ---------------------------------------------------------------

server <- function(input, output, session) {
  state <- new_state()
  mod_key_server("key", state)
  mod_fields_server("fields", state, APP_FIELDS)
  mod_chat_server("chat", state, APP_FIELDS, tool_facts, interview = TRUE,
                  approved = template_approved, summary_extra = template_summary)
  mod_tool_server("tool", state)
}


shinyApp(ui, server)

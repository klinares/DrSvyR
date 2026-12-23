# Surv_estimatoR -- design-based means and proportions from a survey file, one of
# the apps in the DrSvyR repository.
#   Run:     shiny::runApp("Surv_estimatoR")
#   Publish: rsconnect::deployApp("Surv_estimatoR", appName = "Surv_estimatoR")
#
# Started from template/. Three pages: Start here, Estimates, Methodology. The chat
#   is docked on the right and fills the fields of APP_FIELDS; R checks each value,
#   the analyst approves each stage, and R computes every number.
#     R/           function definitions and constants only, sourced below. Shared
#                  with template/: shell.R, fields.R, chat.R, llm.R, report.R.
#     www/         drsvyr.css (shared), estimator.css, reflexes/, roles/, skills/
# The interviewer's endpoint and model are APP_LLM in R/llm.R.


# ---- 1. settings an administrator may change -------------------------------

APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/tree/main/Surv_estimatoR"
APP_NAME <- "Surv_estimatoR"
APP_TAGLINE <- "Means and proportions that respect the sample design."
APP_MAX_UPLOAD_MB <- 200

options(shiny.maxRequestSize = APP_MAX_UPLOAD_MB * 1024^2, bitmapType = "cairo")


# ---- 2. packages ------------------------------------------------------------

# Attached: shiny and bslib for the page; the other four because the copied
#   search code (retrieve.R, memory.R) calls them by bare name.
library(shiny)
library(bslib)
library(dplyr)
library(purrr)
library(stringr)
library(tibble)

# Called as pkg::fn() in R/. A missing one stops the app here, by name.
APP_PACKAGES <- c("btw", "commons", "digest", "ellmer", "frontmatter", "ggplot2", "haven", "htmltools",
                  "httr2", "jsonlite", "pdftools", "readr", "rlang", "S7", "shinychat", "survey", "tidyr", "yaml")

local({
  missing = purrr::discard(APP_PACKAGES, requireNamespace, quietly = TRUE)
  if (length(missing))
    stop("Not installed, so the app cannot start: ", paste(missing, collapse = ", "), call. = FALSE)
})


# ---- 3. the code in R/ ------------------------------------------------------

# The copied search code reads these three from the global environment.
list2env(list(MODEL_PROFILE = "estimator", RETRIEVAL_MODE = "keyword", RERANK = FALSE), envir = globalenv())

# The roles' skills, and no user or project skill folder.
options(btw.skills.paths = normalizePath(file.path("www", "skills"), winslash = "/", mustWork = FALSE))

purrr::walk(sort(list.files("R", pattern = "[.]R$", full.names = TRUE), method = "radix"), function(f)
  tryCatch(sys.source(f, envir = globalenv()),
           error = function(e) stop("Failed loading ", f, ": ", conditionMessage(e), call. = FALSE)))

local({
  p = fields_problems(APP_FIELDS)
  if (length(p)) stop("APP_FIELDS is not right: ", paste(p, collapse = "; "), call. = FALSE)
})


# ---- 4. state ---------------------------------------------------------------

# One state object per session. files and reports are what the two boxes can
#   name; attempts are the failed comparisons, outside the fields so that Start
#   over keeps them; run is the last thing computed.
new_state <- function() reactiveValues(
  fields = fields_init(APP_FIELDS), log = list(), chat_log = list(),
  files = rlang::set_names(list(fld_example_data()), FLD_EXAMPLE_DATA),
  reports = rlang::set_names(list(fld_example_report()), FLD_EXAMPLE_REPORT),
  attempts = list(), run = NULL, key_ok = FALSE, results_shown = FALSE)


# ---- 5. layout ---------------------------------------------------------------

ui <- app_shell(
  name = APP_NAME, tagline = APP_TAGLINE,
  logo = APP_LOGO, office = APP_OFFICE,
  source_url = APP_SOURCE_URL, tool = APP_TOOL,
  chat = mod_chat_ui("chat"),
  pages = list(
    nav_panel("Start here", start_page(START_WHAT, START_STEPS_TEXT, mod_key_ui("key"))),
    nav_panel(APP_TAB, mod_tool_ui("tool")),
    nav_panel("Methodology", method_page())))


# ---- 6. server ---------------------------------------------------------------

server <- function(input, output, session) {
  state <- new_state()
  # A maker of live chats for the roles, or NULL with no key.
  live_chat <- function() {
    key = key_in_force(session$token)
    if (nzchar(key)) make_chat_live(key)
  }
  mod_key_server("key", state)
  mod_fields_server("fields", state, APP_FIELDS)
  mod_chat_server("chat", state, APP_FIELDS, tool_facts, stages = APP_STAGE_NAMES,
                  approved = est_approved, summary_extra = est_summary)
  mod_tool_server("tool", state, live_chat)
}


shinyApp(ui, server)

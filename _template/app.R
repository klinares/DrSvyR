# TOOLNAME -- Shiny app, one of the apps in the DrSvyR repository.
#   Run:     shiny::runApp("TOOLNAME")
#   Publish: rsconnect::deployApp("TOOLNAME", appName = "TOOLNAME")
#
# Started from _template/. A plain Shiny app directory, not a package:
#     app.R        this file: settings, packages, state, layout, server
#     R/           function definitions and constants only, sourced below
#     www/         static files: drsvyr.css (the shared styling) and logo/
# The endpoint and model the key box checks are APP_LLM in R/llm_key.R.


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
APP_PACKAGES <- c("ellmer", "ggplot2", "htmltools", "purrr", "rlang")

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


# ---- 4. state ---------------------------------------------------------------

# One state object, passed to every module. cards is what the Analysis page
#   holds: in order, they are what the report holds. key_ok is set by the key
#   box once the connection has been checked.
new_state <- function() reactiveValues(data = NULL, cards = list(), key_ok = FALSE)


# ---- 5. layout ---------------------------------------------------------------

# The shell is R/ui_shell.R, the same file in every DrSvyR tool. Keep the pages
#   to the ones the tool needs; Methodology is always the last.
ui <- app_shell(
  name = APP_NAME, tagline = APP_TAGLINE,
  classification = APP_CLASSIFICATION, logo = APP_LOGO, office = APP_OFFICE,
  source_url = APP_SOURCE_URL,
  chat = mod_chat_ui("chat"),
  pages = list(
    nav_panel("Start here", start_page(), mod_key_ui("key")),
    nav_panel("Data", mod_data_ui("data")),
    nav_panel("Analysis", mod_analysis_ui("analysis")),
    nav_panel("Methodology", method_page())))


# ---- 6. server ---------------------------------------------------------------

server <- function(input, output, session) {
  state <- new_state()
  mod_key_server("key", state)
  mod_data_server("data", state)
  mod_chat_server("chat", state)
  mod_analysis_server("analysis", state)
}


shinyApp(ui, server)

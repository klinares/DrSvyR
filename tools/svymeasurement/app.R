# svymeasurement -- Shiny app, one of the apps in the DrSvyR repository.
#   Run:     shiny::runApp("svymeasurement")   (or Run App in RStudio, this file open)
#   Publish: rsconnect::deployApp("svymeasurement", appName = "svymeasurement")

# A plain Shiny app directory, not a package, so a server can run it as is:
#     app.R        this file: settings, state, layout, server
#     R/           function definitions only, sourced below
#     www/         static files, served at the site root by Shiny itself:
#                  reports/ (the method report) and logo/ (the office logo)
#     data/        the demonstration survey


# ---- 1. settings an administrator may change -------------------------------

# The default for the chat's "Report classification" question (R/fields_svymeasurement.R).
#   No banner is drawn on the screen or in the report.
APP_CLASSIFICATION <- "UNCLASSIFIED"

# Largest survey file the Project screen accepts. Shiny's default is 5 MB,
#   which any real survey clears. haven expands a .sav to two to four times its
#   size in memory and the raw file, codebook and design frame coexist, so this
#   is the number to lower first on a small server.
APP_MAX_UPLOAD_MB <- 300

# The office logo, a file in www/logo/. Until it is there a dashed placeholder
#   box shows where it goes. The office name beside it is optional.
APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""

# Where the Source code button in the bar goes.
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/tree/main/tools/svymeasurement"


# ---- 2. packages ------------------------------------------------------------

# Order matters. survey attaches Matrix, whose expand(), pack() and unpack()
#   mask tidyr's, so the tidyverse is attached after it and its verbs win.
library(shiny)
library(bslib)
library(survey)
library(haven)
library(ggplot2)
library(purrr)
library(stringr)
library(tibble)
library(tidyr)
library(dplyr)

# Called as pkg::fn() in R/ and never attached. Listed so a missing one stops
#   the app here, by name, rather than three screens later.
APP_PACKAGES <- c(
  "base64enc", "digest", "ellmer", "fs", "htmltools", "httr2", "janitor", "jsonlite", "knitr",
  "lavaan", "MetBrewer", "pbivnorm", "readr", "rlang", "S7", "shinychat", "viridis")

local({
  missing = discard(APP_PACKAGES, requireNamespace, quietly = TRUE)
  if (length(missing))
    stop("Not installed, so the app cannot start: ",
         paste(missing, collapse = ", "), call. = FALSE)
})

# The verbs R/ relies on, checked to be the ones meant. A masked verb fails
#   here rather than producing a wrong table later.
stopifnot(
  identical(filter, dplyr::filter), identical(select, dplyr::select),
  identical(count, dplyr::count),   identical(expand, tidyr::expand),
  identical(pack, tidyr::pack),     identical(unpack, tidyr::unpack),
  identical(map, purrr::map))


# ---- 3. the code in R/ ------------------------------------------------------

# Every file there defines functions and nothing else, which is what makes
#   sourcing the folder in any order safe. Keep it that way.
walk(sort(list.files("R", pattern = "[.]R$", full.names = TRUE)), function(f)
  tryCatch(sys.source(f, envir = globalenv()),
           error = function(e) stop("Failed loading ", f, ": ",
                                    conditionMessage(e), call. = FALSE)))

# R/ lives in the global environment, but runApp() evaluates this file in an
#   environment of its own, so nothing assigned here is visible to R/ unless
#   it is put there. The classification is the one setting R/ reads.
assign("APP_CLASSIFICATION", APP_CLASSIFICATION, envir = globalenv())

# The model is APP_LLM's, in R/llm.R. At home, the environment variable
#   SVYMEASUREMENT_MODEL names another for every call, at the same endpoint.
assign("APP_LLM", utils::modifyList(APP_LLM, list(model = if (nzchar(trimws(Sys.getenv("SVYMEASUREMENT_MODEL"))))
  trimws(Sys.getenv("SVYMEASUREMENT_MODEL")) else APP_LLM$model)), envir = globalenv())

# The fields (R/fields_svymeasurement.R) must be declared whole: a field without
#   its ask, check or gated stops the app here.
local({
  p = fields_problems(APP_FIELDS)
  if (length(p)) stop(paste(p, collapse = "\n"), call. = FALSE)
})


# ---- 4. process settings ----------------------------------------------------

# Cairo for every PNG: renderPlot() and the report figures alike. A Linux
#   server with no display has no X11, and R's default bitmap device there can
#   still be Xlib, which fails with "unable to start device PNG". Where ragg is
#   installed, ggsave() uses it instead, which needs no X11 either.
options(bitmapType = "cairo",
        shiny.maxRequestSize = APP_MAX_UPLOAD_MB * 1024^2)


# ---- 5. state ---------------------------------------------------------------

# One state object, passed to every module. Modules read from it and write to
#   it; they never talk to each other. A stage that needs something a previous
#   stage has not produced sees NULL and says so, which is what makes the
#   sequence enforce itself without explicit gating.
# fields, log, chat_log, key_ok and results_shown are the shared engine's
#   (R/fields.R, R/chat.R, R/llm.R); files are the uploads, cache what the
#   checks build once (R/fields_svymeasurement.R). Every slot the computing code
#   reads is written from the applied fields, each in one function of
#   R/apply_svymeasurement.R.
new_state <- function() {
  reactiveValues(
    fields = fields_init(APP_FIELDS), log = list(), chat_log = list(), key_ok = FALSE,
    results_shown = FALSE, files = list(), cache = new.env(parent = emptyenv()),
    work_dir = NULL, data_file = NULL, format = NULL, raw = NULL,
    codebook = NULL, design_map = NULL, design_dat = NULL,
    design_checks = NULL, design_kind = NULL, design_quota = NULL,
    context = NULL, na_codes = NULL,
    item_frame = NULL, item_summary = NULL, scale = NULL,
    # The settings, and the rows and replicate design they give; the search.
    cfg = NULL, cfg_paths = NULL, analysis = NULL,
    search = NULL, search_key = NULL,
    # The structure and its fit: the specification, the fitted model, its
    #   replicate intervals, what it is judged by, and every structure tried.
    spec = NULL, model = NULL, model_key = NULL, measure = NULL, model_check = NULL,
    specs_tried = NULL, model_accepted = NULL, items_decided = NULL, item_drops = NULL,
    labels = NULL, labels_edited = NULL, labels_source = NULL,
    survey = NULL, question = NULL,
    scored = NULL, coverage = NULL,
    # Card 4: one entry per comparison added, keyed by variable; the recode
    #   being written; and how many were examined, removed ones included.
    domains = NULL, domain_reads = NULL, domain_draft = NULL,
    domains_examined = 0L,
    # The report's drafted prose: the summary, the figures it was drafted
    #   from, a hash of the request, and what the analyst reviewed.
    report_summary = NULL, report_not_answered = NULL, report_briefs = NULL, report_evidence = NULL,
    report_summary_for = NULL, prose_reviewed = NULL,
    ws_cleared = NULL, before_restart = NULL, meas_report_ok = NULL,
    # The names in card 3's boxes before they are applied (drafted, saved or
    #   a chat draft accepted); the card and domain the chat is told about;
    #   and what each writer in R/apply_svymeasurement.R last acted on.
    names_draft = NULL, open_card = NULL, open_domain = NULL,
    applied = new.env(parent = emptyenv()))
}


# ---- 6. layout --------------------------------------------------------------

# The shell is the shared R/shell.R: banner, one bar with the logo, the three
#   pages and Source code, and the chat docked on the right of every page.
#   The chat interviews the analyst (phase T8): it fills the fields, R shows each
#   of the five stages in the chat for the analyst's Approve (R/interview_svymeasurement.R).
#   Measurement holds the cards: the survey file, with the survey details, the
#   design, the battery and the counts to explore behind Fill in by hand
#   (R/ui_data.R), then the four working cards (R/ui_workspace.R).
ui <- app_shell(
  name = "svymeasurement",
  tagline = paste("How well a survey battery measures what it is meant to, and how groups",
                  "differ on it, with intervals built from the design the file records."),
  logo = APP_LOGO, office = APP_OFFICE,
  source_url = APP_SOURCE_URL, tool = APP_TOOL,
  chat = mod_chat_ui("chat"),
  pages = list(
    nav_panel("Start here", start_page(START_WHAT, START_STEPS_TEXT, mod_key_ui("key"))),
    nav_panel(APP_TAB, tool_tab(APP_TOOL, mod_setup_ui("setup"), mod_workspace_ui("workspace"))),
    nav_panel("Methodology", method_page())))


# ---- 7. server --------------------------------------------------------------

server <- function(input, output, session) {
  state <- new_state()
  mod_key_server("key", state)
  mod_fields_server(SETUP_FIELDS_NS, state, APP_FIELDS)
  mod_chat_server("chat", state, APP_FIELDS, tool_facts, stages = MEAS_STAGES,
                  approved = meas_approved, summary_extra = meas_summary)
  mod_setup_server("setup", state)
  mod_workspace_server("workspace", state)
}


shinyApp(ui, server)

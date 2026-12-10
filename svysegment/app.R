# svysegment -- Shiny app, one of the apps in the DrSvyR repository.
#   Run:     shiny::runApp("svysegment")   (or Run App in RStudio, this file open)
#   Publish: rsconnect::deployApp("svysegment", appName = "svysegment")

# A plain Shiny app directory, not a package, so a server can run it as is:
#     app.R        this file: settings, state, layout, server
#     R/           function definitions only, sourced below
#     www/         static files, served at the site root by Shiny itself:
#                  reports/ (the method report) and logo/ (the office logo)
#     data/        the demonstration survey


# ---- 1. settings an administrator may change -------------------------------

# The marking shown above every screen and written into the report. Edit it
#   here; it is one line on purpose.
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
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/tree/main/svysegment"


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
  "base64enc", "clue", "digest", "ellmer", "fs", "janitor", "jsonlite", "knitr",
  "matrixStats", "MetBrewer", "readr", "rlang", "viridis")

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
# goto is the exception: a module that has invalidated everything downstream
#   sets it, and the observer in the server moves the analyst there.
new_state <- function() {
  reactiveValues(
    work_dir = NULL, data_file = NULL, format = NULL, raw = NULL,
    codebook = NULL, design_map = NULL, design_dat = NULL,
    design_checks = NULL, design_kind = NULL, design_quota = NULL,
    context = NULL, na_codes = NULL,
    item_frame = NULL, item_summary = NULL,
    cfg = NULL, cfg_paths = NULL,
    search = NULL, search_key = NULL, dimension = NULL,
    model = NULL, model_key = NULL, model_accepted = NULL, model_dat = NULL,
    measure = NULL, items_decided = NULL, item_drops = NULL,
    labels = NULL, labels_drafted = NULL, labels_edited = NULL,
    labels_source = NULL, survey = NULL,
    scored = NULL, score_design = NULL, coverage = NULL, quality = NULL,
    shares = NULL, question = NULL,
    # Card 4: one entry per domain added, keyed by variable; the recode being
    #   written; and how many were examined, removed ones included.
    domains = NULL, domain_reads = NULL, domain_draft = NULL,
    domains_examined = 0L,
    # The report's drafted prose: the summary, the figures it was drafted
    #   from, which domain readings it saw, and what the analyst reviewed.
    report_summary = NULL, report_not_answered = NULL, report_evidence = NULL,
    report_summary_for = NULL, prose_reviewed = NULL,
    ws_cleared = NULL, key_version = 0L,
    goto = NULL)
}


# ---- 6. layout --------------------------------------------------------------

# The shell is R/ui_shell.R, shared by the DrSvyR tools: banner, one bar with
#   the logo, the pages, Source code and the light/dark switch, and the chat
#   docked on the right of every page. Methodology is always the last page.
ui <- app_shell(
  name = "svysegment",
  tagline = paste("Respondent types in a survey battery, compared across groups,",
                  "with intervals built from how the survey was collected."),
  classification = APP_CLASSIFICATION, logo = APP_LOGO, office = APP_OFFICE,
  source_url = APP_SOURCE_URL,
  chat = mod_workspace_chat_ui("workspace"),
  pages = list(
    nav_panel(WISE_PAGES[1], help_ui(), mod_key_ui("key")),
    nav_panel(WISE_PAGES[2], navset_pill(
      id = "setup",
      nav_panel(WISE_TABS[2], mod_project_ui("project")),
      nav_panel(WISE_TABS[3], mod_design_ui("design")),
      nav_panel(WISE_TABS[4], mod_items_ui("items")),
      nav_panel(WISE_TABS[5], mod_config_ui("config")))),
    nav_panel(WISE_PAGES[3], value = WISE_TABS[6], mod_workspace_ui("workspace")),
    nav_panel(WISE_PAGES[4], method_page())))


# ---- 7. server --------------------------------------------------------------

server <- function(input, output, session) {
  state <- new_state()

  # A numbered step is inside Setup; anything else is a page of the bar.
  observeEvent(state$goto, {
    step = state$goto %in% WISE_TABS[2:5]
    nav_select("stage", if (step) WISE_PAGES[2] else state$goto)
    if (step) nav_select("setup", state$goto)
    state$goto <- NULL
  }, ignoreNULL = TRUE)

  mod_key_server("key", state)
  mod_project_server("project", state)
  mod_design_server("design", state)
  mod_items_server("items", state)
  mod_config_server("config", state)
  mod_workspace_server("workspace", state)
}


shinyApp(ui, server)

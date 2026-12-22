# chaRt -- Shiny app, one of the apps in the DrSvyR repository.
#   Run:     shiny::runApp("chaRt")   (or Run App in RStudio, this file open)
#   Publish: rsconnect::deployApp("chaRt", appName = "chaRt")

# A plain Shiny app directory: this file (settings, layout, server), R/ (function definitions
#   only, sourced below) and www/ (served by Shiny). README.md says how to set it up; DESIGN.md is
#   the design. Since T5 chaRt is on the DrSvyR engine (template/manager/DESIGN.md, section 15):
#   the shared shell, key box, fields, chat and contract are R/shell.R, R/fields.R, R/chat.R,
#   R/llm.R, R/report.R, www/drsvyr.css, www/reflexes/interviewer.md and tests/contract.R, the
#   same bytes as in template/.


# ---- 1. settings an administrator may change -------------------------------

# The default classification marking in the export dialog (R/ui.R, Phase 10). No banner is drawn on the screen
#   or in the report.
APP_CLASSIFICATION <- "UNCLASSIFIED"

# The office logo, a file in www/logo/ (a dashed box until it is there), and an optional name.
APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""

# Largest data file the Data page accepts, in megabytes.
APP_MAX_UPLOAD_MB <- 50

# Where the "Source code" button in the header links to. At work, point it at the internal copy.
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/tree/main/chaRt"

# The office's own ggplot theme, used as a chart style and made the default (README: "Using your office's ggplot theme").
#   APP_THEME_FILE      the R file that defines the theme function; "" for none. It is read where the app runs and is not part of
#                       this repository (keep it outside chaRt/, or name it in .rscignore if it must not be published).
#   APP_THEME_FUNCTION  the name of the function in that file; it is called with no arguments and returns a ggplot theme.
#   APP_THEME_NAME      what the Style dialog calls the style.
#   APP_THEME_ACCENT, APP_THEME_SLATE   the highlight colours a theme cannot give (a highlighted mark, and the marks behind it).
#   A file that is not there or cannot be used leaves the present default, and Start here says why in one sentence.
APP_THEME_FILE <- ""
APP_THEME_FUNCTION <- "theme_office"
APP_THEME_NAME <- "Office"
APP_THEME_ACCENT <- "#0A4580"
APP_THEME_SLATE <- "#8A95A3"

# Design (Phase 11 Part B): the model writes the drawing code for a chart and then looks at the picture it made.
#   APP_DESIGN_IMAGES  which pictures may be sent to the model, to review a design by looking: "all" (every chart; the default), "aggregated" (only a chart
#                      drawn from an aggregated table, never one whose marks are rows of the file, such as a scatter, a bubble, a box or a violin) or "none"
#                      (no picture leaves; a design is not reviewed). Rows of the file are never sent as text, whatever this says. The picture of a chart
#                      that shows rows as marks does show those rows, which is why this setting is here.
#   APP_SKILLS_DIR     a folder of the office's own design skills (markdown files, see www/skills/README.md); "" for none. They are read where the app runs and
#                      are sent to the model with a design call; the text of one is never written to a log, a report or an export.
APP_DESIGN_IMAGES <- "all"
APP_SKILLS_DIR <- ""
if (!APP_DESIGN_IMAGES %in% c("all", "aggregated", "none"))
  stop("APP_DESIGN_IMAGES is '", APP_DESIGN_IMAGES, "'; it must be one of: all, aggregated, none.", call. = FALSE)

# The profile used when the environment variable CHART_PROFILE is not set: "home" or "work".
APP_DEFAULT_PROFILE <- "home"

# The model per profile. It uses the key pasted into the box on Start here and held for the
#   session; the environment is never read for it.
#     api              "anthropic" or "openai" (the OpenAI style)
#     base_url, id     where it is called and what the endpoint names it
#     reasoning_effort optional, "low", "medium" or "high"; sent only when set
#     prices           optional, US dollars per million tokens: input, cached (read from the prompt cache) and output; the
#                      report gives a cost only when they are set. home: Anthropic's list prices for the model in November 2026.
#     max_tokens_name  optional, openai style only: "max_tokens" for an endpoint that wants
#                      the older name for the reply limit (ellmer sends max_completion_tokens)
#   work: placeholders in angle brackets, to be filled in at work (see README.md).
APP_PROFILES <- list(
  home = list(api = "anthropic", base_url = "https://api.anthropic.com/v1", id = "claude-sonnet-5-5",
              prices = list(input = 2, cached = 0.10, output = 10)),
  work = list(api = "openai", base_url = "<work base url>", id = "<Sonnet 5.5 id at work>"))

APP_PROFILE <- local({
  p = tolower(trimws(Sys.getenv("CHART_PROFILE")))
  if (nzchar(p)) p else APP_DEFAULT_PROFILE
})
if (!APP_PROFILE %in% names(APP_PROFILES))
  stop("The profile is '", APP_PROFILE, "' (CHART_PROFILE, or APP_DEFAULT_PROFILE when that is not set); ",
       "it must be one of: ", paste(names(APP_PROFILES), collapse = ", "), call. = FALSE)
APP_MODEL <- APP_PROFILES[[APP_PROFILE]]


# ---- 2. packages ------------------------------------------------------------

library(shiny)
library(bslib)
library(purrr)

# Called as pkg::fn() in R/ and never attached; listed so a missing one stops the app here, by name.
APP_PACKAGES <- c("commonmark", "digest", "dplyr", "ellmer", "ggiraph", "ggplot2", "htmltools", "httr2", "jsonlite", "readr", "readxl", "rlang", "S7", "scales",
                  "shinychat", "tibble", "tidyr", "yaml", "zip")

# tidyr is used only by name (R/spec.R takes the exports of SPEC_PACKAGES), so a deployment, which finds the packages to install by reading the
#   calls in the code, would not ask for it: plotly used to bring it in as a dependency. This call is what it reads (Phase 10 Part B, found by 9C-8).
requireNamespace("tidyr", quietly = TRUE)

# hexbin is optional: R/spec.R draws a crowded scatter as hexagons (ggplot2's geom_hex()) when density_hex_ok() finds the package, and as rectangles when it
#   does not, so it is not in APP_PACKAGES and its absence stops nothing. R/ finds it with find.package() (R/ may not call requireNamespace()), which a
#   deployment does not read; this call is what it reads, so Connect installs hexbin when it is installed here (Phase 10b hexagons, found by 9C-8).
requireNamespace("hexbin", quietly = TRUE)

# ggrepel, ggtext, patchwork and forcats are optional too: the toolkit a design may use (R/spec.R, design_toolkit()) takes their functions by name from
#   whichever of them is installed, and a design that uses none of them still draws. R/ finds them with find.package() and getExportedValue() on a name
#   in a string, which a deployment does not read; these calls are what it reads, so Connect installs them when they are installed where the app is
#   published (Phase 11 Part B, found by 9C-8). The ggtext and patchwork functions are the ones the toolkit lists.
requireNamespace("ggrepel", quietly = TRUE)
requireNamespace("ggtext", quietly = TRUE)
requireNamespace("patchwork", quietly = TRUE)
requireNamespace("forcats", quietly = TRUE)

local({
  missing = discard(APP_PACKAGES, requireNamespace, quietly = TRUE)
  if (length(missing)) stop("Not installed, so the app cannot start: ", paste(missing, collapse = ", "), call. = FALSE)
})

# The ellmer functions and arguments R/llm.R calls, checked here so a different ellmer stops the
#   app with a plain message, not in the middle of a call. Built and tested with ellmer 0.4.2.
local({
  calls = list(chat_anthropic = c("system_prompt", "params", "model", "cache", "base_url", "credentials", "echo"),
               chat_openai_compatible = c("base_url", "name", "system_prompt", "credentials", "model", "params",
                                          "api_args", "echo"),
               params = c("temperature", "max_tokens", "reasoning_effort"),
               content_image_file = c("path", "resize"))
  gone = unlist(imap(calls, function(args, fn) {
    if (!fn %in% getNamespaceExports("ellmer")) return(fn)
    absent = setdiff(args, names(formals(getExportedValue("ellmer", fn))))
    if (length(absent)) paste0(fn, "(", paste(absent, collapse = ", "), ")")
  }))
  if (length(gone))
    stop("The installed ellmer (", as.character(packageVersion("ellmer")), ") has no ",
         paste(gone, collapse = "; "), ". chaRt needs ellmer 0.4.2 or a later version that has them: ",
         "install it with install.packages(\"ellmer\") and start the app again.", call. = FALSE)
})

# The ggiraph functions and arguments R/spec.R calls for the interactive version of a chart (and the twins of the layers it swaps in),
#   checked the same way. Built and tested with ggiraph 0.9.7 (the arguments are those of its help pages).
local({
  calls = list(girafe = c("ggobj", "width_svg", "height_svg", "options", "font_set"), girafe_css = c("css", "text", "point", "line"),
               opts_sizing = c("rescale", "width"), opts_toolbar = c("saveaspng", "hidden"), opts_zoom = c("min", "max"),
               opts_selection = "type", opts_hover = "css", opts_hover_inv = "css",
               opts_tooltip = c("css", "opacity", "offx", "offy", "use_fill", "use_stroke"),
               geom_col_interactive = character(0), geom_point_interactive = character(0), geom_line_interactive = character(0),
               geom_histogram_interactive = character(0), geom_boxplot_interactive = character(0), geom_tile_interactive = character(0),
               geom_bin_2d_interactive = character(0), geom_hex_interactive = character(0), girafeOutput = c("outputId", "width"), renderGirafe = "expr")
  gone = unlist(imap(calls, function(args, fn) {
    if (!fn %in% getNamespaceExports("ggiraph")) return(fn)
    absent = setdiff(args, names(formals(getExportedValue("ggiraph", fn))))
    if (length(absent)) paste0(fn, "(", paste(absent, collapse = ", "), ")")
  }))
  if (length(gone))
    stop("The installed ggiraph (", as.character(packageVersion("ggiraph")), ") has no ", paste(gone, collapse = "; "),
         ". chaRt needs ggiraph 0.9.7 or a later version that has them: install it with install.packages(\"ggiraph\") and start the app again.",
         call. = FALSE)
})

# The verbs R/ relies on, checked to be the ones meant: a masked verb fails here.
stopifnot(identical(map, purrr::map), identical(keep, purrr::keep), identical(discard, purrr::discard),
          identical(walk, purrr::walk))


# ---- 3. the code in R/ ------------------------------------------------------

# Every file there defines functions and constants and nothing else, so the order is safe.
walk(sort(list.files("R", pattern = "[.]R$", full.names = TRUE)), function(f)
  tryCatch(sys.source(f, envir = globalenv()),
           error = function(e) stop("Failed loading ", f, ": ", conditionMessage(e), call. = FALSE)))

# runApp() evaluates this file in an environment of its own, so the settings R/ reads are put
#   in the global environment, where R/ lives.
list2env(list(APP_CLASSIFICATION = APP_CLASSIFICATION, APP_PROFILE = APP_PROFILE, APP_PROFILES = APP_PROFILES,
              APP_MODEL = APP_MODEL, APP_MAX_UPLOAD_MB = APP_MAX_UPLOAD_MB, APP_DESIGN_IMAGES = APP_DESIGN_IMAGES, APP_SKILLS_DIR = APP_SKILLS_DIR,
              APP_LLM = chart_chat_llm(APP_MODEL)),
         envir = globalenv())

local({
  p = fields_problems(APP_FIELDS)
  if (length(p)) stop("APP_FIELDS is not right: ", paste(p, collapse = "; "), call. = FALSE)
})

# Every reflex file in www/chart_calls/ parsed now, so one that has lost its shape stops the app here,
#   naming the file and the reflex, not in the middle of a call.
check_reflex_files()

# www/methodology.md read for its table of question templates (Methodology page, and the questions on Explore), so a file that
#   has lost the table stops the app here, naming the file.
check_methodology_file()

# The three bundled typefaces in www/fonts/ (Inter, Source Serif 4 and Barlow Condensed), registered with systemfonts so that charts are
#   drawn in them whatever the server has installed. Missing files or no systemfonts: the app starts, charts
#   are drawn in the default fonts, and Start here says so once (chart_fonts_missing()).
chart_fonts_register()

# The office's theme (APP_THEME_FILE, above), after the fonts so that a font it names is looked for among them too: sourced into
#   an environment of its own, made into a style, registered and made the default (R/theme.R). It never stops the app: what went
#   wrong is a sentence on Start here (APP_THEME_NOTES, read by theme_note() in R/ui.R).
local({
  loaded = theme_style_load(APP_THEME_FILE, APP_THEME_FUNCTION, APP_THEME_NAME, APP_THEME_ACCENT, APP_THEME_SLATE)
  theme_style_register(loaded)
  assign("APP_THEME_NOTES", loaded$notes, envir = globalenv())
})


# ---- 4. process settings ----------------------------------------------------

# Cairo for every PNG a stray call opens (a Linux server with no display has no X11), and ragg for shiny's own plots, when
#   R and shiny have them: chart_device_options() in R/theme.R. Charts themselves are drawn by chart_device(), the one
#   way a device is opened (R/theme.R); Start here says which device is in use.
chart_device_options()

# The small pictures on the Methodology page, drawn now and once (R/ui.R): not per session, and not from any file of the
#   analyst's. A server that cannot draw gets a page without them.
method_thumbs()

# The largest upload, in bytes.
options(shiny.maxRequestSize = APP_MAX_UPLOAD_MB * 1024^2)


# ---- 5. state ---------------------------------------------------------------

# The state the modules share. The engine's: the fields (fields_init()), the decision log (log), the chat's record
#   (chat_log) and key_ok, set by the shared key box. chaRt's: the upload (the file chosen, kept so it can be read
#   again); the data as read with the applied fields, the sentences about it (problems), its profile, the data
#   dictionary the analyst edits (codebook) and the path of the upload (for the code a chart comes with); what R has
#   offered (offers: chart_offers()); the record of every model call of chaRt's own (calls); every chart drawn this
#   session, by id (charts), and the ids of those on the canvas, newest first (canvas), where a summary table is a card
#   too (its id is in canvas and its definition, by id, in tables; the chat sees only the charts), and so is a section,
#   a heading card (its id is in canvas and its definition, by id, in sections: title, text, collapsed); the headline
#   and summary written for a chart, by id (stories); the three palettes; the log of the tool's controls (controls);
#   and chart_turn, chaRt's own turn in the shared chat. The Charts tab also sets `excel` (not listed above: what was
#   found in an Excel workbook and chosen, and opts, the choices that read the same sheet again); it is NULL for a
#   delimited file.
new_state <- function() reactiveValues(fields = fields_init(APP_FIELDS), log = list(), chat_log = list(), key_ok = FALSE,
                                       upload = NULL, data = NULL, problems = NULL, profile = NULL, codebook = NULL,
                                       path = NULL, offers = list(), calls = NULL, charts = list(), canvas = character(0), stories = list(),
                                       tables = list(), sections = list(), palette = chart_palette_default(), controls = list(),
                                       chart_turn = NULL)


# ---- 6. layout --------------------------------------------------------------

# The shared shell: Start here, Charts, Methodology, with the shared chat docked on the right (R/shell.R, R/chat.R). The chat
#   interviews (T8): R shows the fields in one summary in the chat, and the analyst's Approve under it unlocks the charts.
ui <- app_shell(
  name = "chaRt",
  tagline = "Publishable charts from a data file, drawn to written visualization rules.",
  logo = APP_LOGO, office = APP_OFFICE,
  source_url = APP_SOURCE_URL, tool = APP_TOOL,
  chat = mod_chat_ui("chat"),
  pages = list(
    nav_panel("Start here", start_page(START_WHAT, START_STEPS_TEXT, chart_start_key())),
    nav_panel(APP_TAB, chart_tab_ui()),
    nav_panel("Methodology", method_page())))


# ---- 7. server --------------------------------------------------------------

server <- function(input, output, session) {
  state <- new_state()
  session$onSessionEnded(function() llm_clear_counters(session$token))
  mod_key_server("key", state)
  mod_fields_server("fields", state, APP_FIELDS)
  mod_chat_server("chat", state, APP_FIELDS, tool_facts, own = chart_own, evidence = chart_chat_evidence,
                  approved = chart_approved_line, summary_extra = chart_summary)
  mod_setup_server("setup", state)
  mod_data_server("data", state)
  mod_codebook_server("codebook", state)
  mod_summary_server("summary", state)
  mod_explore_server("explore", state)
  mod_method_server("method", state)
}


shinyApp(ui, server)

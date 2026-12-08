# SurvAI_Expert -- answers survey methodology questions from a store of course materials, with
#   sources, formulas from the store, and R code. One of the apps in the DrSvyR repository.
#   Run:     shiny::runApp("SurvAI_Expert")
#   Console: setwd("SurvAI_Expert"); source("app.R"); ask("How do I compute a design effect for a cluster sample?")
#            ask("Only 12% answered our web survey. Can I use it?", mode = "advice")
#   The store is data/store/survai.duckdb, built by build/03_store.R. README.md says how to set it up.


# ---- 1. settings an administrator may change -------------------------------

# The marking shown above every screen, and the office logo (a file in www/logo/) and name.
APP_CLASSIFICATION <- "UNCLASSIFIED"
APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""

# The models per profile. All calls go to one OpenAI-compatible endpoint per profile, chat calls
#   through ellmer::chat_openai_compatible only. A profile names its base_url, the environment
#   variable that holds its key (key_env; in the app the key pasted on Start here is used instead),
#   and three roles:
#   worker    the cheaper model: plans the search, reranks what it finds, labels and converts files
#   adviser   the stronger model: answer, advice, report reader, and the tests' judge
#   embed     the embedding model, which turns a text into numbers so that passages can be found by
#             meaning as well as by words (its /embeddings route is called with httr2)
# worker and adviser:
#   id        what the endpoint names the model
#   effort    reasoning effort per kind of call; NULL sends no such argument at all
#   json      "response_format" (the reply held to a JSON schema by the endpoint) or "prompt" (asked
#             for in words, parsed and checked in R, and asked for once more if it is not valid JSON)
#   price     USD per million tokens (input, output), for the cost lines; NA when unknown
# embed:
#   dimensions length of the vectors to ask for; NA asks for none and takes the model's own
#   batch      texts per call; max_chars: longer texts are cut here; price: USD per million tokens
# work: fill in the angle brackets. The chat models start with the settings every such endpoint
#   accepts (json "prompt", effort NULL); once the first question works, each can be turned up. If a
#   call is refused, the error says which setting to change back.
# test: OpenRouter, used at home only, through exactly the code work uses. Delete it at work.
MODEL_PROFILES <- list(
  work = list(
    base_url = "<work base url, ending before /chat/completions>", key_env = "<work key variable>",
    worker = list(id = "<Sonnet 5.5 id>", effort = NULL, json = "prompt", price = c(input = NA, output = NA)),
    adviser = list(id = "<Opus 5 id>", effort = NULL, json = "prompt", price = c(input = NA, output = NA)),
    embed = list(id = "<embedding model id>", dimensions = NA_integer_, batch = 64L, max_chars = 24000L, price = NA_real_)),
  test = list(
    base_url = "https://openrouter.ai/api/v1", key_env = "OPENROUTER_API_KEY",
    worker = list(id = "google/gemma-4-26b-a4b-it", effort = NULL, json = "response_format", price = c(input = 0.045, output = 0.163)),
    adviser = list(id = "qwen/qwen4-35b-a3b", effort = c(answer = "medium", judge = "low", report = "medium"),
                   json = "response_format", price = c(input = 0.06, output = 0.36)),
    embed = list(id = "openai/text-embedding-3-large", dimensions = 1536L, batch = 64L, max_chars = 24000L, price = 0.13)))

# How the library is searched: "hybrid" (by words and by meaning, which needs vectors in the store
#   and the embed model) or "keyword" (words only). Hybrid falls back to keywords on its own when the
#   vectors, the key or the call are not there.
RETRIEVAL_MODE <- "hybrid"

# TRUE: after the search, one call to the profile's worker model puts the best passages first (a
#   question then makes three chat calls). FALSE: the search order stands.
RERANK <- TRUE

# Embedding calls allowed per minute (a call holds up to `batch` texts).
EMBED_PER_MINUTE <- 600

# The profile: the environment variable SURVAI_PROFILE, or "work" when it is not set.
MODEL_PROFILE <- local({
  p = tolower(trimws(Sys.getenv("SURVAI_PROFILE")))
  if (nzchar(p)) p else "work"
})

# Where a source's markdown file opens: the full base, branch included, to which its path under
#   SurvAI_Expert/ is added. At work, point it at the internal copy of the repository. Markdown files
#   whose name starts with NOT_IN_REPO_PREFIX (the private side, kept out of the repository) show the
#   passage with no link.
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/blob/main/SurvAI_Expert/"
NOT_IN_REPO_PREFIX <- "private_"

# Whether answers show their sources: citation numbers, the "Sources (n)" line, the source link
#   under each formula, the dotted underline of uncited text, and, on the Formulas tab, the course,
#   document and places of a formula. FALSE hides them; citations are still requested and checked.
SHOW_SOURCES <- FALSE

# Model calls one session may make in the last CALLS_WINDOW_HOURS; NA for no limit.
CALLS_PER_WINDOW <- NA_integer_   # at work: 300
CALLS_WINDOW_HOURS <- 4

STORE_PATH <- "data/store/survai.duckdb"
VOCAB_CSV <- "data/catalog/vocabulary.csv"
REFLEX_DIR <- "www/reflexes"

if (!MODEL_PROFILE %in% names(MODEL_PROFILES))
  stop("The profile is '", MODEL_PROFILE, "' (SURVAI_PROFILE); it must be one of: ",
       paste(names(MODEL_PROFILES), collapse = ", "), call. = FALSE)


# ---- 2. packages ------------------------------------------------------------

library(shiny)
library(bslib)
library(dplyr)
library(purrr)
library(stringr)
library(tibble)
library(DBI)
library(duckdb)

# Called as pkg::fn() in R/ and never attached; a missing one stops here, by name.
APP_PACKAGES <- c("commonmark", "ellmer", "htmltools", "httr2", "jsonlite", "katex", "tidyr", "xml2")   # pdftools is optional (the Report reader reads PDFs with it)
local({
  missing = discard(APP_PACKAGES, requireNamespace, quietly = TRUE)
  if (length(missing)) stop("Not installed, so the app cannot start: ", paste(missing, collapse = ", "), call. = FALSE)
})

# The ellmer functions and arguments R/llm.R calls; built and tested with ellmer 0.4.2.
local({
  calls = list(chat_openai_compatible = c("base_url", "name", "system_prompt", "credentials", "model", "params", "api_args", "echo"),
               params = "max_tokens")
  gone = unlist(imap(calls, function(args, fn) {
    if (!fn %in% getNamespaceExports("ellmer")) return(fn)
    absent = setdiff(args, names(formals(getExportedValue("ellmer", fn))))
    if (length(absent)) paste0(fn, "(", paste(absent, collapse = ", "), ")")
  }))
  if (length(gone)) stop("The installed ellmer (", as.character(packageVersion("ellmer")), ") has no ",
                         paste(gone, collapse = "; "), ". Install ellmer 0.4.2 or later.", call. = FALSE)
})

stopifnot(identical(map, purrr::map), identical(keep, purrr::keep), identical(filter, dplyr::filter))


# ---- 3. the code in R/ ------------------------------------------------------

walk(sort(list.files("R", pattern = "[.]R$", full.names = TRUE)), function(f)
  tryCatch(sys.source(f, envir = globalenv()),
           error = function(e) stop("Failed loading ", f, ": ", conditionMessage(e), call. = FALSE)))

# runApp() evaluates this file in an environment of its own, so the settings R/ reads are put in
#   the global environment, where R/ lives.
list2env(list(APP_CLASSIFICATION = APP_CLASSIFICATION, MODEL_PROFILES = MODEL_PROFILES, MODEL_PROFILE = MODEL_PROFILE,
              APP_SOURCE_URL = APP_SOURCE_URL, NOT_IN_REPO_PREFIX = NOT_IN_REPO_PREFIX, CALLS_PER_WINDOW = CALLS_PER_WINDOW,
              CALLS_WINDOW_HOURS = CALLS_WINDOW_HOURS, SHOW_SOURCES = SHOW_SOURCES, STORE_PATH = STORE_PATH,
              VOCAB_CSV = VOCAB_CSV, REFLEX_DIR = REFLEX_DIR, EMBED_PER_MINUTE = EMBED_PER_MINUTE,
              RETRIEVAL_MODE = RETRIEVAL_MODE, RERANK = RERANK), envir = globalenv())


# ---- 4. process settings ----------------------------------------------------

options(bitmapType = "cairo", ellmer_timeout_s = LLM_TIMEOUT_S)
if (!file.exists(STORE_PATH)) stop("The store ", STORE_PATH, " is missing: run build/03_store.R first.", call. = FALSE)


# ---- 5. layout --------------------------------------------------------------

ui <- page_fluid(
  theme = bs_theme(version = 5, preset = "flatly"),
  title = "SurvAI Expert",
  tags$head(tags$style(HTML(APP_CSS)), tags$script(HTML(APP_JS))),
  classification_banner(APP_CLASSIFICATION),
  div(style = "display:flex; align-items:center; gap:1rem; margin:0.5rem 0;",
      office_logo(APP_LOGO, APP_OFFICE),
      div(tags$h2("SurvAI Expert", style = "margin:0;"),
          tags$p(tags$em("Survey methodology answers from the course materials, with sources."), style = "margin:0;")),
      div(style = "margin-left:auto;", input_dark_mode(id = "dark_mode"))),
  tags$hr(),
  navlistPanel(
    id = "tab", widths = c(2, 10), well = FALSE,
    tabPanel(APP_TABS[1], start_ui("start")),
    tabPanel(APP_TABS[2], ask_ui("ask")),
    tabPanel(APP_TABS[3], formulas_ui("formulas")),
    tabPanel(APP_TABS[4], report_ui("report")),
    tabPanel(APP_TABS[5], methodology_ui("methodology"))))


# ---- 6. server --------------------------------------------------------------

server <- function(input, output, session) {
  # The store, opened read only once per session.
  con <- store_connect(STORE_PATH)
  session$onSessionEnded(function() dbDisconnect(con))
  state <- reactiveValues(key_version = 0L, calls = 0L)
  start_server("start", state)
  ask_server("ask", state, con)
  formulas_server("formulas", state, con)
  report_server("report", state)
  methodology_server("methodology", con)
}


shinyApp(ui, server)

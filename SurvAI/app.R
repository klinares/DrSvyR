# Surv_ExpeRt -- one tool for survey work, one of the apps in the DrSvyR repository: it answers survey
#   methodology questions from a library, and computes design-based means and proportions from a
#   survey file.
#   Run:     shiny::runApp("SurvAI")
#   Publish: rsconnect::deployApp("SurvAI", appName = "SurvAI")
#
# Three pages: Start here, Surv_ExpeRt (the tool's boxes, cards and results), Methodology. The one chat is
#   docked on the right: it takes questions and fills the fields (APP_FIELDS). R checks each value,
#   the analyst approves each stage, and R computes every number.
#     R/           function definitions and constants only, sourced below. Shared
#                  with template/: shell.R, fields.R, chat.R, llm.R, report.R.
#     www/         drsvyr.css (shared), survai.css, methodology.md, pipeline/, reflexes/, roles/, skills/
# Which models answer is MODEL_PROFILES below, and SURVAI_PROFILE picks one. The interviewer's is
#   put in APP_LLM, in place of the one in R/llm.R.


# ---- 1. settings an administrator may change -------------------------------

APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""
APP_SOURCE_URL <- NULL       # no Source code button in this tool
APP_NAME <- "Surv_ExpeRt"
APP_TAGLINE <- "Answers on survey methodology, and estimates with an honest margin of error."
APP_MAX_UPLOAD_MB <- 200

# The library build/copy_store.R copies into data/store. A rebuilt one has another version and is
# accepted by changing this line.
STORE_VERSION <- "2938a3dc62c677ea66fe7fd8e61f557f"

options(shiny.maxRequestSize = APP_MAX_UPLOAD_MB * 1024^2, bitmapType = "cairo")

# The models per profile. A profile names its format ("anthropic" or "openai"), its base_url (ending
#   before /messages or /chat/completions), the environment variable that holds its key (key_env; in
#   the app the key pasted on Start here is used instead) and its roles. For the estimates: interviewer
#   (fills the fields), postdoc (proposes the design) and faculty (reviews it). For questions: worker (plans
#   the search, re-ranks, labels), adviser (answers, reads reports), manager (the search loop of
#   RETRIEVAL_MODE "agent") and embed (turns a text into numbers so passages are found by meaning; its
#   /embeddings route is called with httr2). Each role has an id, what the endpoint names the model.
# worker, adviser and manager also have:
#   effort    reasoning effort per kind of call; NULL sends no such argument
#   json      "prompt" (the JSON is asked for in words, checked in R and asked for once more if it is
#             not valid) or "response_format" (held to a schema by an OpenAI-style endpoint)
#   price     USD per million tokens (input, output), for the cost lines; NA when unknown
# embed: dimensions (of the vectors to ask for; NA takes the model's own), batch (texts per call),
#   max_chars (longer texts are cut), price (USD per million tokens); it may have its own base_url and
#   key_env, and without a key_env it takes the pasted key. vectors_model is the name the library
#   records for the model (data/store, meta.rds), where the endpoint calls the same model otherwise;
#   send_dimensions = FALSE sends no dimensions setting (a model with one fixed length).
# THE LIBRARY'S VECTORS were made with intfloat/e5-large-v2 (1,024 numbers). A question is searched by
#   meaning only when the profile's embed role is that model; "query: " is put in front of the question
#   from what the library records, not from here. With any other model, or no key, the search is by words.
# home: Claude Haiku 5.5 for every role. home_sonnet: Sonnet 5.6 everywhere, for
#   when Haiku is not enough. The Claude API has no embedding model, and the embed role here names
#   openai/text-embedding-3-large on OpenRouter, which is not the model of the library's vectors: at
#   home the library is searched by words, and no text is sent to OpenRouter for a search.
# work: fill in the angle brackets, and put the key in .Renviron as SURVAI_WORK_API_KEY. Its embed id is
#   the endpoint's name for e5-large-v2 (512 tokens at most: max_chars cuts a question at 2,000 characters). Its chat models
#   start with the settings every endpoint accepts (json "prompt", effort NULL). A Claude model is never
#   called through OpenRouter (R/profiles.R refuses it). Any role may have its own format, base_url or
#   key_env. A profile may name its own search mode, retrieval, in place of RETRIEVAL_MODE.
# SURVAI_PROFILE is home, home_sonnet or work. Unset, it is work once work's base_url is filled in,
#   else home.
MODEL_PROFILES <- list(
  home = list(
    format = "anthropic", base_url = "https://api.anthropic.com/v1", key_env = "ANTHROPIC_API_KEY",
    interviewer = list(id = "claude-haiku-5-5"),
    postdoc = list(id = "claude-haiku-5-5"),
    faculty = list(id = "claude-haiku-5-5"),
    worker = list(id = "claude-haiku-5-5", effort = NULL, json = "prompt", price = c(input = 0.1, output = 0.5)),
    adviser = list(id = "claude-haiku-5-5", effort = NULL, json = "prompt", price = c(input = 0.1, output = 0.5)),
    manager = list(id = "claude-haiku-5-5", effort = NULL, json = "prompt", price = c(input = 0.1, output = 0.5)),
    embed = list(id = "openai/text-embedding-3-large", base_url = "https://openrouter.ai/api/v1", key_env = "SURVAI_EMBED_API_KEY",
                 dimensions = 1536L, batch = 64L, max_chars = 24000L, price = 0.13)),
  home_sonnet = list(
    format = "anthropic", base_url = "https://api.anthropic.com/v1", key_env = "ANTHROPIC_API_KEY",
    interviewer = list(id = "claude-sonnet-5-6"),
    postdoc = list(id = "claude-sonnet-5-6"),
    faculty = list(id = "claude-sonnet-5-6"),
    worker = list(id = "claude-sonnet-5-6", effort = NULL, json = "prompt", price = c(input = 2, output = 10)),
    adviser = list(id = "claude-sonnet-5-6", effort = NULL, json = "prompt", price = c(input = 2, output = 10)),
    manager = list(id = "claude-sonnet-5-6", effort = NULL, json = "prompt", price = c(input = 2, output = 10)),
    embed = list(id = "openai/text-embedding-3-large", base_url = "https://openrouter.ai/api/v1", key_env = "SURVAI_EMBED_API_KEY",
                 dimensions = 1536L, batch = 64L, max_chars = 24000L, price = 0.13)),
  work = list(
    format = "<anthropic or openai>", base_url = "<work base address>", key_env = "SURVAI_WORK_API_KEY", retrieval = "agent",
    interviewer = list(id = "<model id>"),
    postdoc = list(id = "<model id>"),
    faculty = list(id = "<model id>"),
    worker = list(id = "<model id>", effort = NULL, json = "prompt", price = c(input = NA, output = NA)),
    adviser = list(id = "<model id>", effort = NULL, json = "prompt", price = c(input = NA, output = NA)),
    manager = list(id = "<model id>", effort = NULL, json = "prompt", price = c(input = NA, output = NA)),
    embed = list(id = "<embedding model id>", vectors_model = "intfloat/e5-large-v2", dimensions = 1024L, send_dimensions = FALSE,
                 batch = 64L, max_chars = 2000L, price = NA_real_)))

MODEL_PROFILE <- local({
  p = tolower(trimws(Sys.getenv("SURVAI_PROFILE")))
  if (nzchar(p)) p else if (grepl("^<", MODEL_PROFILES$work$base_url)) "home" else "work"
})
if (!MODEL_PROFILE %in% names(MODEL_PROFILES))
  stop("SURVAI_PROFILE is '", MODEL_PROFILE, "', which is not a profile. Set it to one of ",
       paste(names(MODEL_PROFILES), collapse = ", "), ", or leave it unset.", call. = FALSE)

# The search for a question. "hybrid": by words and by meaning (needs the library's vectors and the embed role;
#   falls back to words on its own). "keyword": words only. "agent": the manager model decides the
#   searches one at a time (R/agent.R, the limits below), each a hybrid search. A profile's retrieval
#   replaces the default. The estimates' searches are always by words.
RETRIEVAL_MODE <- "hybrid"
RETRIEVAL_MODE <- MODEL_PROFILES[[MODEL_PROFILE]]$retrieval %||% RETRIEVAL_MODE
# TRUE: one call to the worker puts the best passages first.
RERANK <- TRUE
# Agent mode stops at the first of these.
AGENT_MAX_SEARCHES <- 4L
AGENT_MAX_SECONDS <- 120
AGENT_MAX_USD <- 0.10        # known cost of the manager and the searches
AGENT_MAX_TOKENS <- 60000    # the manager's own tokens; limits cost where a price is NA
EMBED_PER_MINUTE <- 600      # embedding calls a minute
PIPELINE_DIR <- "www/pipeline"    # what the expert's models are told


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
APP_PACKAGES <- c("btw", "commonmark", "commons", "digest", "ellmer", "frontmatter", "ggplot2", "haven",
                  "htmltools", "httr2", "jsonlite", "katex", "pdftools", "readr", "rlang", "S7", "shinychat",
                  "survey", "tidyr", "xml2", "yaml")

local({
  missing = purrr::discard(APP_PACKAGES, requireNamespace, quietly = TRUE)
  if (length(missing))
    stop("Not installed, so the app cannot start: ", paste(missing, collapse = ", "), call. = FALSE)
})


# ---- 3. the code in R/ ------------------------------------------------------

# The settings R/ reads are in the global environment, where R/ lives.
list2env(list(MODEL_PROFILES = MODEL_PROFILES, MODEL_PROFILE = MODEL_PROFILE, STORE_VERSION = STORE_VERSION,
              RETRIEVAL_MODE = RETRIEVAL_MODE, RERANK = RERANK, AGENT_MAX_SEARCHES = AGENT_MAX_SEARCHES,
              AGENT_MAX_SECONDS = AGENT_MAX_SECONDS, AGENT_MAX_USD = AGENT_MAX_USD,
              AGENT_MAX_TOKENS = AGENT_MAX_TOKENS, EMBED_PER_MINUTE = EMBED_PER_MINUTE,
              PIPELINE_DIR = PIPELINE_DIR), envir = globalenv())

# The roles' skills, and no user or project skill folder.
options(btw.skills.paths = normalizePath(file.path("www", "skills"), winslash = "/", mustWork = FALSE))

purrr::walk(sort(list.files("R", pattern = "[.]R$", full.names = TRUE), method = "radix"), function(f)
  tryCatch(sys.source(f, envir = globalenv()),
           error = function(e) stop("Failed loading ", f, ": ", conditionMessage(e), call. = FALSE)))

# The interviewer's model, from the profile. A chosen profile that is not filled in stops the app here.
assign("APP_LLM", profile_chat_llm(MODEL_PROFILE), envir = globalenv())

# The library is checked here and read at its first use. A bare call: tests/contract.R evaluates only
# app.R's assignments, so it needs no library.
store_check()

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
  report_pages = list(),   # an uploaded report as whole pages, by its name in reports, for a summary
  attempts = list(), run = NULL, key_ok = FALSE, results_shown = FALSE,
  memo = new.env(parent = emptyenv()))   # this session's design checks, kept while the file and the design stand (fld_checks())


# ---- 5. layout ---------------------------------------------------------------

ui <- app_shell(
  name = APP_NAME, tagline = APP_TAGLINE,
  logo = APP_LOGO, office = APP_OFFICE,
  source_url = APP_SOURCE_URL, tool = APP_TOOL,
  chat = mod_chat_ui("chat", title = CHAT_TITLE, intro = CHAT_INTRO, placeholder = PLACEHOLDER),
  chat_width = CHAT_WIDTH,
  pages = list(
    nav_panel("Start here", start_page(START_WHAT, START_STEPS_TEXT, mod_key_ui("key"))),
    nav_panel(APP_TAB, tool_tab(APP_TOOL, mod_tool_ui("tool"))),
    nav_panel("Methodology", methodology_ui("methodology"))))


# ---- 6. server ---------------------------------------------------------------

server <- function(input, output, session) {
  state <- new_state()
  # A maker of live chats for the roles, or NULL with no key.
  live_chat <- function() {
    key = key_in_force(session$token)
    if (nzchar(key)) make_chat_live(key)
  }
  mod_key_server("key", state, check = survai_key_check)
  mod_fields_server("fields", state, APP_FIELDS)
  mod_chat_server("chat", state, APP_FIELDS, tool_facts, stages = APP_STAGE_NAMES,
                  approved = est_approved, summary_extra = est_summary, gate = role_chat_gate,
                  own = est_own, box_asks = est_box_asks)
  mod_tool_server("tool", state, live_chat, store_open())
  methodology_server("methodology", store_open())
}


# The library is read once, when the app starts, and not when the first run of the day needs it
# (store_open() keeps it for the process). A library that cannot be read is said where it is used.
try(store_open(), silent = TRUE)

shinyApp(ui, server)

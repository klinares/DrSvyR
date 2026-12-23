# SurvAI_Expert -- answers survey methodology questions from a store of course materials, with
#   sources, formulas from the store, and R code. One of the apps in the DrSvyR repository.
#   Run:     shiny::runApp("SurvAI_Expert")
#   Console: setwd("SurvAI_Expert"); source("app.R"); ask("How do I compute a design effect for a cluster sample?")
#            ask("Only 12% answered our web survey. Can I use it?", mode = "advice")
#   The store is data/store/survai.duckdb, built by build/store.R, and its export data/store/mem/full/ (build/store.R
#   export), which is all the app reads. README.md says how to set it up.
#
# On the DrSvyR engine (template/): three pages, Start here, Ask and Methodology. Ask is a chat of
#   SurvAI's own (R/tool_survai.R): a message is planned, the plan decides whether it is a quick
#   answer or advice, the library is searched and the answer is written. There are no fields to fill.
#   The upload under the chat takes a technical report, whose summary joins the conversation.
#     R/         shared, the same bytes in every tool (tests/contract.R): shell.R, llm.R. The tool's
#                own: tool_survai.R (the chat), ui.R, pipeline.R (plan, search, answer), agent.R
#                (agent mode, RETRIEVAL_MODE), retrieve.R, memory.R, embed.R, render.R, report_reader.R.
#     www/       drsvyr.css (shared), survai.css (the Ask page), pipeline/ (what the models are told;
#                persona.md is who the chat is), the markdown pages and figures.


# ---- 1. settings an administrator may change -------------------------------

# The office logo (a file in www/logo/) and name.
APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""

# The models per profile. All calls go to one OpenAI-compatible endpoint per profile, chat calls
#   through ellmer::chat_openai_compatible only. A profile names its base_url, the environment
#   variable that holds its key (key_env; in the app the key pasted on Start here is used instead),
#   and four roles:
#   worker    the cheaper model: plans the search, reranks what it finds, labels and converts files
#   adviser   the stronger model: answer, advice, report reader, and the tests' judge
#   manager   runs the search loop of RETRIEVAL_MODE "agent" (R/agent.R): decides each search from
#             what the earlier ones found; not called in the default mode
#   embed     the embedding model, which turns a text into numbers so that passages can be found by
#             meaning as well as by words (its /embeddings route is called with httr2)
# worker, adviser and manager:
#   id        what the endpoint names the model
#   effort    reasoning effort per kind of call; NULL sends no such argument at all
#   json      "response_format" (the reply held to a JSON schema by the endpoint) or "prompt" (asked
#             for in words, parsed and checked in R, and asked for once more if it is not valid JSON)
#   price     USD per million tokens (input, output), for the cost lines; NA when unknown
# embed:
#   dimensions length of the vectors to ask for; NA asks for none and takes the model's own
#   batch      texts per call; max_chars: longer texts are cut here; price: USD per million tokens
# work: fill in the angle brackets, and put the key in .Renviron as SURVAI_WORK_API_KEY (key_env names
#   the variable, never the key; the contract needs a variable's name there, rule 17). The chat models start with the settings every such endpoint
#   accepts (json "prompt", effort NULL); once the first question works, each can be turned up. If a
#   call is refused, the error says which setting to change back.
# work: three chat models, the owner supplies each id: the worker is Gemma 4 (small calls), the manager Sonnet 5.5
#   (the search loop) and the adviser Opus 5 (the answer). The embed role is not a chat model.
# test: Claude Haiku 5.5 on the Claude API for every chat role (the manager is the adviser's entry), used at home
#   only, through the same ellmer calls work uses. Delete it at work.
# sonnet: the same with Claude Sonnet 5.6, for when Haiku is not enough. Home only; delete it at work.
#   Claude is called on the Claude API with ANTHROPIC_API_KEY, never through OpenRouter (model_chat() refuses it).
#   Claude is called through the API's OpenAI-compatible route (base_url .../v1): json "response_format" is honoured
#   there, reasoning_effort is ignored, so effort stays NULL (the models' own default, medium). Haiku's price is for
#   prompts up to 100K tokens.
#   The Claude API has no embedding model. The store's vectors were made with openai/text-embedding-3-large, so a
#   question can only be embedded by that model, on OpenRouter. These three profiles send nothing there unless
#   SURVAI_EMBED_API_KEY (an OpenRouter key, a name of its own so that OPENROUTER_API_KEY alone never does it) is
#   set; without it the library is searched by keywords only. build/store.R needs it too, to write vectors.
# public: the hosted copy anyone may open (the manager is the adviser's entry). Llama 4 Maverick on
#   OpenRouter, the server's own key (a host secret), the public store only, Kevin's voice; section "public" below. Maverick lists response_format
#   and structured_outputs on OpenRouter (checked 2026-12-12); the smaller Llama 4 Scout
#   (meta-llama/llama-4-scout, price c(input = 0.1, output = 0.3)) is the cheaper alternative. A model's
#   listing covers all its providers, not each one, so api_args asks OpenRouter to route a call only to a
#   provider that supports every parameter sent (provider require_parameters); if that is refused, set
#   json = "prompt". The embed model must stay the one the store was built with.
# haiku: Claude Haiku 5.5 on the Claude API for every chat role, the full store, and the server's key (server_key = TRUE):
#   ANTHROPIC_API_KEY (and, to search by meaning too, SURVAI_EMBED_API_KEY) is set in the content's Vars on
#   Connect, every session uses it and none is asked for. In tests/model_compare.md (run through OpenRouter) Haiku answered as
#   well as Sonnet 5.5 at about a fifteenth of the cost. No call limit
#   (CALLS_PER_WINDOW and CALLS_PER_DAY stay NA); a password (SURVAI_PASSWORD, R/tool_survai.R) keeps it closed.
# retrieval, optional for a profile: its RETRIEVAL_MODE (below), in place of the default. work and haiku use
#   "agent": the manager model plans the searches (tests/model_compare.md: Haiku 96% correct in course words,
#   92% in plain words, about $0.006 a question; up to AGENT_MAX_SECONDS of searching).
# server_key, optional for a profile: TRUE to use the server's key instead of the key box (the public profile too).
# api_args, optional for a profile: extra fields put into the body of every pipeline request (plan,
#   rerank, answer, report reader), not the chat's.
MODEL_PROFILES <- list(
  work = list(
    base_url = "<work base url, ending before /chat/completions>", key_env = "SURVAI_WORK_API_KEY", retrieval = "agent",
    worker = list(id = "<Gemma 4 id>", effort = NULL, json = "prompt", price = c(input = NA, output = NA)),
    adviser = list(id = "<Opus 5 id>", effort = NULL, json = "prompt", price = c(input = NA, output = NA)),
    manager = list(id = "<Sonnet 5.5 id>", effort = NULL, json = "prompt", price = c(input = NA, output = NA)),
    embed = list(id = "<embedding model id>", dimensions = NA_integer_, batch = 64L, max_chars = 24000L, price = NA_real_)),
  test = list(
    base_url = "https://api.anthropic.com/v1", key_env = "ANTHROPIC_API_KEY",
    worker = list(id = "claude-haiku-5-5", effort = NULL, json = "response_format", price = c(input = 0.1, output = 0.5)),
    adviser = list(id = "claude-haiku-5-5", effort = NULL, json = "response_format", price = c(input = 0.1, output = 0.5)),
    manager = list(id = "claude-haiku-5-5", effort = NULL, json = "response_format", price = c(input = 0.1, output = 0.5)),
    embed = list(id = "openai/text-embedding-3-large", base_url = "https://openrouter.ai/api/v1", key_env = "SURVAI_EMBED_API_KEY",
                 dimensions = 1536L, batch = 64L, max_chars = 24000L, price = 0.13)),
  sonnet = list(
    base_url = "https://api.anthropic.com/v1", key_env = "ANTHROPIC_API_KEY",
    worker = list(id = "claude-sonnet-5-6", effort = NULL, json = "response_format", price = c(input = 2, output = 10)),
    adviser = list(id = "claude-sonnet-5-6", effort = NULL, json = "response_format", price = c(input = 2, output = 10)),
    manager = list(id = "claude-sonnet-5-6", effort = NULL, json = "response_format", price = c(input = 2, output = 10)),
    embed = list(id = "openai/text-embedding-3-large", base_url = "https://openrouter.ai/api/v1", key_env = "SURVAI_EMBED_API_KEY",
                 dimensions = 1536L, batch = 64L, max_chars = 24000L, price = 0.13)),
  haiku = list(
    base_url = "https://api.anthropic.com/v1", key_env = "ANTHROPIC_API_KEY", server_key = TRUE, retrieval = "agent",
    worker = list(id = "claude-haiku-5-5", effort = NULL, json = "response_format", price = c(input = 0.1, output = 0.5)),
    adviser = list(id = "claude-haiku-5-5", effort = NULL, json = "response_format", price = c(input = 0.1, output = 0.5)),
    manager = list(id = "claude-haiku-5-5", effort = NULL, json = "response_format", price = c(input = 0.1, output = 0.5)),
    embed = list(id = "openai/text-embedding-3-large", base_url = "https://openrouter.ai/api/v1", key_env = "SURVAI_EMBED_API_KEY",
                 dimensions = 1536L, batch = 64L, max_chars = 24000L, price = 0.13)),
  public = list(
    base_url = "https://openrouter.ai/api/v1", key_env = "OPENROUTER_API_KEY",
    api_args = list(provider = list(require_parameters = TRUE)),
    worker = list(id = "meta-llama/llama-4-maverick", effort = NULL, json = "response_format", price = c(input = 0.35, output = 1)),
    adviser = list(id = "meta-llama/llama-4-maverick", effort = NULL, json = "response_format", price = c(input = 0.35, output = 1)),
    manager = list(id = "meta-llama/llama-4-maverick", effort = NULL, json = "response_format", price = c(input = 0.35, output = 1)),
    embed = list(id = "openai/text-embedding-3-large", dimensions = 1536L, batch = 64L, max_chars = 24000L, price = 0.13)))

# How the library is searched: "hybrid" (by words and by meaning, which needs vectors in the store
#   and the embed model) or "keyword" (words only). Hybrid falls back to keywords on its own when the
#   vectors, the key or the call are not there. The third value, "agent", has the manager model decide
#   the searches one at a time (R/agent.R, the limits below); each search is a hybrid search.
RETRIEVAL_MODE <- "hybrid"

# Agent mode's limits for one question; the loop stops at the first one reached and the answer is
#   written from what was found.
AGENT_MAX_SEARCHES <- 4L     # searches
AGENT_MAX_SECONDS <- 120     # seconds, for the whole loop
AGENT_MAX_USD <- 0.10        # the known cost of the manager and the searches (not applied where a price is NA)
AGENT_MAX_TOKENS <- 60000    # the manager's own tokens (input and output); it limits cost where a profile's price is NA, as at work

# TRUE: after the search, one call to the profile's worker model puts the best passages first (a
#   question then makes three chat calls). FALSE: the search order stands.
RERANK <- TRUE

# Embedding calls allowed per minute (a call holds up to `batch` texts).
EMBED_PER_MINUTE <- 600

# The profile: the environment variable SURVAI_PROFILE. When it is not set: "work" once the work
#   profile is filled in, and until then "test" (Haiku 5.5 on the Claude API), so a home copy
#   runs with an Anthropic key and no setting.
MODEL_PROFILE <- local({
  p = tolower(trimws(Sys.getenv("SURVAI_PROFILE")))
  if (nzchar(p)) p else if (grepl("^<", MODEL_PROFILES$work$base_url)) "test" else "work"
})

# Where a source's markdown file opens: the full base, branch included, to which its path under
#   SurvAI_Expert/ is added. At work, point it at the internal copy of the repository. Markdown files
#   whose name starts with NOT_IN_REPO_PREFIX (the private side, kept out of the repository) show the
#   passage with no link.
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/blob/main/SurvAI_Expert/"
NOT_IN_REPO_PREFIX <- "private_"

# Whether answers show their sources: citation numbers, the "Sources (n)" line, the source link
#   under each formula, and the dotted underline of uncited text. FALSE hides them; citations are still requested and checked.
SHOW_SOURCES <- FALSE

# Model calls one session may make in the last CALLS_WINDOW_HOURS; NA for no limit.
CALLS_PER_WINDOW <- NA_integer_   # at work: 300
CALLS_WINDOW_HOURS <- 4

# Model calls all sessions of this server may make in one day (UTC); NA for no limit.
CALLS_PER_DAY <- NA_integer_

STORE_PATH <- "data/store/survai.duckdb"     # the build and test scripts only: the app never opens it
MEMORY_DIR <- "data/store/mem/full"          # what the app reads: build/store.R export
VOCAB_CSV <- "data/catalog/vocabulary.csv"
PIPELINE_DIR <- "www/pipeline"

# ---- public: what changes under the public profile ----------------------------
# The server's key is used (OPENROUTER_API_KEY, a secret of the host): no key box, and the key never
#   reaches the page. The store is the public one, built by `build/store.R public` without any
#   private_ document (the app refuses to start on a store that holds one). Answers are in Kevin's
#   voice (www/pipeline/voice.md); the banner is the AI label (PUBLIC_LABEL, R/ui.R) on every page.
#   No office logo, and no upload (files from anyone). Calls are capped per session and per day.
PUBLIC <- identical(MODEL_PROFILE, "public")
SERVER_KEY <- PUBLIC || isTRUE(MODEL_PROFILES[[MODEL_PROFILE]]$server_key)
# A copy on the server's key with the full library (the haiku profile) opens only behind SURVAI_PASSWORD (R/tool_survai.R).
PASSWORD_REQUIRED <- SERVER_KEY && !PUBLIC
VOICE_REFLEX <- if (PUBLIC) "voice.md" else NULL
if (PUBLIC) {
  APP_LOGO <- ""
  STORE_PATH <- "data/store/survai_public.duckdb"
  MEMORY_DIR <- "data/store/mem/public"
  CALLS_PER_WINDOW <- 30L        # 10 questions per visitor session in CALLS_WINDOW_HOURS
  CALLS_PER_DAY <- 600L          # about 200 questions a day for everyone together
}

if (!MODEL_PROFILE %in% names(MODEL_PROFILES))
  stop("The profile is '", MODEL_PROFILE, "' (SURVAI_PROFILE); it must be one of: ",
       paste(names(MODEL_PROFILES), collapse = ", "), call. = FALSE)
# A profile's own search mode (its retrieval entry) replaces the default.
RETRIEVAL_MODE <- MODEL_PROFILES[[MODEL_PROFILE]]$retrieval %||% RETRIEVAL_MODE


# ---- 2. packages ------------------------------------------------------------

library(shiny)
library(bslib)
library(dplyr)
library(purrr)
library(stringr)
library(tibble)

# Called as pkg::fn() in R/ and never attached; a missing one stops here, by name.
APP_PACKAGES <- c("commonmark", "ellmer", "htmltools", "httr2", "jsonlite", "katex", "rlang", "S7", "shinychat",
                  "xml2")   # pdftools is optional (the Report reader reads PDFs with it)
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
list2env(list(MODEL_PROFILES = MODEL_PROFILES, MODEL_PROFILE = MODEL_PROFILE,
              APP_SOURCE_URL = APP_SOURCE_URL, NOT_IN_REPO_PREFIX = NOT_IN_REPO_PREFIX, CALLS_PER_WINDOW = CALLS_PER_WINDOW,
              CALLS_WINDOW_HOURS = CALLS_WINDOW_HOURS, SHOW_SOURCES = SHOW_SOURCES, STORE_PATH = STORE_PATH,
              MEMORY_DIR = MEMORY_DIR, VOCAB_CSV = VOCAB_CSV, PIPELINE_DIR = PIPELINE_DIR, EMBED_PER_MINUTE = EMBED_PER_MINUTE,
              RETRIEVAL_MODE = RETRIEVAL_MODE, RERANK = RERANK, AGENT_MAX_SEARCHES = AGENT_MAX_SEARCHES,
              AGENT_MAX_SECONDS = AGENT_MAX_SECONDS, AGENT_MAX_USD = AGENT_MAX_USD, AGENT_MAX_TOKENS = AGENT_MAX_TOKENS, CALLS_PER_DAY = CALLS_PER_DAY, PUBLIC = PUBLIC,
              SERVER_KEY = SERVER_KEY, PASSWORD_REQUIRED = PASSWORD_REQUIRED, VOICE_REFLEX = VOICE_REFLEX), envir = globalenv())

# The key box's check (APP_LLM, shared R/llm.R) is the profile's worker, on the profile's endpoint, with
#   the key the profile names: the shared file's own default is replaced here.
assign("APP_LLM", profile_chat_llm(MODEL_PROFILE), envir = globalenv())


# ---- 4. process settings ----------------------------------------------------

options(bitmapType = "cairo", ellmer_timeout_s = LLM_TIMEOUT_S)
# The store is loaded here, once for the whole process, and every session shares it (store_con(),
#   R/pipeline.R). It stops with a plain message when the export is missing.
invisible(store_con())
if (PUBLIC) local({
  n = length(store_private_docs(store_con()))
  if (n) stop("The public store ", MEMORY_DIR, " holds ", n, " private document(s): rebuild it with build/store.R public export.", call. = FALSE)
})


# ---- 5. state and layout -------------------------------------------------------

# One state object per session, passed to every module: new_state(), R/tool_survai.R.
START_WHAT <- if (PUBLIC) START_WHAT_PUBLIC else START_WHAT_WORK
START_STEPS_TEXT <- if (PUBLIC) START_STEPS_PUBLIC else if (SERVER_KEY) START_STEPS_SERVER else START_STEPS_WORK

# The shared shell (R/shell.R, www/drsvyr.css). Under the public profile the banner is the AI label.
ui <- app_shell(
  name = "SurvAI Expert",
  tagline = "Careful answers on survey methodology, with formulas and R code.",
  ai_label = if (PUBLIC) PUBLIC_LABEL,
  logo = APP_LOGO, office = APP_OFFICE, source_url = APP_SOURCE_URL, tool = APP_TOOL,
  pages = list(
    nav_panel("Start here", start_page(START_WHAT, START_STEPS_TEXT, mod_key_ui("key", server_key = SERVER_KEY))),
    nav_panel(APP_TAB, mod_ask_ui("ask")),
    nav_panel("Methodology", methodology_ui("methodology"))))


# ---- 6. server --------------------------------------------------------------

server <- function(input, output, session) {
  # The store is the one loaded at startup, shared by every session.
  con <- store_con()
  session$onSessionEnded(function() forget_calls(session$token))
  state <- new_state()
  # Nothing that searches, answers or reads the store starts before the password, when one is set (R/tool_survai.R).
  password_gate(input, output, session, function() {
    mod_key_server("key", state, check = survai_key_check, server_key = SERVER_KEY)
    # The chat is where the work happens: it opens once a key works (with the server's key, at once).
    observeEvent(state$key_ok, if (isTRUE(state$key_ok)) bslib::nav_select("stage", APP_TAB, session = session))
    mod_ask_server("ask", state, con)
    methodology_server("methodology", con)
  })
}


shinyApp(ui, server)

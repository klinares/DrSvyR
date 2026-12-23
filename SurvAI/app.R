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
# Which models answer is MODEL_PROFILES below, and SURVAI_PROFILE picks one. The interviewer's is
#   put in APP_LLM, in place of the one in R/llm.R.


# ---- 1. settings an administrator may change -------------------------------

APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/tree/main/Surv_estimatoR"
APP_NAME <- "Surv_estimatoR"
APP_TAGLINE <- "Means and proportions that respect the sample design."
APP_MAX_UPLOAD_MB <- 200

# The library build/copy_store.R copies into data/store. A rebuilt one has another version and is
# accepted by changing this line.
STORE_VERSION <- "fc5eaf6dd2d536649dd22cc59553ea43"

options(shiny.maxRequestSize = APP_MAX_UPLOAD_MB * 1024^2, bitmapType = "cairo")

# The models per profile. A profile names its format ("anthropic" or "openai"), its base_url (ending
#   before /messages or /chat/completions), the environment variable that holds its key (key_env; in
#   the app the key pasted on Start here is used instead) and three roles: interviewer (fills the
#   fields), postdoc (proposes the design) and faculty (reviews it). Each role has an id, what the
#   endpoint names the model.
# home: Claude Haiku 5.5, with Sonnet 5.6 to review. home_sonnet: Sonnet 5.6 for all three, for when
#   Haiku is not enough. work: fill in the angle brackets, and put the key in .Renviron as
#   SURVAI_WORK_API_KEY. A Claude model is never called through OpenRouter (R/profiles.R refuses it).
# For Ask: worker, adviser, manager and embed are further entries. Any role may add effort, json,
#   price, dimensions, batch and max_chars, and may have its own format, base_url or key_env; embed
#   will need its own base_url and key_env.
# SURVAI_PROFILE is home, home_sonnet or work. Unset, it is work once work's base_url is filled in,
#   else home.
MODEL_PROFILES <- list(
  home = list(
    format = "anthropic", base_url = "https://api.anthropic.com/v1", key_env = "ANTHROPIC_API_KEY",
    interviewer = list(id = "claude-haiku-5-5"),
    postdoc = list(id = "claude-haiku-5-5"),
    faculty = list(id = "claude-sonnet-5-6")),
  home_sonnet = list(
    format = "anthropic", base_url = "https://api.anthropic.com/v1", key_env = "ANTHROPIC_API_KEY",
    interviewer = list(id = "claude-sonnet-5-6"),
    postdoc = list(id = "claude-sonnet-5-6"),
    faculty = list(id = "claude-sonnet-5-6")),
  work = list(
    format = "<anthropic or openai>", base_url = "<work base address>", key_env = "SURVAI_WORK_API_KEY",
    interviewer = list(id = "<model id>"),
    postdoc = list(id = "<model id>"),
    faculty = list(id = "<model id>")))

MODEL_PROFILE <- local({
  p = tolower(trimws(Sys.getenv("SURVAI_PROFILE")))
  if (nzchar(p)) p else if (grepl("^<", MODEL_PROFILES$work$base_url)) "home" else "work"
})
if (!MODEL_PROFILE %in% names(MODEL_PROFILES))
  stop("SURVAI_PROFILE is '", MODEL_PROFILE, "', which is not a profile. Set it to one of ",
       paste(names(MODEL_PROFILES), collapse = ", "), ", or leave it unset.", call. = FALSE)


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
list2env(list(MODEL_PROFILES = MODEL_PROFILES, MODEL_PROFILE = MODEL_PROFILE, RETRIEVAL_MODE = "keyword",
              RERANK = FALSE, STORE_VERSION = STORE_VERSION), envir = globalenv())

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
  mod_key_server("key", state, check = survai_key_check)
  mod_fields_server("fields", state, APP_FIELDS)
  mod_chat_server("chat", state, APP_FIELDS, tool_facts, stages = APP_STAGE_NAMES,
                  approved = est_approved, summary_extra = est_summary)
  mod_tool_server("tool", state, live_chat)
}


shinyApp(ui, server)

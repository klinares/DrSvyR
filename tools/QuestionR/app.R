# QuestionR -- Shiny app, one of the apps in the DrSvyR repository.
#   Run:     shiny::runApp("QuestionR")   (or Run App in RStudio, this file open)
#   Publish: rsconnect::deployApp("QuestionR", appName = "QuestionR")
#
# On the DrSvyR engine (template/). A plain Shiny app directory, not a package. Three pages:
#   Start here, Questions (both jobs: Evaluate questions and Write questions), Methodology. The
#   chat is docked on the right; it interviews the analyst and fills the fields of APP_FIELDS,
#   but it does not review or write a question, and never sets the questionnaire or the full
#   request. R shows every value in a summary in the chat, and where the full request is,
#   and Run waits for the analyst's Approve there (the interview, phase T8).
#     app.R        this file: settings, packages, state, layout, server
#     R/           function definitions and constants only, sourced below.
#                  Shared, the same bytes in every tool (tests/contract.R):
#                  shell.R, fields.R, chat.R, llm.R, report.R. QuestionR's own:
#                  fields_questionr.R, tool_questionr.R, llm_questionr.R (the reviewer's
#                  and writer's calls), roles_questionr.R (the postdoc and the faculty reviewer),
#                  reflexes.R (the prompts and the skills), review.R (the flow), ui.R
#                  (what a result is made of and how it is drawn).
#     www/         drsvyr.css (shared), questionr.css (the Questions tab only),
#                  reflexes/ (the chat's: interviewer.md shared, questionr.md),
#                  reviewer/ (the reviewer's and writer's reflexes), skills/ (made from them by
#                  build/make_skills.R), roles/ (the two role files), methodology.md, logo/
# The endpoint and model are APP_LLM in R/llm.R: Claude Sonnet 5.5. README.md says how to set it up.


# ---- 1. settings an administrator may change -------------------------------

# The office logo, a file in www/logo/ (a dashed box until it is there), and an optional name.
APP_LOGO <- "office_logo.png"
APP_OFFICE <- ""

# Largest questionnaire Evaluate accepts, in characters; nothing is truncated. Its questions are
#   packed into parts of at most APP_BATCH_QUESTIONS questions and APP_BATCH_CHARS characters, one
#   chat of the postdoc's each, four at a time, one more looks at the questionnaire as a whole, and
#   the faculty reviewer then checks them all.
APP_MAX_PASTE_CHARS <- 60000
APP_BATCH_QUESTIONS <- 8
APP_BATCH_CHARS <- 8000

# Where the "Source code" button in the header links to. At work, point it at the internal copy.
APP_SOURCE_URL <- "https://github.com/klinares/drsvyr/tree/main/QuestionR"

APP_NAME <- "QuestionR"
APP_TAGLINE <- "An AI reviewer and item writer for questionnaires, steered by written reflexes."

# Two settings only the reviewer's and writer's calls read (R/llm_questionr.R), each sent only when
#   set. The endpoint, model, format and cache are APP_LLM's, in R/llm.R.
#     reasoning_effort optional, "low", "medium" or "high"
#     max_tokens_name  optional, openai format only: "max_tokens" for an endpoint that wants the
#                      older name for the reply limit (ellmer sends max_completion_tokens)
APP_CALLS <- list(reasoning_effort = NULL, max_tokens_name = NULL)

# The model of the chat (interviewer) and of each role of the team, at APP_LLM's endpoint. NULL is
#   APP_LLM's model. At home, the environment variable QUESTIONR_MODEL sets all three at once
#   (claude-haiku-5-5, to try the tool cheaply).
APP_ROLE_MODELS <- list(interviewer = NULL, postdoc = NULL, faculty = NULL)


# ---- 2. packages ------------------------------------------------------------

library(shiny)
library(bslib)

# Called as pkg::fn() in R/ and never attached; listed so a missing one stops the app here, by name.
APP_PACKAGES <- c("btw", "digest", "ellmer", "frontmatter", "htmltools", "httr2", "jsonlite", "later", "promises",
                  "purrr", "rlang", "S7", "shinychat", "stringr", "tibble")

local({
  missing = purrr::discard(APP_PACKAGES, requireNamespace, quietly = TRUE)
  if (length(missing)) stop("Not installed, so the app cannot start: ", paste(missing, collapse = ", "), call. = FALSE)
})

# The ellmer functions and arguments R/llm_questionr.R calls, checked here so a different ellmer
#   stops the app with a plain message, not in the middle of a call. The cap on a role's requests
#   (R/roles_questionr.R) needs $on_request_start(), new in ellmer 0.5.0. Built and tested with
#   ellmer 0.5.2.
local({
  if (packageVersion("ellmer") < "0.5.0")
    stop("The installed ellmer (", as.character(packageVersion("ellmer")), ") is older than 0.5.0, which QuestionR ",
         "needs: install it with install.packages(\"ellmer\") and start the app again.", call. = FALSE)
  calls = list(chat_anthropic = c("system_prompt", "params", "model", "cache", "base_url", "credentials", "echo"),
               chat_openai_compatible = c("base_url", "name", "system_prompt", "credentials", "model", "params",
                                          "api_args", "echo"),
               params = c("temperature", "max_tokens", "reasoning_effort"))
  gone = unlist(purrr::imap(calls, function(args, fn) {
    if (!fn %in% getNamespaceExports("ellmer")) return(fn)
    absent = setdiff(args, names(formals(getExportedValue("ellmer", fn))))
    if (length(absent)) paste0(fn, "(", paste(absent, collapse = ", "), ")")
  }))
  if (length(gone))
    stop("The installed ellmer (", as.character(packageVersion("ellmer")), ") has no ",
         paste(gone, collapse = "; "), ". QuestionR needs ellmer 0.5.0 or a later version that has them: ",
         "install it with install.packages(\"ellmer\") and start the app again.", call. = FALSE)
})


# ---- 3. the code in R/ ------------------------------------------------------

# Every file there defines functions and constants and nothing else, so the order is safe.
purrr::walk(sort(list.files("R", pattern = "[.]R$", full.names = TRUE)), function(f)
  tryCatch(sys.source(f, envir = globalenv()),
           error = function(e) stop("Failed loading ", f, ": ", conditionMessage(e), call. = FALSE)))

# The team's models and the chat's. The chat and the key box read APP_LLM, in the global
#   environment, so the chat's model is put there.
APP_ROLES <- role_models(APP_LLM, APP_ROLE_MODELS, Sys.getenv("QUESTIONR_MODEL"), APP_CALLS)
assign("APP_LLM", utils::modifyList(APP_LLM, list(model = APP_ROLES$interviewer$id)), envir = globalenv())

# The model of a review's calls (the one-model path): APP_LLM's endpoint and model, and APP_CALLS.
APP_MODEL <- questionr_model(APP_LLM, APP_CALLS)

# runApp() evaluates this file in an environment of its own, so the settings R/ reads are put
#   in the global environment, where R/ lives.
list2env(list(APP_MODEL = APP_MODEL, APP_ROLES = APP_ROLES, APP_MAX_PASTE_CHARS = APP_MAX_PASTE_CHARS,
              APP_BATCH_QUESTIONS = APP_BATCH_QUESTIONS, APP_BATCH_CHARS = APP_BATCH_CHARS),
         envir = globalenv())

# Every reflex file parsed now, so one that has lost its shape stops the app here, named; the
#   skills compared with them; and the fields checked.
local({
  check_reflex_files()
  check_skill_files()
  p = fields_problems(APP_FIELDS)
  if (length(p)) stop("APP_FIELDS is not right: ", paste(p, collapse = "; "), call. = FALSE)
})

# Cairo for every PNG: a Linux server with no display has no X11.
options(bitmapType = "cairo")


# ---- 4. state ---------------------------------------------------------------

# One state object, passed to every module. fields holds every field's value and status
#   (R/fields.R); log is the decision log; ev and wr are the last review and the last written
#   items (R/tool_questionr.R).
new_state <- function() reactiveValues(fields = fields_init(APP_FIELDS), log = list(), chat_log = list(),
                                       key_ok = FALSE, results_shown = FALSE, message_key = NULL,
                                       ev = NULL, wr = NULL, wr_items = list(), wr_edits = list())


# ---- 5. layout ---------------------------------------------------------------

ui <- app_shell(
  name = APP_NAME, tagline = APP_TAGLINE,
  logo = APP_LOGO, office = APP_OFFICE,
  source_url = APP_SOURCE_URL, tool = APP_TOOL,
  chat = mod_chat_ui("chat"),
  pages = list(
    nav_panel("Start here", start_page(START_WHAT, START_STEPS_TEXT, mod_key_ui("key"))),
    nav_panel(APP_TAB, mod_questions_ui("questions")),
    nav_panel("Methodology", method_page())))


# ---- 6. server ---------------------------------------------------------------

server <- function(input, output, session) {
  state <- new_state()
  mod_key_server("key", state, check = function(key) check_models(key, unique(purrr::map_chr(APP_ROLES, "id"))))
  mod_fields_server("fields", state, APP_FIELDS)
  mod_chat_server("chat", state, APP_FIELDS, questionr_facts,
                  approved = questionr_approved, summary_extra = questionr_summary, go_to = questionr_go_to)
  mod_questions_server("questions", state)
}


shinyApp(ui, server)

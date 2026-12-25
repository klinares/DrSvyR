# test_chat_turn.R: a message in the docked chat that is the expert's, driven through the app's own
# server with scripted replies: a question with no file, what is kept of it, what reaches a model. No
# model and no network: every request is answered by a mock.
# Run from inside SurvAI/:  Rscript --no-init-file tests/test_chat_turn.R
# NOT covered: anything a browser draws or does.

Sys.unsetenv(c("SURVAI_PROFILE", "ANTHROPIC_API_KEY", "OPENROUTER_API_KEY", "SURVAI_EMBED_API_KEY", "SURVAI_WORK_API_KEY"))
source("tests/load.R")
source("tests/scripted_chat.R")

app <- new.env(parent = globalenv())
sys.source("app.R", envir = app, chdir = FALSE)

strings <- function(x) as.character(unlist(x, use.names = FALSE))
with_stub <- function(name, value, code) {
  had <- exists(name, envir = globalenv(), inherits = FALSE)
  real <- if (had) get(name, envir = globalenv())
  on.exit(if (had) assign(name, real, envir = globalenv()) else rm(list = name, envir = globalenv()))
  assign(name, value, envir = globalenv())
  code
}

# ---- the scripted model -----------------------------------------------------------------------------

KEY <- "not-a-real-key"
ANSWER <- paste0("The variance is approximated by linearization [S1].\n\n{{F:F1}}\n\n",
                 "In R:\n\n```r\nx <- c(1, 2, 3)\nmean(x)\n```")
PLAIN <- "Hello. Ask me about a sample, its weights or a survey file."
seen <- new.env()

plan_reply <- function(route = NULL, reply = "") {
  as.character(jsonlite::toJSON(c(list(
    mode = "lookup", intents = c("formula", "code"), tags = structure(list(), names = character()),
    parts = list(list(question = "variance of the ratio estimator", queries = list("variance ratio estimator simple random sampling"),
                      formula_query = "variance of the ratio estimator", code_query = "svyratio")),
    more_than_four = FALSE, reply = reply), if (!is.null(route)) list(route = route)), auto_unbox = TRUE))
}

# What the mock is to say next: seen$route and seen$reply for the plan.
starts <- function(system, file) startsWith(system, substr(read_md(file.path(PIPELINE_DIR, file)), 1, 60))
system_of <- function(body) paste(purrr::map_chr(body$system, "text"), collapse = "\n")
mock <- function(req) {
  seen$bodies <- c(seen$bodies, list(req$body$data))
  system <- system_of(req$body$data)
  text <- if (starts(system, "rerank.md")) "{\"best\": [\"P1\", \"P2\"]}" else
    if (starts(system, "plan.md")) plan_reply(seen$route, seen$reply %||% "") else ANSWER
  httr2::response_json(body = scripted_body(say(text), 1, "anthropic"))
}
drive <- function(code) httr2::with_mocked_responses(mock, code)
reset <- function() {
  seen$bodies <- list()
  seen$route <- NULL
  seen$reply <- NULL
}
type <- function(session, text) {
  session$setInputs(`chat-chat_user_input` = text)
  session$flushReact()
}
last_entry <- function(state) utils::tail(isolate(state$chat_log), 1L)[[1]]

# ---- 1. a question with no file -----------------------------------------------------------------------

QUESTION <- "What is the variance of the ratio estimator under simple random sampling? Respondent 0012345678 said so."
reset()
drive(shiny::testServer(app$server, {
  session$flushReact()
  type(session, QUESTION)
  ok("1. with no key nothing is asked of a model, and the chat says it needs one",
     !length(seen$bodies) && startsWith(last_entry(state)$text, CHAT_NEEDS_KEY_HAND))
  set_session_key(KEY, session$token)
  before <- analyst_words(state)
  type(session, QUESTION)
  ok("1. a question makes the plan, the re-ranking and the answer, and nothing goes to the interviewer",
     length(seen$bodies) == 3L && is.null(state$chat_calls))
  entry <- last_entry(state)
  ok("1. the answer is in the chat with its formula as MathML, its code and a Copy button, under the tool's styles",
     identical(entry$who, "expert") && identical(entry$text, EXPERT_LOGGED) && grepl("<math", entry$shown) &&
       grepl("survai-code", entry$shown) && grepl("survai-copy", entry$shown) &&
       grepl("class=\"app-tool-survai\"", entry$shown, fixed = TRUE) && grepl("survai-answer", entry$shown))
  who <- purrr::map_chr(state$chat_log, "who")
  ok("1. the question is logged as a question, not as the analyst's words about the survey",
     "question" %in% who && identical(analyst_words(state), before))
}))
sent <- strings(seen$bodies)
ok("1. the typed question reached the model through the gate: the long number did not",
   any(grepl("variance of the ratio estimator under simple random sampling", sent, fixed = TRUE)) &&
     !any(grepl("0012345678", sent, fixed = TRUE)) && any(grepl("[removed]", sent, fixed = TRUE)))

reset()
drive(shiny::testServer(app$server, {
  session$flushReact()
  set_session_key(KEY, session$token)
  seen$reply <- PLAIN
  type(session, "hello")
  ok("2. a plain reply is shown as text, with one request and no search",
     identical(last_entry(state)$text, PLAIN) && length(seen$bodies) == 1L)
  seen$reply <- NULL
  type(session, "How is the variance of a ratio estimator found?")
  type(session, "And under stratified sampling?")
  follow <- strings(utils::tail(seen$bodies, 1L))
  ok("2. a follow-up carries the earlier question and answer",
     any(grepl("How is the variance of a ratio estimator found?", follow, fixed = TRUE)) &&
       any(grepl("Earlier answer:", follow, fixed = TRUE)))
  asked <- length(seen$bodies)
  type(session, strrep("a ", MESSAGE_MAX_CHARS))
  ok("2. a message too long is refused with no call",
     grepl("too long", last_entry(state)$text) && length(seen$bodies) == asked)
}))

reset()
logged <- character()
drive(shiny::testServer(app$server, {
  session$flushReact()
  set_session_key(KEY, session$token)
  type(session, "A second session asks about weights.")
  ok("3. two sessions stay apart: the second carries no earlier turn",
     !any(grepl("ratio estimator found", strings(seen$bodies), fixed = TRUE)) &&
       !any(grepl("Earlier question:", strings(seen$bodies), fixed = TRUE)))
  withCallingHandlers(
    with_stub("answer_view", function(r) stop("secretrow123 ", KEY), type(session, "What is raking?")),
    message = function(m) { logged <<- c(logged, conditionMessage(m)); invokeRestart("muffleMessage") })
  ok("3. an R error shows only the fixed sentence", identical(last_entry(state)$text, EXPERT_FAILED))
  ok("3. neither the error's words nor the key reach the chat or the log",
     !any(grepl("secretrow123", c(strings(state$chat_log), logged), fixed = TRUE)) &&
       !any(grepl(KEY, c(strings(state$chat_log), logged), fixed = TRUE)) && any(grepl("ExpeRt: simpleError", logged)))
}))

cat("All checks passed.\n")

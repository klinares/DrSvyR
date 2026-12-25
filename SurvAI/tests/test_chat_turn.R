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
SUMMARY <- "## 1. Survey at a glance\nA stratified sample of households (p. 1)."
PLAIN <- "Hello. Ask me about a sample, its weights or a survey file."
seen <- new.env()

plan_reply <- function(route = NULL, reply = "") {
  as.character(jsonlite::toJSON(c(list(
    mode = "lookup", intents = c("formula", "code"), tags = structure(list(), names = character()),
    parts = list(list(question = "variance of the ratio estimator", queries = list("variance ratio estimator simple random sampling"),
                      formula_query = "variance of the ratio estimator", code_query = "svyratio")),
    more_than_four = FALSE, reply = reply), if (!is.null(route)) list(route = route)), auto_unbox = TRUE))
}

# What the mock is to say next: seen$route and seen$reply for the plan, seen$roles the queue for the
# postdoc, the reader and the faculty (whose chats go to SCRIPTED_URL, as scripted_chat.R makes them).
starts <- function(system, file) startsWith(system, substr(read_md(file.path(PIPELINE_DIR, file)), 1, 60))
system_of <- function(body) paste(purrr::map_chr(body$system, "text"), collapse = "\n")
mock <- function(req) {
  if (startsWith(req$url, SCRIPTED_URL)) {
    seen$used <- seen$used + 1L
    seen$role_bodies <- c(seen$role_bodies, list(req$body$data))
    stopifnot("a role's reply is left" = seen$used <= length(seen$roles))
    return(httr2::response_json(body = scripted_body(seen$roles[[seen$used]], seen$used, "openai")))
  }
  system <- system_of(req$body$data)
  if (grepl("REPLY FORMAT", system, fixed = TRUE)) {
    seen$interviewer <- seen$interviewer + 1L
    return(httr2::response_json(body = scripted_body(say("{\"type\": \"cannot\", \"text\": \"Noted.\"}"), 1, "anthropic")))
  }
  seen$bodies <- c(seen$bodies, list(req$body$data))
  if (isTRUE(seen$fail_plan) && starts(system, "plan.md")) return(httr2::response(status_code = 400))
  text <- if (starts(system, "rerank.md")) "{\"best\": [\"P1\", \"P2\"]}" else
    if (starts(system, "plan.md")) plan_reply(seen$route, seen$reply %||% "") else
    if (grepl(substr(read_md(file.path(PIPELINE_DIR, "report.md")), 1, 60), system, fixed = TRUE)) SUMMARY else ANSWER
  httr2::response_json(body = scripted_body(say(text), 1, "anthropic"))
}
drive <- function(code) httr2::with_mocked_responses(mock, code)
source("tests/contract.R")
# The pattern test_voice.R reads the store's text with.
invisible(lapply(Filter(function(e) is.call(e) && identical(e[[1]], as.name("<-")) && identical(e[[2]], as.name("VOICE_STORE")),
                        as.list(parse("tests/test_voice.R"))), eval, envir = globalenv()))
named <- function(x) unlist(regmatches(enc2utf8(as.character(x)), gregexpr(VOICE_STORE, enc2utf8(as.character(x)), perl = TRUE)))
reset <- function() {
  seen$bodies <- list()
  seen$route <- NULL
  seen$reply <- NULL
  seen$fail_plan <- FALSE
  seen$roles <- list()
  seen$role_bodies <- list()
  seen$used <- 0L
  seen$interviewer <- 0L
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
  ok("1. the fields and the data boxes got nothing from the question",
     all(purrr::map_lgl(state$fields, function(s) identical(s$status, "empty"))) && length(state$files) == 1L)
  paper <- paste(readLines(output$`tool-answers`, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  ok("1. the answers on paper hold the formula, the code and the limits, and neither the number nor the key, and name no source",
     grepl("<math", paper) && grepl("survai-code", paper) && grepl("does not see or run your data", paper) &&
       !grepl("0012345678", paper, fixed = TRUE) && !grepl(KEY, paper, fixed = TRUE) && !length(named(paper)))
  typed <- tempfile(fileext = ".html")
  conversation_html(typed, list(list(who = "you", text = paste("My key is", KEY))), session$token)
  written <- paste(readLines(typed, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  ok("1. the paper has the key taken out of a turn's text",
     grepl("My key is [key]", written, fixed = TRUE) && !grepl(KEY, written, fixed = TRUE))
  ok("1. one copy of the library", length(ls(STORE_CACHE)) == 1L)
}))
sent <- strings(seen$bodies)
ok("1. no request of the question names a source", !length(named(sent)))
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
  with_stub("call_model", function(...) stop("refused for ", KEY), {
    seen$bodies <- list()
    type(session, "Is a finite population correction needed?")
  })
  ok("3. an error from the call is shown with the key taken out",
     grepl("refused for [key]", last_entry(state)$shown, fixed = TRUE) && !grepl(KEY, last_entry(state)$shown, fixed = TRUE))
  withCallingHandlers(
    with_stub("answer_view", function(r) stop("secretrow123 ", KEY), type(session, "What is raking?")),
    message = function(m) { logged <<- c(logged, conditionMessage(m)); invokeRestart("muffleMessage") })
  ok("3. an R error shows only the fixed sentence", identical(last_entry(state)$text, EXPERT_FAILED))
  ok("3. neither the error's words nor the key reach the chat or the log",
     !any(grepl("secretrow123", c(strings(state$chat_log), logged), fixed = TRUE)) &&
       !any(grepl(KEY, c(strings(state$chat_log), logged), fixed = TRUE)) && any(grepl("ExpeRt: simpleError", logged)))
}))

# ---- 4. with a file: one plan call says what the message wants ----------------------------------------

# Forty-odd schools with four labelled items; a column of identifiers and every category label are
# planted with ZQX, and none of them may be in a request of the expert's.
data(api, package = "survey")
items <- apiclus1
codes <- c("ZQXVERY" = 1, "ZQXSOME" = 2, "ZQXLITTLE" = 3, "ZQXNOT" = 4)
purrr::iwalk(c(item_a = 1L, item_b = 2L, item_c = 3L, item_d = 5L), function(step, name) {
  items[[name]] <<- haven::labelled(as.numeric((seq_len(nrow(items)) * step) %/% 3L %% 4L + 1L), codes)
})
items$person <- sprintf("ZQXWHO%03d", seq_len(nrow(items)))
columns <- paste0("item_", c("a", "b", "c", "d"))

reader <- function(picked) list(say_tools(list_columns = list()), say("Read."),
  say_reply(list(columns = as.list(picked), stat = "", event = "", by = "", domain = list(),
                 reasons = as.list(paste("Asked for as", picked, recycle0 = TRUE)), question = "")))
asked_of_library <- "variance estimation when the sample design is not documented"
cited <- library_ref(store_search(store_open(), asked_of_library, store_design_facts(NULL), k = ROLE_PASSAGES)$passage_id[1])
none <- list()
assumed <- list(
  sampling = "probability", weight = "pw", weight_sums_to = "population", strata = none, cluster = list("dnum"),
  nest = FALSE, fpc = none, replicate_weights = FALSE, variance_method = "taylor_wr",
  documented = list(n_cases = "", n_strata = "", n_clusters = ""),
  answers = list(all_taken = "not_known", no_design_documented = "not_known", weight_only_reason = ""),
  evidence = list(n_cases = none, n_strata = none, n_clusters = none, all_taken = none,
                  no_design_documented = none, weight_only_reason = none),
  passages = list(cited), report_chunks = none,
  reasons = list("The weight pw and the cluster dnum are assumed from the file."), questions = none)
postdoc <- list(say_tools(search_library = list(query = asked_of_library)), say("I have what I need."), say_reply(assumed))
verdict <- list(say("Checked."), say_reply(list(decision = "approve", bias = "The design follows the file.",
  variance = "The margin of error is honest.", weight_only = "not_applicable", issues = none, cited = none)))
interpretation <- list(say("See the table."))

live_app <- function(code) {
  roles <- scripted_chat(list())
  # testServer() takes its code as written, so it is put into the call.
  run <- bquote(shiny::testServer(app$server, .(substitute(code))))
  with_stub("make_chat_live", function(key, profile = MODEL_PROFILE) roles$make_chat,
            drive(eval(run, globalenv())))
}
# What the key box does for a pasted key that the check accepted.
paste_key <- function(state, session) {
  set_session_key(KEY, session$token)
  state$key_ok <- TRUE
}
use_items <- function(state, session) {
  state$files <- c(state$files, list(items = items))
  field_set(state, APP_FIELDS, "data", "items", by = "analyst")
  session$flushReact()
}
plans <- function() sum(purrr::map_lgl(seen$bodies, function(b) starts(system_of(b), "plan.md")))
turns_of_clock <- function(session, n) purrr::walk(seq_len(n), function(i) session$elapse(PANEL_STEP_MS + 50))
snapshot <- function(state) list(isolate(state$fields), isolate(state$run$estimates),
                                 isolate(approval_holds(state, APP_FIELDS, "plan")))

reset()
live_app({
  session$flushReact()
  paste_key(state, session)
  type(session, "A question about ZQXWHO007 before any file.")
  use_items(state, session)
  seen$bodies <- list()
  seen$route <- "question"
  type(session, "How do I read a clustered design?")
  ok("4. a question with a file makes one plan call, answers, and reads no goal",
     plans() == 1L && length(seen$bodies) == 3L && !length(seen$role_bodies) && seen$interviewer == 0L &&
       identical(last_entry(state)$who, "expert") && is.null(fld_now(state, "variable")))
  first <- strings(seen$bodies)
  ok("4. the expert is told the columns of the file and what was found about its design",
     any(grepl("Columns in the file (name: label)", first, fixed = TRUE)) && any(grepl("item_a", first, fixed = TRUE)) &&
       any(grepl("Weight candidates", first, fixed = TRUE)) && !any(grepl("Counted in the file", first, fixed = TRUE)))
  ok("4. a name typed before the file was loaded is cleaned from the follow-up",
     any(grepl("before any file", first, fixed = TRUE)) && !any(grepl("ZQXWHO007", first, fixed = TRUE)))

  seen$bodies <- list()
  seen$route <- "estimate"
  seen$roles <- c(reader(columns), postdoc, verdict, interpretation, verdict)
  type(session, "How did people answer the four items?")
  ok("4. a goal makes one plan call, then the reader picks the columns",
     plans() == 1L && length(seen$bodies) == 1L && identical(fld_columns(fld_now(state, "variable")), columns))
  turns_of_clock(session, 6)
  summaries <- purrr::keep(purrr::map_chr(state$chat_log, function(m) paste(m$text, collapse = " ")), startsWith, SUMMARY_HEAD)
  ok("4. the postdoc proposes, one summary is shown, and nothing is estimated before Approve",
     length(summaries) == 1L && is.null(state$run$estimates) && identical(field_slot(state, "weight")$status, "proposed"))
  session$setInputs(`chat-approve` = 1)
  session$flushReact()
  turns_of_clock(session, 8)
  ok("4. one Approve gives the estimates", nrow(state$run$estimates) == 16L)
  ok("4. the expert holds the conversation until Start over, which clears it",
     !is.null(session$userData$expert$context))

  was <- snapshot(state)
  seen$bodies <- list()
  seen$route <- "question"
  type(session, "What does the margin of error mean?")
  ok("4. a question after the results is answered and leaves fields, approval and estimates as they were",
     identical(last_entry(state)$who, "expert") && identical(snapshot(state), was) && plans() == 1L && seen$interviewer == 0L)
  seen$route <- "fields"
  type(session, "the weight is pw")
  ok("4. a value goes to the interviewer", seen$interviewer == 1L && plans() == 2L)
  session$setInputs(`chat-restart` = 1)
  session$flushReact()
  session$setInputs(`chat-restart_yes` = 1)
  session$flushReact()
  ok("4. after Start over the expert remembers nothing", is.null(session$userData$expert$context))
})
ok("4. no planted value or category label is in any request of the expert's",
   !any(grepl("ZQX", strings(seen$bodies), fixed = TRUE)))

reset()
live_app({
  session$flushReact()
  paste_key(state, session)
  use_items(state, session)
  seen$fail_plan <- TRUE
  seen$roles <- reader(character())
  type(session, "Tell me something.")
  ok("5. a plan that fails leaves the message to the goal reader, and with no goal to the interviewer",
     length(seen$role_bodies) == 3L && seen$interviewer == 1L)
  seen$fail_plan <- FALSE
  seen$bodies <- list()
  seen$route <- "estimate"
  seen$roles <- c(seen$roles, reader(character()))
  type(session, "Is my design sensible")
  ok("5. a goal reader that finds nothing to estimate: the message is answered as a question, with one plan call",
     plans() == 1L && identical(last_entry(state)$who, "expert") && seen$interviewer == 1L && is.null(fld_now(state, "variable")))
})

# ---- 6. the one report box ----------------------------------------------------------------------------

stopifnot("a zip program is needed to write the Word fixture" = nzchar(Sys.which("zip")))
word_file <- function(text) {
  d <- tempfile(); dir.create(file.path(d, "word"), recursive = TRUE)
  writeLines(paste0('<?xml version="1.0"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>',
                    paste0("<w:p><w:r><w:t>", text, "</w:t></w:r></w:p>", collapse = ""), "</w:body></w:document>"),
             file.path(d, "word", "document.xml"))
  old <- setwd(d); on.exit(setwd(old))
  utils::zip(file.path(d, "r.docx"), "word/document.xml", flags = "-q")
  file.path(d, "r.docx")
}
upload <- function(session, path, name) {
  session$setInputs(`tool-upload_report` = data.frame(name = name, size = file.size(path), type = "", datapath = path))
  session$flushReact()
}
has <- function(x, words) any(grepl(words, strings(x), fixed = TRUE))

reset()
live_app({
  session$flushReact()
  paste_key(state, session)
  upload(session, word_file(c("Sample design", "The sample holds 12500000 households in strata.")), "first.docx")
  offered <- purrr::keep(state$chat_log, function(m) REPORT_ASK %in% m$suggestions)
  ok("6. an upload makes no request, keeps the pages and the chunks, and offers the summary",
     !length(seen$bodies) && length(offered) == 1L && !is.null(state$report_pages[["first.docx"]]) &&
       nrow(fld_chunks(state)) > 0L)
  type(session, "What does the report say about the strata?")
  ok("6. a question about a report with no summary carries passages of it",
     has(seen$bodies, "Passages of it that match the question:") && has(seen$bodies, "12500000 households"))
  seen$bodies <- list()
  type(session, REPORT_ASK)
  ok("6. the offered words make the summary, and the report's own totals reach the model",
     length(seen$bodies) == 1L && has(seen$bodies, "12500000") && identical(last_entry(state)$who, "expert") &&
       grepl("Summary of", last_entry(state)$shown))
  seen$bodies <- list()
  type(session, "How large is the sample?")
  ok("6. a follow-up is given the summary", has(seen$bodies, "Its summary:"))
  upload(session, word_file("A second survey of schools."), "second.docx")
  seen$bodies <- list()
  type(session, "How large is the sample?")
  ok("6. a second report drops the first one's summary", !has(seen$bodies, "Its summary:"))
  type(session, "Please summarize the report")
  seen$bodies <- list()
  field_set(state, APP_FIELDS, "report", FLD_NO_REPORT, by = "analyst")
  type(session, "How large is the sample?")
  ok("6. with no technical report the summary is dropped", !has(seen$bodies, "Its summary:") && !has(seen$bodies, "second.docx"))
  seen$bodies <- list()
  type(session, REPORT_ASK)
  ok("6. asked for with no report, it says where the box is, with no call",
     identical(last_entry(state)$text, EXPERT_NO_REPORT) && !length(seen$bodies))
  upload(session, word_file(rep(strrep("x", 200000), 5)), "long.docx")
  type(session, REPORT_ASK)
  ok("6. a report of more than four parts is refused with no call",
     identical(last_entry(state)$text, EXPERT_LONG_REPORT) && !length(seen$bodies))
})

cat("All checks passed.\n")

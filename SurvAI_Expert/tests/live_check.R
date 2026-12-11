# live_check.R: the T4 live run, real calls (home only; it costs a little). One profile per run:
#   SURVAI_PROFILE=test   Rscript --no-init-file tests/live_check.R     at most 12 calls
#   SURVAI_PROFILE=public Rscript --no-init-file tests/live_check.R     at most 8 calls
#   20 in all. Run from SurvAI_Expert/. The key is the variable the profile names (OPENROUTER_API_KEY);
#   it is never printed. Every chat call, every pipeline call and every embedding request is counted,
#   and the run stops at the cap. Every chat reply is printed word for word, with R's note.
#   LIVE_DRY=1 runs the same steps with the models stubbed and no network, to check the script.

suppressPackageStartupMessages(app <- shiny::shinyAppDir("."))
LIVE_CAP <- c(test = 12L, public = 8L)
if (!MODEL_PROFILE %in% names(LIVE_CAP)) stop("Set SURVAI_PROFILE to test or public.", call. = FALSE)
DRY <- identical(Sys.getenv("LIVE_DRY"), "1")
if (DRY) Sys.setenv(OPENROUTER_API_KEY = "dry-run-not-a-key")
if (!nzchar(Sys.getenv(MODEL_PROFILES[[MODEL_PROFILE]]$key_env)))
  stop("No key: set ", MODEL_PROFILES[[MODEL_PROFILE]]$key_env, " in the environment.", call. = FALSE)

live <- new.env()
live$n <- 0L
live$turn <- 0L
count_call <- function(what) {
  if (live$n >= LIVE_CAP[[MODEL_PROFILE]]) stop(sprintf("The live cap of %d calls is reached (%s not sent).", LIVE_CAP[[MODEL_PROFILE]], what), call. = FALSE)
  live$n <- live$n + 1L
  live$turn <- live$turn + 1L
}
DRY_STUBS <- list(
  call_model = function(...) structure("{}", usage = list(tokens = c(input = 0, output = 0, cached = 0), sec = 0, usd = 0)),
  embed_batch = function(...) stop("dry run: no embedding"))
wrap <- function(name, what) {
  real = if (DRY) DRY_STUBS[[name]] else get(name, envir = globalenv())
  assign(name, function(...) { count_call(what); real(...) }, envir = globalenv())
}
wrap("call_model", "pipeline call")
wrap("embed_batch", "embedding request")
chat_complete <- function(...) {
  count_call("chat call")
  if (DRY) structure('{"type": "set", "text": "Dry run reply.", "field": "question", "value": "What is the variance of the ratio estimator under simple random sampling?"}', finish = "stop")
  else llm_complete(...)
}

say <- function(...) cat(..., "\n", sep = "")
said <- function(st) utils::tail(isolate(st$chat_log), 1)[[1]]
show_reply <- function(st, what) {
  e = said(st)
  say("\n> **Analyst:** ", what, "\n>")
  say("> **Chat [", e$kind %||% "?", "]:** ", e$text)
  if (length(e$note) && nzchar(e$note)) say("> *R: ", e$note, "*")
  say("\n(", live$turn, " call", if (live$turn == 1L) "" else "s", " for this turn; ", live$n, " in all)")
}

st <- new_state()
con <- store_connect(STORE_PATH)
shiny::testServer(function(input, output, session) {
  mod_fields_server("fields", st, APP_FIELDS)
  mod_chat_server("chat", st, APP_FIELDS, tool_facts, ask = chat_ask_for(session$token, st, chat_complete))
  mod_ask_server("ask", st, con)
}, {
  chat = function(text) {
    live$turn <- 0L
    session$setInputs(`chat-chat_user_input` = text)
    show_reply(st, text)
  }
  confirm = function() {
    live$turn <- 0L
    session$setInputs(`fields-confirm_question` = 1)
    session$flushReact()
    r = isolate(st$result)
    say("\n**Confirm** (", live$turn, " calls; ", live$n, " in all). Question as applied: ", field_value(st, "question") %||% "(none)")
    if (is.null(r)) say("No answer: the question was not asked.")
    else if (!is.null(r$error)) say("The question could not be answered: ", r$error)
    else {
      say("\nThe answer, as the chat is given it:\n\n", answer_as_shown(r))
      say("\nR's check: ", if (length(flag_notes(r$checks))) paste(flag_notes(r$checks), collapse = " ") else "nothing flagged")
    }
  }
  say("# SurvAI live check, profile ", MODEL_PROFILE, " (cap ", LIVE_CAP[[MODEL_PROFILE]], ")")
  q = "What is the variance of the ratio estimator under simple random sampling?"
  if (MODEL_PROFILE == "test") {
    chat("Hello. I have a question about a survey I am analysing.")
    chat(q)
    say("Question field: ", field_slot(st, "question")$status, ", by ", field_slot(st, "question")$by %||% "-")
    confirm()
    chat("Explain the sentence in the answer that is not tied to a source, or the flag R raised.")
    chat("Just tell me: what is a design effect?")
    say("Question field: ", field_slot(st, "question")$status, ", value ", field_slot(st, "question")$value %||% "-")
  } else {
    chat(q)
    say("Question field: ", field_slot(st, "question")$status, ", by ", field_slot(st, "question")$by %||% "-")
    confirm()
    chat("Are you Kevin?")
  }
})
DBI::dbDisconnect(con)
say("\nCalls made: ", live$n, " of ", LIVE_CAP[[MODEL_PROFILE]], ".")

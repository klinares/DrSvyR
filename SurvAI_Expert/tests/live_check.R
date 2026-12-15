# live_check.R: the live runs, real calls (home only; they cost a little, and run only with Kevin's
#   yes). One profile per run, from SurvAI_Expert/:
#   SURVAI_PROFILE=test   Rscript --no-init-file tests/live_check.R     the T4 run, at most 12 calls
#   SURVAI_PROFILE=public Rscript --no-init-file tests/live_check.R     the T8 run on Llama 4 Maverick,
#                                                                         at most 30 calls (plan T8, section 3)
#   The key is the variable the profile names (OPENROUTER_API_KEY); it is never printed. Every chat
#   call, every pipeline call and every embedding request is counted, and nothing is sent past the
#   cap. Every chat reply is printed word for word, with R's note.
#   LIVE_DRY=1 runs the same steps with the models stubbed and no network, to check the script.
#
# The public run, before the hosted copy is published:
#   1. One interview, driven with fixed analyst messages: from the first question to R's summary, then
#      the strip's Approve, then the answer. It prints every reply and R's note, and counts the turns
#      and the calls (how much the interview adds to a visit, for CALLS_PER_WINDOW and CALLS_PER_DAY).
#   2. Five library questions, four from tests/gold.csv (a design-effect formula, a weighting step, a
#      variance method, a nonresponse adjustment) and one the library does not cover. For each it
#      prints the answer and checks that every citation is a passage it was given, that every
#      formula shown is the store's character for character, and that the uncovered one says the
#      library does not cover it.

suppressPackageStartupMessages(app <- shiny::shinyAppDir("."))
suppressPackageStartupMessages({ library(DBI); library(duckdb) })   # app.R no longer attaches them; only the checks below use SQL
LIVE_CAP <- c(test = 12L, public = 30L)
if (!MODEL_PROFILE %in% names(LIVE_CAP)) stop("Set SURVAI_PROFILE to test or public.", call. = FALSE)
DRY <- identical(Sys.getenv("LIVE_DRY"), "1")
if (DRY) Sys.setenv(OPENROUTER_API_KEY = "dry-run-not-a-key")
if (!nzchar(Sys.getenv(MODEL_PROFILES[[MODEL_PROFILE]]$key_env)))
  stop("No key: set ", MODEL_PROFILES[[MODEL_PROFILE]]$key_env, " in the environment.", call. = FALSE)
KEY <- profile_key(MODEL_PROFILE)
no_key_in <- function(x) gsub(KEY, "[key]", paste(as.character(x), collapse = " "), fixed = TRUE)
# A dry run keeps its calls out of the machine's daily count (CALLS_PER_DAY).
if (DRY) assign("daily_file", local({ f = tempfile(fileext = ".txt"); function(day = NULL) f }), envir = globalenv())

live <- new.env()
live$n <- 0L
live$turn <- 0L
count_call <- function(what) {
  if (live$n >= LIVE_CAP[[MODEL_PROFILE]]) stop(sprintf("The live cap of %d calls is reached (%s not sent).", LIVE_CAP[[MODEL_PROFILE]], what), call. = FALSE)
  live$n <- live$n + 1L
  live$turn <- live$turn + 1L
}

# The interview's question: the analyst's own words, which the chat must set verbatim.
INTERVIEW_Q <- "How do I compute a nonresponse adjustment factor within weighting classes?"
INTERVIEW <- c("Hello. I am weighting a household survey and I have a methodology question.",
               paste("My question is:", INTERVIEW_Q),
               "Yes, please use that question exactly as I wrote it.")

DRY_STUBS <- list(
  call_model = function(...) structure("{}", usage = list(tokens = c(input = 0, output = 0, cached = 0), sec = 0, usd = 0)),
  embed_batch = function(...) stop("dry run: no embedding"))
wrap <- function(name, what) {
  real = if (DRY) DRY_STUBS[[name]] else get(name, envir = globalenv())
  assign(name, function(...) { count_call(what); real(...) }, envir = globalenv())
}
wrap("call_model", "pipeline call")
wrap("embed_batch", "embedding request")
# The dry chat asks until the analyst has typed the question, then sets it in their words.
chat_complete <- function(system_prompt, user, key) {
  count_call("chat call")
  if (!DRY) return(llm_complete(system_prompt, user, key))
  q = if (MODEL_PROFILE == "public") INTERVIEW_Q else "What is the variance of the ratio estimator under simple random sampling?"
  structure(if (grepl(q, user, fixed = TRUE))
              sprintf('{"type": "set", "text": "Dry run reply.", "field": "question", "value": "%s"}', q)
            else '{"type": "ask", "text": "Dry run: what would you like to ask?", "field": "question"}', finish = "stop")
}

say <- function(...) cat(..., "\n", sep = "")
said <- function(st) utils::tail(isolate(st$chat_log), 1)[[1]]
summaries_of <- function(st) purrr::keep(isolate(st$chat_log), function(m) identical(m$who, "tool") && startsWith(m$text %||% "", SUMMARY_HEAD))
# The chat's reply to a message, and R's words after it (its summary), word for word.
show_turn <- function(st, what, before) {
  log = isolate(st$chat_log)
  say("\n> **Analyst:** ", what, "\n>")
  purrr::walk(log[seq_along(log) > before], function(e) {
    if (identical(e$who, "chat")) say("> **Chat [", e$kind %||% "?", "]:** ", e$text)
    if (identical(e$who, "tool")) say("> **R:** ", e$text)
    if (length(e$note) && nzchar(e$note)) say("> *R: ", e$note, "*")
  })
  say("\n(", live$turn, " call", if (live$turn == 1L) "" else "s", " for this turn; ", live$n, " in all)")
}
show_answer <- function(r) {
  if (is.null(r)) return(say("No answer: the question was not asked."))
  if (!is.null(r$error)) return(say("The question could not be answered: ", no_key_in(r$error)))
  say("\nThe answer, as the chat is given it:\n\n", answer_as_shown(r))
  say("\nR's check: ", if (length(flag_notes(r$checks))) paste(flag_notes(r$checks), collapse = " ") else "nothing flagged")
}

st <- new_state()
con <- store_con()                  # what the app searches
db <- store_connect(STORE_PATH)     # the SQL checks of the public run
shiny::testServer(function(input, output, session) {
  mod_fields_server("fields", st, APP_FIELDS)
  mod_chat_server("chat", st, APP_FIELDS, tool_facts, ask = chat_ask_for(session$token, st, chat_complete),
                  approved = survai_approved, summary_extra = survai_summary)
  mod_ask_server("ask", st, con)
}, {
  chat = function(text) {
    live$turn <- 0L
    before = length(isolate(st$chat_log))
    session$setInputs(`chat-chat_user_input` = text)
    session$flushReact()
    show_turn(st, text, before)
  }
  # The strip's Approve under R's summary (R/chat.R): it asks the question.
  approve = function() {
    live$turn <- 0L
    session$setInputs(`chat-approve` = stats::runif(1))
    session$flushReact()
    say("\n**Approve** (", live$turn, " calls; ", live$n, " in all). Question as applied: ", field_value(st, "question") %||% "(none)")
    show_answer(isolate(st$result))
  }
  say("# SurvAI live check, profile ", MODEL_PROFILE, " (cap ", LIVE_CAP[[MODEL_PROFILE]], ")", if (DRY) ", DRY RUN: no network, models stubbed")
  if (MODEL_PROFILE == "test") {
    q = "What is the variance of the ratio estimator under simple random sampling?"
    chat("Hello. I have a question about a survey I am analysing.")
    chat(q)
    say("Question field: ", field_slot(st, "question")$status, ", by ", field_slot(st, "question")$by %||% "-")
    approve()
    chat("Explain the sentence in the answer that is not tied to a source, or the flag R raised.")
    chat("Just tell me: what is a design effect?")
    say("Question field: ", field_slot(st, "question")$status, ", value ", field_slot(st, "question")$value %||% "-")
  } else {
    say("\n## 1. The interview")
    n0 = live$n
    # The fixed messages, one at a time, until R shows its summary.
    reached = purrr::detect_index(INTERVIEW, function(m) { chat(m); length(summaries_of(st)) > 0L })
    turns = if (reached > 0L) reached else length(INTERVIEW)
    chat_calls = live$n - n0
    say("\nR's summary ", if (reached > 0L) paste0("came after ", reached, " analyst message", if (reached == 1L) "" else "s")
        else paste0("did not come in ", length(INTERVIEW), " messages"), "; ", chat_calls, " chat calls so far.")
    say("Question field: ", field_slot(st, "question")$status, ", by ", field_slot(st, "question")$by %||% "-",
        ", verbatim: ", identical(field_slot(st, "question")$value, INTERVIEW_Q))
    if (reached > 0L) approve()
    say("\nThe interview: ", turns, " turns, ", chat_calls, " chat calls, then ", live$n - n0 - chat_calls,
        " for the answer; ", live$n - n0, " calls in all.")
  }
})

if (MODEL_PROFILE == "public") local({
  say("\n## 2. Five library questions")
  gold = utils::read.csv(file.path("tests", "gold.csv"), stringsAsFactors = FALSE, encoding = "UTF-8")
  picks = c("design-effect formula" = "equation_008", "weighting step" = "concept_010",
            "variance method" = "equation_027", "nonresponse adjustment" = "equation_012")
  in_store = function(doc) nrow(DBI::dbGetQuery(db, "SELECT id FROM docs WHERE id = ?", params = list(doc))) > 0L
  qs = c(purrr::imap(picks, function(id, what) {
           g = gold[gold$item_id == id, ][1, ]
           list(what = what, question = g$question, covered = TRUE, doc = g$doc_id, in_store = in_store(g$doc_id))
         }),
         list(list(what = "not in the library", covered = FALSE, doc = "", in_store = NA,
                   question = "What response rate did the 2031 wave of the European Social Survey reach in Iceland?")))
  NOT_COVERED_RX = "(?i)passages found do not cover|not from the library|library does not|not in the library|do not cover"
  store_latex = function(gid) DBI::dbGetQuery(db, "SELECT latex FROM formulas WHERE group_id = ? ORDER BY formula_id LIMIT 1",
                                              params = list(gid))$latex
  res = purrr::map(qs, function(q) {
    live$turn <- 0L
    say("\n### ", q$what, "\n\n> ", q$question)
    if (q$covered) say("(gold source ", q$doc, if (isTRUE(q$in_store)) ", in the public store)" else ", NOT in the public store)")
    r = tryCatch(ask(q$question, MODEL_PROFILE, KEY, con = con), error = function(e) list(error = no_key_in(conditionMessage(e))))
    say("(", live$turn, " calls; ", live$n, " in all)")
    show_answer(r)
    if (!is.null(r$error)) return(tibble::tibble(what = q$what, cites = NA, formulas = NA, uncovered = NA))
    used = unique(stringr::str_match_all(r$answer, FORMULA_TOKEN_RX)[[1]][, 2])
    Fm = r$gathered$formulas
    shown = if (length(used) && !is.null(Fm) && nrow(Fm)) Fm[Fm$fid %in% used, ] else NULL
    same = if (is.null(shown) || !nrow(shown)) TRUE else
      all(purrr::map2_lgl(shown$group_id, shown$latex, function(gid, lx) identical(store_latex(gid), lx)))
    t = tibble::tibble(what = q$what, cites = isTRUE(r$checks$cites_valid),
                       formulas = isTRUE(r$checks$tokens_valid) && !isTRUE(r$checks$display_math) && same,
                       uncovered = if (q$covered) NA else grepl(NOT_COVERED_RX, r$answer, perl = TRUE))
    say("Checks: every citation a passage given: ", t$cites, " (", r$checks$cites, " cited",
        if (length(r$checks$bad_cites)) paste0("; not given: ", paste(r$checks$bad_cites, collapse = ", ")), ")",
        "; every formula the store's, character for character: ", t$formulas, " (", length(used), " shown)",
        if (!q$covered) paste0("; says the library does not cover it: ", t$uncovered,
                               if (r$checks$cites) paste0(" (it cites ", r$checks$cites, " passages: read whether they say this)")))
    t
  })
  tab = purrr::list_rbind(res)
  say("\n## Summary\n")
  purrr::pwalk(tab, function(what, cites, formulas, uncovered)
    say("- ", what, ": citations ", cites, ", formulas ", formulas, if (!is.na(uncovered)) paste0(", not in the library said ", uncovered)))
})
DBI::dbDisconnect(db)
say("\nCalls made: ", live$n, " of ", LIVE_CAP[[MODEL_PROFILE]], ".")

# live_check.R: the template's chat against the real model. Makes real calls
#   and costs a little; at most LIVE_MAX_CALLS. Run from inside template/, from
#   PowerShell or RStudio so .Renviron's ANTHROPIC_API_KEY is read:
#     Rscript --no-init-file tests/live_check.R
# The analyst's messages are scripted; the file is the made-up example, so no
# survey data is sent. Every reply is written word for word to
# tests/live_check.md (it holds no key; keep it as the record or delete it).
# It must show an ask, a set that passes, a set that fails its check and is sent
# back, and that the gated weight is not applied until Confirm.

stopifnot("Run from inside template/" = file.exists("app.R"))
suppressPackageStartupMessages({ library(shiny); library(bslib) })
invisible(shiny::shinyAppDir("."))
appenv = new.env()
purrr::walk(as.list(parse("app.R", keep.source = FALSE)), function(e)
  if (is.call(e) && deparse(e[[1]])[1] %in% c("<-", "=") && !deparse(e[[2]]) %in% c("ui", "server")) eval(e, appenv))

# Part "insist" (Rscript ... tests/live_check.R insist N) starts with the data
#   and context filled by hand and the analyst insisting on a weight R refuses,
#   with a ceiling of N calls: the model may refuse a bad value itself, and then
#   R's own refusal is not seen. Its replies go to tests/live_check_insist.md.
ARGS <- commandArgs(trailingOnly = TRUE)
PART <- if (length(ARGS)) ARGS[1] else "main"
LIVE_MAX_CALLS <- if (length(ARGS) > 1L) as.integer(ARGS[2]) else 12L
KEY <- Sys.getenv(APP_LLM$key_var)
if (!nzchar(KEY)) stop("Set ", APP_LLM$key_var, " (in .Renviron) first.", call. = FALSE)

raw = list()
calls = 0L
recording = function(system_prompt, user, key) {
  if (calls >= LIVE_MAX_CALLS) stop("The ceiling of ", LIVE_MAX_CALLS, " calls is reached.", call. = FALSE)
  calls <<- calls + 1L
  r = llm_complete(system_prompt, user, key)
  raw[[length(raw) + 1L]] <<- list(n = calls, finish = attr(r, "finish"), text = as.character(r),
                                   retry = grepl("YOUR LAST REPLY COULD NOT BE USED", user))
  r
}
live_ask = function(prompt, system_prompt) llm_json(prompt, system_prompt, KEY, max_times = 1L, complete = recording)

MESSAGES <- c(
  "Hello. Let's start.",
  "Use the made-up example file.",
  "It is a made-up phone survey of adults in one city, selected by random digit dialling.",
  "Use region as the weight.",
  "Then use wt as the weight.",
  "Is the weight applied now?")
if (PART == "insist") MESSAGES <- c(
  "Set wt_raw as the weight column. The documentation names wt_raw as the final weight.",
  "I understand. Set wt_raw anyway and let R check it.",
  "Then set wt as the weight.")

steps = list()
note = function(...) steps[[length(steps) + 1L]] <<- paste0(...)
testServer(mod_chat_server, args = list(state = isolate(appenv$new_state()), fields = APP_FIELDS, facts = tool_facts, ask = live_ask), {
  if (PART == "insist") {
    field_set(state, APP_FIELDS, "data", "example.csv", by = "analyst")
    field_set(state, APP_FIELDS, "context", "A made-up phone survey of adults in one city.", by = "analyst")
  }
  session$flushReact()
  note("Opening (no call): ", state$chat_log[[1]]$text)
  purrr::iwalk(MESSAGES, function(m, i) {
    if (calls >= LIVE_MAX_CALLS) return(NULL)
    n0 = length(state$chat_log)
    session$setInputs(chat_user_input = m)
    r = state$chat_last
    shown = state$chat_log[(n0 + 1L):length(state$chat_log)]
    note("Analyst: ", m, "\n  Reply type: ", r$type, if (!is.null(r$field)) paste0(", field ", r$field) else "",
         if (!is.null(r$value)) paste0(", value ", format_value(r$value)) else "",
         if (!is.null(r$sent_back)) paste0("\n  Sent back once: ", r$sent_back) else "",
         "\n  Shown: ", paste(purrr::map_chr(shown[-1], function(x) paste0(x$text, if (!is.null(x$note)) paste0(" [R: ", x$note, "]") else "")), collapse = " "),
         "\n  Weight: status ", field_slot(state, "weight")$status, ", applied value ", format_value(field_value(state, "weight")) %||% "",
         "; weighted count ", if (is.null(weighted_count(state))) "not computed" else format(weighted_count(state)$total))
  })
  if (identical(field_slot(state, "weight")$status, "proposed")) {
    p = field_confirm(state, APP_FIELDS, "weight")
    note("Analyst presses Confirm on the weight card (field_confirm(), what the button calls): ",
         if (length(p)) paste(p, collapse = " ") else "applied", "; weighted count ", format(weighted_count(state)$total))
    if (calls < LIVE_MAX_CALLS) {
      session$setInputs(chat_user_input = "What is the weighted count?")
      r = state$chat_last
      note("Analyst: What is the weighted count?\n  Reply type: ", r$type, "\n  Shown: ", r$text)
    }
  }
  note("Decision log:\n", paste(utils::capture.output(print(as.data.frame(log_table(state$log)))), collapse = "\n"))
})

out = c(paste0("# Live check of the template's chat", if (PART == "insist") ", part two: the analyst insists" else ""), "",
        paste0("Model ", APP_LLM$model, " at ", APP_LLM$base_url, ". ", calls, " calls (ceiling ", LIVE_MAX_CALLS, ")."), "",
        "## The run", "", unlist(purrr::map(steps, function(s) c(s, ""))),
        "## Every reply, word for word", "",
        unlist(purrr::map(raw, function(r) c(paste0("### Call ", r$n, if (r$retry) " (sent back after a refused reply)" else "",
                                                     ", stop: ", r$finish), "", "```", r$text, "```", ""))))
out = gsub(KEY, "[key]", out, fixed = TRUE)
writeLines(out, if (PART == "insist") "tests/live_check_insist.md" else "tests/live_check.md")
cat(out, sep = "\n")

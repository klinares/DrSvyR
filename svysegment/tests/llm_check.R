# Checks the language-model connection with real calls: run from inside
#   svysegment/ after setting the key, e.g.
#     Sys.setenv(ANTHROPIC_API_KEY = "...")   # or put it in .Renviron
#     source("tests/llm_check.R")
# The model is Claude Sonnet 5.5 (APP_LLM in the shared R/llm.R). A model
#   list, one segment name and one written reading: a few calls, retries
#   included. The chat's live check is tests/live_chat.R. Only illustrative figures and the chat's facts for
#   the public demo survey are sent (aggregates only, never a respondent row or
#   a standard error), exactly as the app would. In PowerShell:
#     Rscript --no-init-file tests/llm_check.R

app = shiny::shinyAppDir("."); invisible(app$serverFuncSource())
cat("Endpoint:", APP_LLM$base_url, "(", APP_LLM$format, ")\nModel:   ", APP_LLM$model,
    "(names and writing)\n")
stopifnot("No key set: see the top of this file" = nzchar(Sys.getenv(APP_LLM$key_var)))

# Every request goes through here, so 15 is a ceiling on calls, retries
#   included. Each call's stop reason, output tokens (as ellmer counts them)
#   and reply as the model returned it are kept and printed at the end.
call_log = list()
out_tokens = function() tryCatch(sum(ellmer::token_usage()$output), error = function(e) NA_real_)
seg_llm_complete0 = seg_llm_complete
seg_llm_complete = function(model, system_prompt, user) {
  if (length(call_log) >= 15L)
    rlang::abort("The 15-call ceiling of tests/llm_check.R is reached; nothing was sent.",
                 class = "llm_client_error")
  before = out_tokens()
  call_log[[length(call_log) + 1L]] <<- list(finish = "no reply", out = NA_real_, text = "")
  raw = seg_llm_complete0(model, system_prompt, user)
  call_log[[length(call_log)]] <<- list(finish = attr(raw, "finish"), out = out_tokens() - before,
                                        text = as.character(raw))
  raw
}
calls_from = function(k) {
  mine = call_log[seq_len(length(call_log) - k) + k]
  sprintf("%d call(s); stop reasons: %s; output tokens: %s", length(mine),
          paste(purrr::map_chr(mine, "finish"), collapse = ", "),
          paste(purrr::map_dbl(mine, "out"), collapse = ", "))
}

# 1. Is the model ID one the endpoint serves? (Anthropic's model list only.)
ids = if (APP_LLM$format == "anthropic")
  tryCatch(ellmer::models_anthropic(base_url = APP_LLM$base_url)$id,
           error = function(e) { cat("Model list unavailable:", conditionMessage(e), "\n"); NULL })
if (!is.null(ids))
  cat("Model IDs served include ours:", APP_LLM$model %in% ids,
      "\n  e.g.", paste(head(grep(sub("^claude-([a-z]+).*$", "\\1", APP_LLM$model), ids, value = TRUE), 5),
                        collapse = ", "), "\n")

# 2. A segment name, exactly as the Names screen asks for one.
example_prompt = function() {   # two made-up questions, no survey data
  fit = list(pi = c(0.31, 0.69),
             rho = list(matrix(c(0.08, 0.30, 0.62, 0.55, 0.35, 0.10), 3, 2),
                        matrix(c(0.05, 0.25, 0.70, 0.45, 0.40, 0.15), 3, 2)))
  dict = tibble::tibble(item = c("trust_courts", "trust_police"),
                        question = c("How much do you trust the courts?", "How much do you trust the police?"),
                        responses = list(c("Not at all", "Some", "A lot"), c("Not at all", "Some", "A lot")))
  prompt_segment_label(fit, 1, dict, dict$item, "Adults living in Ecuador; trust in public institutions.",
                       "Which groups distrust the justice system?")
}
t1 = system.time(nm <- tryCatch(
  llm_write(example_prompt(), c("label", "description"), role = "worker"),
  error = function(e) paste("FAILED:", conditionMessage(e))))
cat("\n--- segment name (", round(t1[["elapsed"]], 1), "s;", calls_from(0L), ") ---\n")
if (is.list(nm)) cat("label:      ", nm$label, "\ndescription:", nm$description, "\n") else cat(nm, "\n")
if (!is.list(nm) && grepl("does not exist|not found|not a valid model", nm, ignore.case = TRUE))
  stop("The endpoint does not know the model id. Its message is above.")

# 3. A written reading, with the AI reflexes and the number check.
evidence = paste(
  "SEGMENT SHARES OF THE POPULATION, WITH 95% INTERVALS",
  "| segment | share | lo | hi |",
  "| Engaged | 0.312 | 0.281 | 0.345 |",
  "| Detached | 0.688 | 0.655 | 0.719 |",
  "",
  "TASK",
  "Write one or two sentences for a policy reader on how large each segment is.",
  'Return only valid JSON: {"summary": "..."}', sep = "\n")
k2 = length(call_log)
t2 = system.time(rd <- tryCatch(llm_write(evidence, "summary"),
                                error = function(e) paste("FAILED:", conditionMessage(e))))
cat("\n--- written reading (", round(t2[["elapsed"]], 1), "s; reflexes + number check;",
    calls_from(k2), ") ---\n")
cat(if (is.list(rd)) rd$summary else rd, "\n")

# 4. The chat is the shared one (R/chat.R) and has its own live check,
#   tests/live_chat.R, run on its own: it takes the demo through the cards.

cat("\n--- every call, as the model returned it ---\n")
purrr::iwalk(call_log, function(cl, i)
  cat(sprintf("[call %d: stop reason %s, output tokens %s]\n%s\n\n", i, cl$finish, cl$out, cl$text)))

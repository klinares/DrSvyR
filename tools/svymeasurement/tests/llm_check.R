# Checks the language-model connection. MAKES REAL CALLS: run from inside
#   svymeasurement/ after setting the key, e.g.
#     Sys.setenv(ANTHROPIC_API_KEY = "...")   # or put it in .Renviron
#     source("tests/llm_check.R")
# The model is APP_LLM's (the shared R/llm.R), or the one SVYMEASUREMENT_MODEL
#   names. A model list, one factor name and one written reading: a few calls,
#   retries included. The chat's live check is tests/live_chat.R. Only made-up
#   figures are sent. In PowerShell:
#     Rscript --no-init-file tests/llm_check.R

app = shiny::shinyAppDir("."); invisible(app$serverFuncSource())
cat("Endpoint:", APP_LLM$base_url, "(", APP_LLM$format, ")\nModel:   ", APP_LLM$model,
    "(names and writing)\n")
stopifnot("No key set: see the top of this file" = nzchar(Sys.getenv(APP_LLM$key_var)))
# The tool itself uses only a key pasted this session, never the environment's; this
#   check has no page to paste one on.
llm_api_key = function() Sys.getenv(APP_LLM$key_var)

# Every request goes through here, so 15 is a ceiling on calls, retries
#   included. Each call's stop reason, output tokens (as ellmer counts them)
#   and reply as the model returned it are kept and printed at the end.
call_log = list()
out_tokens = function() tryCatch(sum(ellmer::token_usage()$output), error = function(e) NA_real_)
meas_llm_complete0 = meas_llm_complete
meas_llm_complete = function(model, system_prompt, user) {
  if (length(call_log) >= 15L)
    rlang::abort("The 15-call ceiling of tests/llm_check.R is reached; nothing was sent.",
                 class = "llm_client_error")
  before = out_tokens()
  call_log[[length(call_log) + 1L]] <<- list(finish = "no reply", out = NA_real_, text = "")
  raw = meas_llm_complete0(model, system_prompt, user)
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

# 2. A factor name, exactly as the Names card asks for one.
example_prompt = function() {   # three made-up questions, no survey data
  dict = tibble::tibble(item = c("trust_courts", "trust_police", "trust_congress"),
                        question = c("How much do you trust the courts?", "How much do you trust the police?",
                                     "How much do you trust the congress?"),
                        responses = rep(list(c("Not at all", "Some", "A lot")), 3))
  loads = tibble::tibble(item = dict$item, factor = "f1", loading = c(0.78, 0.64, 0.71), role = "factor")
  prompt_factor_label(loads, "f1", dict, "Adults living in Ecuador; trust in public institutions.",
                      "Who trusts the justice system?")
}
t1 = system.time(nm <- tryCatch(
  llm_write(example_prompt(), c("label", "description", "high_end"), role = "worker"),
  error = function(e) paste("FAILED:", conditionMessage(e))))
cat("\n--- factor name (", round(t1[["elapsed"]], 1), "s;", calls_from(0L), ") ---\n")
if (is.list(nm)) cat("label:      ", nm$label, "\ndescription:", nm$description,
                    "\nhigh end:   ", nm$high_end, "\n") else cat(nm, "\n")
if (!is.list(nm) && grepl("does not exist|not found|not a valid model", nm, ignore.case = TRUE))
  stop("The endpoint does not know the model id. Its message is above.")

# 3. A written reading, with the AI reflexes and the number check.
evidence = paste(
  "GROUP MEANS ON THE FACTOR Trust in institutions, WITH 95% INTERVALS",
  "0 is the population average and 1 is one standard deviation in the population. A high position means more trust.",
  "| group | mean | lo | hi |",
  "| Women | -0.12 | -0.19 | -0.05 |",
  "| Men | 0.13 | 0.06 | 0.20 |",
  "The data tell the two groups apart.",
  "",
  "TASK",
  "Write one or two sentences for a policy reader on how the groups differ.",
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

# live_chat.R: the chat with the real model, on the demonstration survey. MAKES REAL CALLS:
#   at most fifteen, counted where each request is made. The chat fills several survey
#   details from one message, proposes the design, proposes a structure in the analyst's
#   words, takes a hypothesis, tries a recode the tool refuses, and explains a card. Each
#   step waits for Approve; what the chat leaves unfilled is filled by hand, so one weak
#   reply does not end the run. Every raw reply is written to the transcript word for word.
# The key is read from the environment (APP_LLM$key_var) and never printed. From inside
#   svymeasurement/:
#     Rscript --no-init-file tests/live_chat.R [transcript file]
suppressMessages(source("app.R"))
stopifnot("No key in the environment" = nzchar(Sys.getenv(APP_LLM$key_var)))
# Fewer random data sets: the search is not what is tested here.
MEAS_FIXED$n_pa <- 20L
MAX_CALLS <- 15L
out_file <- commandArgs(TRUE)[1] %||% NA_character_
if (is.na(out_file)) out_file <- file.path(tempdir(), "live_chat.txt")

transcript <- character(0)
record <- function(...) { x = paste0(...); transcript <<- c(transcript, x); cat(x, "\n") }
calls <- 0L
counted <- function(system_prompt, ask, key) {
  if (calls >= MAX_CALLS) stop("The budget of ", MAX_CALLS, " calls is spent.", call. = FALSE)
  calls <<- calls + 1L
  raw = llm_complete(system_prompt, ask, key)
  record("\n[call ", calls, ", raw reply, word for word]\n", raw)
  raw
}
real_ask <- function(prompt, system_prompt)
  llm_json(prompt, system_prompt, Sys.getenv(APP_LLM$key_var), complete = counted)

state <- shiny::isolate(new_state())
documented <- list(kind = "documented", quota = "no", id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
battery <- c("b3", "b4", "b6", "b13", "b21", "b31")
two_factors <- list(.type = "correlated", support = c("b3", "b4", "b6"), trust = c("b13", "b21", "b31"))
hypothesis <- "Women trust institutions less than men."

shiny::testServer(mod_chat_server, args = list(state = state, fields = APP_FIELDS, facts = tool_facts, ask = real_ask,
                                                stages = MEAS_STAGES, approved = meas_approved, summary_extra = meas_summary), {
  show = function(id) {
    s = field_slot(state, id)
    record(id, ": ", s$status, " by ", s$by, " = ", jsonlite::toJSON(s$value, auto_unbox = TRUE))
  }
  send = function(msg) {
    before = length(state$chat_log)
    record("\n=== ANALYST: ", msg)
    session$setInputs(chat_user_input = msg)
    walk(state$chat_log[-seq_len(before)][-1], function(m)
      record("=== CHAT SHOWN: ", m$text, if (!is.null(m$note)) paste0("\n    [note] ", m$note)))
    if (!is.null(state$chat_last$sent_back)) record("    [sent back once] ", state$chat_last$sent_back)
  }
  # By hand: only what is still empty, unless replace is TRUE.
  by_hand = function(..., replace = FALSE) iwalk(list(...), function(v, id) {
    if (!replace && !is.null(field_slot(state, id)$value)) return(invisible())
    p = field_set(state, APP_FIELDS, id, v, by = "analyst")
    record(id, " set by hand", if (length(p)) paste0(", refused: ", paste(p, collapse = " ")))
  })
  approve = function(stage) {
    approval_shown(state, stage, approval_rows(APP_FIELDS, state, stage, meas_summary))
    p = field_approve(state, APP_FIELDS, stage, meas_summary)
    if (length(p)) stop("Approve of ", stage, " was refused: ", paste(p, collapse = " "), call. = FALSE)
    record("--- Approve, ", stage, ": ", paste(unlist(meas_approved(stage, state)), collapse = " "))
    approval_keep(state, APP_FIELDS, stage)
  }

  .wise$work_dir <- NULL
  open_session_folder()
  session$flushReact()
  record("=== CHAT OPENS: ", state$chat_log[[1]]$text)

  # The file by the analyst; then several survey details in one message.
  by_hand(data = fs::path_file(demo_survey_path()))
  apply_fields(state)
  state$open_card <- "context"
  send("It is the AmericasBarometer Ecuador 2023, adults sixteen and older, and the battery asks about support for the political system and trust in institutions.")
  walk(c("survey", "population", "topic"), show)
  by_hand(survey = MEAS_NOT_GIVEN, population = MEAS_NOT_GIVEN, topic = MEAS_NOT_GIVEN, notes = MEAS_NOT_GIVEN,
          question = MEAS_NO_QUESTION)

  # The design: proposed by the chat, in use only after Approve.
  state$open_card <- "design"
  send("The documentation says the strata are estratopri, the sampling units are upm, the weight is wt and the respondent id is idnum. There were no quotas. Please propose that design.")
  show("design")
  apply_fields(state)
  record("no design is in use before Approve: ", is.null(state$design_dat))
  by_hand(design = documented)
  approve("design")
  record("after Approve: ", NROW(state$design_dat), " respondents, kind ", state$design_kind)

  # The battery and the counts by hand, then the search.
  by_hand(battery = list(items = battery, na_codes = detect_na_codes(meas_raw(state), battery)$code, scale = "ordinal", complete = "yes"),
          k_range = list(from = "1", to = "3"), replace = TRUE)
  approve("survey")
  record("eigenvalues found: ", paste(sprintf("%.2f", state$search$eigen$eigenvalue), collapse = ", "))

  # The structure in the analyst's words.
  state$open_card <- "structure"
  send("Use two correlated factors. Support for the system is b3, b4 and b6, and trust in institutions is b13, b21 and b31.")
  show("model")
  by_hand(model = two_factors)
  approve("model")
  by_hand(keep_items = battery)
  approve("items")
  # Named by hand, by the keys the approved structure has.
  keys = spec_factors(state$spec)
  by_hand(names = set_names(map(seq_along(keys), function(i) c(paste("Factor", LETTERS[i]), "", "")), keys),
          classification = "UNCLASSIFIED")
  approve("groups")
  record("scored: ", !is.null(state$scored))

  # A comparison: the variable, then the hypothesis in the analyst's own words. The card
  #   clicked last is still Names, as it is on the page after Accept the names.
  state$open_card <- "names"
  send("I want to compare the factors by gender, the variable q1tc_r.")
  show("domain")
  by_hand(domain = "q1tc_r")
  send(paste("My hypothesis:", hypothesis))
  show("hypothesis")
  by_hand(hypothesis = hypothesis)
  apply_fields(state)
  record("the comparison being set up: ", state$domain_draft$variable, "; hypothesis kept as: ", state$domain_draft$hypothesis)

  # A recode the tool refuses: one group holds a single respondent.
  send("Please set the recode keeping every answer as its own group, exactly as listed, the smallest one too.")
  show("recode")

  if (calls < MAX_CALLS - 1L) {
    state$open_card <- "model"
    send("What does the reliability on this card tell me, and is this model a good one?")
  }

  # The comparison itself, by hand, leaving out what is too small; then what it found, asked
  #   with another card clicked last and no comparison open, as on the page.
  vals = filter(state$domain_draft$values, !nonresponse)
  map_to = set_names(as.list(vals$value), vals$value)
  map_to[vals$n < RECODE_MIN_N] = MEAS_EXCLUDED
  by_hand(recode = map_to, replace = TRUE)
  approve("groups")
  if (calls < MAX_CALLS) {
    state$open_card <- "model"; state$open_domain <- character(0)
    send("What did the comparison by gender find, and does it support my hypothesis?")
  }
})
record("\nTOTAL CALLS: ", calls)
writeLines(transcript, out_file, useBytes = TRUE)
cat("Transcript:", out_file, "\n")

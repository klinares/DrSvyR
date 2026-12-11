# The shared chat with the real model, on the demo survey, through every card:
#   several survey details in one message, the design proposed and held until
#   Confirm, a hypothesis in the analyst's words, and a recode that R refuses
#   on the replicates and sends back. The rest is filled by hand. At most
#   fifteen calls, counted where each request is made; every raw reply is
#   written to the transcript word for word. The key is read from the
#   environment ({APP_LLM$key_var}) and never printed. From inside svysegment/:
#     Rscript --no-init-file tests/live_chat.R [transcript file]
suppressMessages(source("app.R"))
out_file = commandArgs(TRUE)[1] %||% file.path(tempdir(), "live_chat.txt")
tr = character(0)
note = function(...) { x = paste0(...); tr <<- c(tr, x); cat(x, "\n") }
calls = 0L
counted = function(system_prompt, ask, key) {
  calls <<- calls + 1L
  if (calls > 15L) stop("The budget of fifteen calls is spent.", call. = FALSE)
  raw = llm_complete(system_prompt, ask, key)
  note("\n[call ", calls, ", raw reply, word for word]\n", raw)
  raw
}
ask = function(prompt, system_prompt) llm_json(prompt, system_prompt, key_in_force("none"), complete = counted)
stopifnot("No key in the environment" = nzchar(Sys.getenv(APP_LLM$key_var)))

raw = haven::read_sav(demo_survey_path())
demo_name = basename(demo_survey_path())
state = shiny::isolate(new_state())
open_session_folder()
apply_now = function() shiny::isolate(apply_fields(state))
show = function(id) { s = shiny::isolate(field_slot(state, id)); paste0(id, ": ", s$status, " by ", s$by, " = ", jsonlite::toJSON(s$value, auto_unbox = TRUE)) }

shiny::testServer(mod_chat_server, args = list(state = state, fields = APP_FIELDS, facts = tool_facts, ask = ask), {
  open_session_folder()
  n = 0L
  send = function(msg) {
    n <<- n + 1L
    k0 = length(state$chat_log)
    note("\n=== ANALYST: ", msg)
    session$setInputs(chat_user_input = msg)
    new = state$chat_log[-seq_len(k0)][-1]
    purrr::walk(new, function(m) note("=== CHAT SHOWN: ", m$text, if (!is.null(m$note)) paste0("\n    [note] ", m$note)))
    if (!is.null(state$chat_last$sent_back)) note("    [sent back once] ", state$chat_last$sent_back)
  }
  session$flushReact()
  note("=== CHAT OPENS: ", state$chat_log[[1]]$text)
  # The file, by the analyst; then several context answers in one message.
  field_set(state, APP_FIELDS, "data", demo_name); apply_now()
  state$open_card <- "data"
  send("It is the AmericasBarometer Ecuador 2023, adults sixteen and older, and the battery asks about trust and the economy.")
  note(show("survey")); note(show("population")); note(show("topic"))
  # The rest of the details by hand, as not given.
  purrr::walk(c("survey", "population", "topic", "notes"), function(id)
    if (is.null(field_value(state, id))) field_set(state, APP_FIELDS, id, SEG_NOT_GIVEN))
  field_set(state, APP_FIELDS, "question", SEG_NO_QUESTION); apply_now()

  # The design: proposed by the chat, held until Confirm.
  state$open_card <- "design"
  send("The documentation says the strata are estratopri, the PSUs are upm, the weight is wt and the respondent id is idnum. Please propose that design.")
  note(show("design"))
  apply_now()
  note("design_dat before Confirm is NULL: ", is.null(state$design_dat), "; field_value(design) is NULL: ", is.null(field_value(state, "design")))
  if (identical(field_slot(state, "design")$status, "proposed")) {
    field_confirm(state, APP_FIELDS, "design"); apply_now()
    note("after Confirm: design_dat rows = ", NROW(state$design_dat), "; kind = ", state$design_kind)
  }
  if (is.null(state$design_dat)) {   # by hand if the chat did not propose it
    field_set(state, APP_FIELDS, "design", c(list(kind = "documented", quota = "no"),
      list(id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")))
    field_confirm(state, APP_FIELDS, "design"); apply_now(); note("design set by hand")
  }
  # The battery, the search, the count, the items and the names by hand.
  field_set(state, APP_FIELDS, "battery", example_battery(state)); field_confirm(state, APP_FIELDS, "battery"); apply_now()
  field_set(state, APP_FIELDS, "k_range", list(from = 2L, to = 4L)); apply_now(); run_search(state)
  note("search fitted counts: ", paste(state$search$stats$K, collapse = ", "))
  field_set(state, APP_FIELDS, "k", 3); field_confirm(state, APP_FIELDS, "k"); apply_now()
  field_set(state, APP_FIELDS, "keep_items", state$cfg$items); field_confirm(state, APP_FIELDS, "keep_items"); apply_now()
  field_set(state, APP_FIELDS, "names", list("1" = "Segment A", "2" = "Segment B", "3" = "Segment C")); apply_now()
  note("scored: ", !is.null(state$scored))

  # Card 4: the variable, then the hypothesis in the analyst's own words.
  state$open_card <- "groups"
  send("I want to compare the segments by religion, the variable q3cn.")
  note(show("domain"))
  if (is.null(field_value(state, "domain"))) { field_set(state, APP_FIELDS, "domain", "q3cn"); note("domain set by hand") }
  send("My hypothesis: Catholics will be found more often in the segment that trusts institutions.")
  note(show("hypothesis"))
  if (is.null(field_value(state, "hypothesis"))) {
    field_set(state, APP_FIELDS, "hypothesis", "Catholics will be found more often in the segment that trusts institutions.")
    note("hypothesis set by hand")
  }
  apply_now()
  note("domain_draft: ", state$domain_draft$variable, "; hypothesis kept as: ", state$domain_draft$hypothesis)

  # A recode R refuses on the replicates: every religion its own group.
  send("Please set the recode keeping every religion as its own group, exactly as listed.")
  note(show("recode"))
  note("calls so far: ", calls)
  if (calls <= 13L) {
    state$open_card <- "segments"
    send("Which count of segments would you have used, and why?")
  }
})
note("\nTOTAL CALLS: ", calls)
writeLines(tr, out_file, useBytes = TRUE)

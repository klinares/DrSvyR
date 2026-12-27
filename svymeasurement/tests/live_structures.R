# live_structures.R: the chat with the real model on a second-order and a bifactor
#   structure, on ten questions of the demonstration survey. MAKES REAL CALLS: at most
#   fifteen, counted where each request is made. The setup is filled by hand; the chat is
#   asked for a second-order structure in the analyst's words, explains it, changes it to a
#   bifactor one (two specific factors, three items on the general factor alone), explains that, is asked for a bifactor structure the tool refuses, and
#   reads a comparison made on the bifactor model. What the chat leaves unfilled is filled
#   by hand, so one weak reply does not end the run. Every raw reply is written to the
#   transcript word for word.
# The key is read from the environment (APP_LLM$key_var) and never printed. From inside
#   svymeasurement/:
#     Rscript --no-init-file tests/live_structures.R [transcript file]
suppressMessages(source("app.R"))
stopifnot("No key in the environment" = nzchar(Sys.getenv(APP_LLM$key_var)))
MEAS_FIXED$n_pa <- 20L
MAX_CALLS <- 15L
out_file <- commandArgs(TRUE)[1] %||% NA_character_
if (is.na(out_file)) out_file <- file.path(tempdir(), "live_structures.txt")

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
groups <- list(support = c("b2", "b3", "b4", "b6"), politics = c("b13", "b21", "b31"), order = c("b12", "b18", "b32"))
battery <- unlist(groups, use.names = FALSE)
second_order <- c(list(.type = "second_order", .general = "legitimacy"), groups)
# The politics items are on the general factor alone: with all three groups specific, these
#   data cannot settle the model.
bifactor <- c(list(.type = "bifactor", .general = "legitimacy"), groups[c("support", "order")])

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
  # Whether the chat's structure is the one meant: the type, and the same items together.
  same_structure = function(want) {
    got = spec_parts(field_slot(state, "model")$value)$spec
    want = spec_parts(want)$spec
    sets = function(s) sort(unname(map_chr(s$factors, function(x) paste(sort(x), collapse = " "))))
    identical(got$type, want$type) && identical(sets(got), sets(want))
  }
  fitted = function() {
    ck = state$model_check
    record("fitted: ", spec_words(state$spec), " Acceptable: ", isTRUE(ck$ok),
           if (length(ck$problems)) paste0(" Problems: ", paste(ck$problems, collapse = " ")))
  }

  .wise$work_dir <- NULL
  open_session_folder()
  session$flushReact()

  # The setup by hand.
  by_hand(data = fs::path_file(demo_survey_path()))
  apply_fields(state)
  by_hand(survey = "AmericasBarometer Ecuador 2023", population = "Ecuador, adults sixteen and older",
          topic = "Support for the political system and trust in institutions", notes = MEAS_NOT_GIVEN,
          question = MEAS_NO_QUESTION, design = documented)
  approve("design")
  by_hand(battery = list(items = battery, na_codes = detect_na_codes(meas_raw(state), battery)$code, scale = "ordinal", complete = "yes"),
          k_range = list(from = "1", to = "4"), replace = TRUE)
  approve("survey")
  record("eigenvalues found: ", paste(sprintf("%.2f", state$search$eigen$eigenvalue), collapse = ", "))

  # A second-order structure in the analyst's words.
  state$open_card <- "structure"
  send(paste("I think there are three things here, with one general attitude above them. Support for the system is b2, b3, b4 and b6.",
             "Trust in political institutions is b13, b21 and b31. Trust in the forces of order and local government is b12, b18 and b32.",
             "Please set that as a second-order model."))
  show("model")
  record("the chat's structure is the second-order one meant: ", same_structure(second_order))
  by_hand(model = second_order, replace = !same_structure(second_order))
  approve("model")
  fitted()
  state$open_card <- "model"
  send("How strongly does each of the three factors depend on the general one, and is it right to report one overall score here?")

  # Changed to a bifactor structure by the chat.
  send(paste("Now change the structure to a bifactor model, so I can see how much is general and how much is specific. Two specific factors:",
             "support for the system with b2, b3, b4 and b6, and the forces of order with b12, b18 and b32. Leave b13, b21 and b31 on the general factor alone."))
  show("model")
  record("the chat's structure is the bifactor one meant: ", same_structure(bifactor))
  by_hand(model = bifactor, replace = !same_structure(bifactor))
  approve("model")
  fitted()
  state$open_card <- "model"
  send("What do the general factor's share and the reliabilities on this card tell me? Are the two specific scores worth reporting on their own?")

  # A bifactor structure the tool refuses: the chat should say why, not insist.
  send("Try a bifactor model with only one specific factor, for b12, b18 and b32, and leave the other items on the general factor alone.")
  show("model")

  # The bifactor model as approved: items kept, names by hand, a comparison, and its reading.
  by_hand(model = bifactor, replace = TRUE)
  approve("model")
  if (isTRUE(state$model_check$ok)) {
    by_hand(keep_items = battery)
    approve("items")
    keys = spec_factors(state$spec)
    by_hand(names = set_names(map(seq_along(keys), function(i) c(paste("Factor", LETTERS[i]), "", "")), keys),
            classification = "UNCLASSIFIED")
    approve("groups")
    by_hand(domain = "q1tc_r", hypothesis = "Women trust institutions less than men.")
    apply_fields(state)
    vals = filter(state$domain_draft$values, !nonresponse)
    map_to = set_names(as.list(vals$value), vals$value)
    map_to[vals$n < RECODE_MIN_N] = MEAS_EXCLUDED
    by_hand(recode = map_to, replace = TRUE)
    approve("groups")
    if (calls < MAX_CALLS) {
      state$open_card <- "names"; state$open_domain <- character(0)
      send("What did the comparison by gender find on the general factor and on the specific ones?")
    }
  } else record("the bifactor model cannot be accepted here, so no comparison was made")
})
record("\nTOTAL CALLS: ", calls)
writeLines(transcript, out_file, useBytes = TRUE)
cat("Transcript:", out_file, "\n")

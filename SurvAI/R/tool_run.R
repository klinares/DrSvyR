# tool_run.R: the live run on the tool's page. The fields are the analyst's; the run is one
# est_context() per session, kept in step with them and moved by run_step().
#
# WHAT MOVES THE RUN. "Propose the design" (once the request is filled) starts the postdoc and
# the faculty reviewer. The reviewed proposal is written into the design fields, so that only the
# shared Approve applies it; ctx$approve() is called from that approved state and from nowhere else.
# A design filled in or changed by hand goes to ctx$set_decl() once approved, and is reviewed again.
# The one Approve also settles the published figures, if any, and starts the Match, the estimates
# and the results review. Nothing is estimated before it.
#
# WHAT IS NOT FORGOTTEN. "Propose the design" asks the postdoc again in the SAME context while the
# data file and report are the same, so an earlier refusal of the results still holds. A new context
# (another file or report, or after Start over) is given every failed comparison of the session and
# every verdict that refused.
#
# ONE STEP PER TURN. With a model, each run_step() is its own turn of the event loop
# (invalidateLater), so the page names the step in progress and Stop is seen between steps. With no
# key there is no model to wait for: R's steps run at once and the result is "Not reviewed".
#
# `live` is a plain environment made inside the server function, one per session: the context, the
# chat maker and what the design fields stood for. It is also put in session$userData for the tests.
# Function definitions and constants only.

PANEL_NOT_REVIEWED <- "Not reviewed"
PANEL_REVIEWED <- "Reviewed"
PANEL_STEP_MS <- 250
PANEL_MAX_AT_ONCE <- 12L
PANEL_STOP_LABEL <- "Stop (the step in progress finishes first)"
PANEL_WHY <- "the postdoc's proposal, reviewed by the faculty"
PANEL_FIND_WORDS <- paste0("(?i)^\\s*(please\\s+|can you\\s+|could you\\s+)?(find|search|look for|identify|work out)\\b",
                           ".*\\b(weight|strat|cluster|design)")
PANEL_NO_KEY <- paste(
  "There is no key, so no design can be proposed and nothing is reviewed. Fill in the sample design",
  "by hand: the tool then computes, and the result is marked 'Not reviewed'.")
# Once the design filled in by hand has given a result, the card no longer asks for it.
PANEL_NO_KEY_DONE <- paste(
  "Computed from the design you filled in by hand. There is no key, so nothing was reviewed and the",
  "result is marked 'Not reviewed'.")
PANEL_CHANGED <- paste(
  "You changed a proposed value. The design id changes with it, so the design is reviewed again",
  "before there can be a report.")
PANEL_OTHER_VERDICT <- "Given on another version of the data file, or another file."
PANEL_EARLIER_RUN <- paste(
  "From an earlier run: the run has been started again since this was computed and has no result",
  "of its own yet.")
PANEL_STALE <- "Out of date: a value changed, or an Approve no longer holds, since this was computed."
PANEL_STEPS <- c(
  propose = "The postdoc is proposing the design",
  check = "The tool is checking the design",
  review_design = "The faculty reviewer is reviewing the design",
  match = "The tool is comparing with the published figures",
  estimate = "The tool is computing the estimates",
  interpret = "The postdoc is writing the plain-words text",
  review_results = "The faculty reviewer is reviewing the results")
PANEL_LATE_STEPS <- c("match", "estimate", "interpret", "review_results")

run_panel_ui <- function(ns) {
  tagList(
    uiOutput(ns("run")),
    uiOutput(ns("checks")),
    checkboxInput(ns("show_review"), "Show figures that the report rules mark for review", value = FALSE),
    uiOutput(ns("result")),
    uiOutput(ns("download")))
}

# --- the fields, as the run reads them -----------------------------------------

# The analyst's Approve holds over the values in use.
panel_approved <- function(state) approval_holds(state, APP_FIELDS, "plan")

# Once approved, the run reads the applied values; before it, what is filled in.
panel_get <- function(state) if (panel_approved(state)) field_value else fld_now

panel_requests <- function(state) fld_requests(state, panel_get(state))

# The request is filled and can be computed: the postdoc needs no Approve to start from it.
panel_filled <- function(state) {
  length(panel_requests(state)) > 0 && !length(fld_request_problems(state, panel_get(state)))
}

# The applied values, as one short id.
panel_key <- function(state) {
  digest::digest(purrr::map(names(APP_STAGE_NAMES), function(s) approval_snapshot(APP_FIELDS, state, s)))
}

panel_design_ids <- function() {
  purrr::map_chr(purrr::keep(APP_FIELDS, function(f) identical(f$card, "design")), "id")
}

# The design fields that apply, read by get (fld_now or field_value).
panel_design_values <- function(state, get) {
  ids <- purrr::keep(panel_design_ids(), function(id) field_applies(fld_field(id), state))
  purrr::compact(purrr::map(purrr::set_names(ids), function(id) get(state, id)))
}

# A proposed declaration as field values.
panel_proposal_values <- function(decl) {
  columns <- function(x) if (length(x)) as.character(x) else FLD_NONE
  counts <- purrr::discard(decl$documented[names(FLD_COUNT_WORDS)], function(x) is.null(x) || is.na(x))
  counts <- purrr::map(counts, function(x) format(x, scientific = FALSE, trim = TRUE))
  taken <- decl$answers$all_taken
  purrr::compact(list(
    sample_type = decl$sampling,
    weight = decl$weight,
    strata = columns(decl$strata),
    cluster = columns(decl$cluster),
    nest = if (length(decl$cluster)) if (isTRUE(decl$nest)) "yes" else "no",
    fpc = columns(decl$fpc),
    counts = if (length(counts)) counts else list(counts = FLD_NOT_STATED),
    all_taken = if (!identical(taken, "not_known")) taken,
    weight_only_reason = decl$answers$weight_only_reason,
    count_difference_reason = decl$answers$count_difference_reason))
}

# Every gated value waits for Approve. The chat's own guards ("only the analyst can say this")
# are about the interviewer; what they refuse here is written as R's, with where it came from,
# after the same checks. Returns the labels of the fields that could not be filled.
panel_write_proposal <- function(state, decl) {
  purrr::walk(panel_design_ids(), function(id) {
    field_clear(state, APP_FIELDS, id, "replaced by the postdoc's proposal")
  })
  values <- panel_proposal_values(decl)
  unlist(purrr::imap(values, function(value, id) {
    if (!field_applies(fld_field(id), state)) return(NULL)
    problems <- field_set(state, APP_FIELDS, id, value, by = "chat")
    if (length(problems)) {
      problems <- field_set(state, APP_FIELDS, id, value, by = "R", why = PANEL_WHY)
    }
    if (length(problems)) fld_field(id)$label
  }))
}

# The declaration of the analyst's fields. What was left as proposed keeps the evidence it had, so
# that a postdoc's reason does not turn into the user's own word.
panel_hand_decl <- function(state, proposal) {
  decl <- fld_decl(state)
  if (is.null(proposal)) return(decl)
  if (identical(decl$weight, proposal$weight)) decl$weight_sums_to <- proposal$weight_sums_to
  if (identical(decl$strata, proposal$strata) && identical(decl$cluster, proposal$cluster)) {
    decl$answers$no_design_documented <- proposal$answers$no_design_documented
    decl$evidence$no_design_documented <- proposal$evidence$no_design_documented
  }
  kept_counts <- purrr::keep(DECL_COUNTS, function(n) {
    !is.null(proposal$evidence[[n]]) && identical(decl$documented[[n]], proposal$documented[[n]])
  })
  kept_answers <- purrr::keep(c("all_taken", DECL_REASONS), function(n) {
    !is.null(proposal$evidence[[n]]) && identical(decl$answers[[n]], proposal$answers[[n]])
  })
  kept <- c(kept_counts, kept_answers)
  decl$evidence[kept] <- proposal$evidence[kept]
  decl$passages <- proposal$passages
  decl$report_chunks <- proposal$report_chunks
  decl$design_id <- design_id(decl)
  decl
}

# --- the context ----------------------------------------------------------------

# Forgets what the fields stood for. The context and live$refusals stay.
panel_unmark <- function(live) {
  live$values <- NULL
  live$from <- NULL
  live$written <- NULL
  live$proposal <- NULL
  live$changed <- FALSE
  live$unfilled <- NULL
  live$problem <- NULL
  live$hand <- NULL
  live$hand_by <- NULL
  live$replaced <- NULL
  live$told <- NULL
  invisible(live)
}

panel_drop <- function(live) {
  panel_unmark(live)
  live$ctx <- NULL
  live$data_id <- NULL
  live$chunks <- NULL
  live$before <- NULL
  invisible(live)
}

# TRUE when the context was made from the data file and the report now chosen.
panel_same_files <- function(state, live) {
  !is.null(live$ctx) && identical(live$data_id, fld_data_id(state)) &&
    identical(live$chunks, fld_chunks(state))
}

panel_new <- function(state, live) {
  panel_drop(live)
  data <- fld_data(state)
  chunks <- fld_chunks(state)
  id <- fld_data_id(state)
  store <- gate_try(store_open(), "open the library")
  if (inherits(store, "est_refusal")) store <- NULL
  attempts <- shiny::isolate(state$attempts)
  ctx <- est_context(data, NULL, chunks, store, panel_requests(state), attempts = attempts)
  ctx$verdicts <- purrr::map(live$refusals, function(v) {
    if (!identical(v$data_id, id)) v$note <- paste(c(PANEL_OTHER_VERDICT, v$note), collapse = " ")
    v
  })
  # The report lists each attempt; its log also says that some were made on another file.
  other <- panel_other_attempts(attempts, id)
  if (other) {
    run_note(ctx, "changed", "Failed comparisons carried into this run",
             paste(other, "made on another version of the data file, or another file"), by = "R")
  }
  live$ctx <- ctx
  live$data_id <- id
  live$chunks <- chunks
  invisible(live)
}

# What the roles are told of the survey, cleaned as any text of the analyst's.
panel_about <- function(state, ctx) {
  description <- fld_now(state, "description")
  words <- shiny::isolate(analyst_words(state))
  role_clean(c(paste("File:", field_value(state, "data")),
               if (!is.null(description)) paste("Description:", description),
               if (length(words)) paste("The analyst wrote:", paste(words, collapse = " / "))), ctx, "user")
}

panel_other_attempts <- function(attempts, id) {
  sum(purrr::map_lgl(attempts, function(a) !identical(a$data_id, id)))
}

# ctx$set_decl() logs a change by hand; this says what was really done.
panel_set_decl <- function(ctx, decl, what) {
  ctx$set_decl(decl)
  ctx$log <- ctx$log[-length(ctx$log)]
  run_note(ctx, "changed", "Sample design", what)
}

# "Propose the design". The same file and report keep the context, with its answers, verdicts and
# attempts; only the declaration is asked for again.
panel_repropose <- function(state, live) {
  approved <- if (panel_approved(state)) {
    panel_design_values(state, field_value)
  }
  if (!panel_same_files(state, live)) {
    panel_new(state, live)
  } else {
    # The approved design is kept aside, in case the call fails.
    if (!is.null(live$ctx$decl) && !is.null(approved) && identical(approved, live$values)) {
      live$before <- list(decl = live$ctx$decl, from = live$from, written = live$written,
                          values = live$values, proposal = live$proposal)
    }
    hand <- if (identical(live$from, "hand")) live$values
    panel_unmark(live)
    live$hand <- hand
    live$hand_by <- "analyst"
    live$ctx$resume()
    panel_set_decl(live$ctx, NULL, "the postdoc was asked again")
  }
  live$ctx$about <- panel_about(state, live$ctx)
  # A design already approved is not taken over the proposal now asked for.
  live$values <- approved
  invisible(live)
}

# TRUE when a failed proposal can be left for the design that is still approved.
panel_can_restore <- function(state, live) {
  !is.null(live$before) && identical(live$ctx$blocked$source, "propose") &&
    panel_approved(state) &&
    identical(panel_design_values(state, field_value), live$before$values)
}

panel_restore <- function(state, live) {
  before <- live$before
  panel_unmark(live)
  purrr::iwalk(before[c("from", "written", "values", "proposal")], function(x, name) {
    assign(name, x, envir = live)
  })
  panel_set_decl(live$ctx, before$decl, "the approved design was used again")
}

# An approved design that is not what the run's design stands for is a design by hand.
panel_take_design <- function(state, live) {
  values <- panel_design_values(state, field_value)
  if (identical(values, live$values)) return(invisible())
  decl <- gate_try(panel_hand_decl(state, live$proposal), "declare the design")
  if (inherits(decl, "est_refusal")) {
    live$problem <- decl$message
    return(invisible())
  }
  live$changed <- !is.null(live$proposal)
  live$replaced <- NULL
  live$ctx$set_decl(decl)
  live$from <- "hand"
  live$values <- values
}

panel_take_figures <- function(state, live) {
  ctx <- live$ctx
  figures <- fld_figures(state)
  choice <- fld_figures_choice(state)
  if (!ctx$figures_settled ||
      !identical(match_id(figures, choice), match_id(ctx$figures, ctx$figures_choice))) {
    ctx$set_figures(figures, choice)
  }
  invisible()
}

# Brings the run in step with the fields. Nothing is computed here.
panel_sync <- function(state, live) {
  live$problem <- NULL
  data <- fld_data(state)
  if (is.null(data)) return(invisible())
  if (!is.null(live$ctx) &&
      (!identical(live$data_id, fld_data_id(state)) || !identical(live$chunks, fld_chunks(state)))) {
    panel_drop(live)
  }
  approved <- panel_approved(state)
  if (is.null(live$ctx) && !approved) return(invisible())
  problems <- fld_request_problems(state, panel_get(state))
  if (length(problems)) {
    live$problem <- paste(problems, collapse = " ")
    return(invisible())
  }
  requests <- panel_requests(state)
  if (!length(requests)) return(invisible())
  if (is.null(live$ctx)) panel_new(state, live)
  if (!identical(request_hash(requests), request_hash(live$ctx$requests))) {
    live$ctx$set_requests(requests)
  }
  if (approved) {
    panel_take_design(state, live)
    panel_take_figures(state, live)
  }
  invisible()
}

# --- after each change of the run -----------------------------------------------

# The reviewed proposal goes into the fields; the analyst's Approve applies it.
panel_offer <- function(state, live) {
  ctx <- live$ctx
  if (!identical(live$from, "postdoc") || run_status_now(ctx) != "await_approval" ||
      identical(live$written, ctx$decl$design_id)) {
    return(invisible())
  }
  live$replaced <- panel_replaced(ctx, live$hand, live$hand_by)
  live$hand <- NULL
  live$unfilled <- panel_write_proposal(state, ctx$decl)
  live$written <- ctx$decl$design_id
  live$proposal <- ctx$decl
  live$values <- panel_design_values(state, fld_now)
  live$changed <- FALSE
  # What R's summary says of this proposal: why, who reviewed it, and the values that was about.
  state$plan_notes <- list(reasons = ctx$decl$reasons, reviewed = run_design_passed(ctx), values = live$values,
                           conflict = design_find(ctx$data)$conflict)
}

# What a proposal that follows the analyst's own design changes in the fields, or NULL.
panel_replaced <- function(ctx, hand, hand_by) {
  if (is.null(hand)) return(NULL)
  new <- panel_proposal_values(ctx$decl)
  differ <- purrr::discard(union(names(hand), names(new)), function(id) {
    identical(hand[[id]], new[[id]])
  })
  if (!length(differ)) return(NULL)
  list(by = hand_by, labels = unname(purrr::map_chr(differ, function(id) fld_field(id)$label)))
}

# The run's approval is the analyst's: it is given only while the Approve holds over
# the values the run's design stands for, and never for a proposal not yet shown in the fields.
panel_approve <- function(state, live) {
  ctx <- live$ctx
  if (run_status_now(ctx) != "await_approval") return(invisible())
  shown <- identical(live$from, "hand") || identical(live$written, ctx$decl$design_id)
  if (shown && panel_approved(state) &&
      identical(panel_design_values(state, field_value), live$values)) {
    ctx$approve(ctx$decl$design_id)
  }
}

panel_attempt_key <- function(a) digest::digest(a[c("data_id", "design_id", "figures", "failed")])

# Failed comparisons are kept outside the run and the fields, once each.
panel_keep_attempts <- function(state, live) {
  ctx <- live$ctx
  if (!length(ctx$attempts)) return(invisible())
  ctx$attempts <- ctx$attempts[!duplicated(purrr::map_chr(ctx$attempts, panel_attempt_key))]
  kept <- shiny::isolate(state$attempts)
  new <- purrr::discard(ctx$attempts, function(a) {
    panel_attempt_key(a) %in% purrr::map_chr(kept, panel_attempt_key)
  })
  if (length(new)) state$attempts <- c(kept, new)
}

panel_refusal <- function(v) {
  isTRUE(v$decision %in% c("revise", "ask_user")) || identical(v$weight_only, "not_accepted")
}

panel_verdict_key <- function(v) {
  digest::digest(v[c("stage", "at", "design_id", "data_id", "decision", "bias", "variance")])
}

# Verdicts that refused outlive the context, once each.
panel_keep_refusals <- function(live) {
  new <- purrr::keep(live$ctx$verdicts, function(v) {
    panel_refusal(v) &&
      !panel_verdict_key(v) %in% purrr::map_chr(live$refusals, panel_verdict_key)
  })
  live$refusals <- c(live$refusals, new)
  invisible(live)
}

# What the result card is headed with: the request's label, or every column estimated.
panel_label <- function(requests) {
  if (length(requests) == 1L) return(requests[[1]]$label)
  paste("Estimates of", paste(unique(purrr::map_chr(requests, "variable")), collapse = ", "))
}

# What the result card shows, once approved.
panel_publish <- function(state, live) {
  if (!panel_approved(state)) return(invisible())
  ctx <- live$ctx
  problem <- live$problem %||%
    if (!is.null(ctx) && isTRUE(ctx$blocked$source %in% c("match", "estimate"))) ctx$message
  match <- if (!is.null(ctx) && is.null(live$problem)) ctx$match
  if (is.null(match) && is.null(problem)) return(invisible())
  state$run <- list(
    key = panel_key(state), data_id = fld_data_id(state), label = panel_label(fld_requests(state)),
    population = fld_population(state), match = match,
    sentence = if (!is.null(match)) match_sentence(match),
    estimates = if (is.null(live$problem)) ctx$estimates, problem = problem,
    reviewed = !is.null(ctx) && run_reviewed(ctx))
}

panel_settle <- function(state, live) {
  if (!is.null(live$ctx)) {
    panel_offer(state, live)
    panel_approve(state, live)
    panel_keep_attempts(state, live)
    panel_keep_refusals(live)
  }
  panel_publish(state, live)
}

# --- stepping -------------------------------------------------------------------

panel_can_step <- function(state, live) {
  ctx <- live$ctx
  if (live$closed || is.null(ctx) || !is.null(live$problem) || run_status_now(ctx) != "running") {
    return(FALSE)
  }
  if (run_next(ctx) %in% PANEL_LATE_STEPS) return(panel_approved(state))
  panel_filled(state)
}

panel_step <- function(state, live) {
  step <- run_next(live$ctx)
  run_step(live$ctx, live$make_chat)
  if (step == "propose" && !identical(live$ctx$blocked$source, "propose")) {
    # A revision of the analyst's own design: what it replaces is said on the page.
    if (identical(live$from, "hand")) {
      live$hand <- live$values
      live$hand_by <- "review"
    }
    live$from <- "postdoc"
    live$written <- NULL
  }
  panel_settle(state, live)
}

# Settles the run and, when a step is owed, either schedules it (a model is asked) or runs it at
# once (no key).
panel_advance <- function(state, live, rs, depth = 0L) {
  if (!is.null(live$ctx)) {
    live$make_chat <- live$chat()
    run_mode(live$ctx, live$make_chat, TRUE)
  }
  panel_settle(state, live)
  owed <- panel_can_step(state, live)
  if (owed && is.null(live$make_chat) && depth < PANEL_MAX_AT_ONCE) {
    panel_step(state, live)
    return(panel_advance(state, live, rs, depth + 1L))
  }
  rs$running <- owed && !is.null(live$make_chat)
  rs$now <- if (rs$running) PANEL_STEPS[[run_next(live$ctx)]]
  rs$tick <- shiny::isolate(rs$tick) + 1L
  if (!owed) panel_tell_question(state, live)
  invisible()
}

# A question the run waits on is also said in the chat, once. A question from R's checks is said in
# the checks' `chat` words: its own text is the card's, which can name a stratum.
panel_tell_question <- function(state, live) {
  question <- live$ctx$question
  if (is.null(question) || is.null(live$make_chat)) return(invisible())
  key <- digest::digest(question)
  if (identical(key, live$told)) return(invisible())
  live$told <- key
  checks <- live$ctx$checks
  stops <- if (identical(live$ctx$blocked$source, "r") && NROW(checks)) checks$chat[checks$action == "STOP"]
  said <- if (length(stops)) stops else question$explain
  chat_tell(state, list("The run stopped on a question.", paste(c(said, question$ask), collapse = " "),
                        "Answer here in the chat or on the tab."))
}

# --- what starts and moves the run ----------------------------------------------

panel_propose <- function(state, live, rs) {
  panel_repropose(state, live)
  panel_sync(state, live)
  panel_advance(state, live, rs)
}

# FALSE when the run did not take the answer; ctx$message says why.
panel_answer <- function(state, live, rs, typed) {
  if (!isTRUE(live$ctx$answer(live$ctx$question$id, typed))) return(FALSE)
  live$written <- NULL
  panel_advance(state, live, rs)
  TRUE
}

# The values the reader of the goal picked, each through the field's own check. The statistic is left
# to each column's type and every answer is counted, unless the words asked otherwise.
panel_write_goal <- function(state, goal) {
  put <- function(id, value) field_set(state, APP_FIELDS, id, value, by = "chat")
  problems <- put("variable", goal$columns)
  if (length(problems)) return(problems)
  # A mean asked for in words holds only when every chosen column is one of numbers.
  data <- fld_data(state)
  fits <- !identical(goal$stat, "mean") ||
    all(purrr::map_chr(goal$columns, function(name) fld_column_stat(data[[name]])) == "mean")
  put("stat", if (isTRUE(goal$stat %in% FLD_STATS) && fits) goal$stat else FLD_STATS[1])
  event <- if (field_applies(fld_field("event"), state)) {
    if (!is.null(goal$event) && length(put("event", goal$event))) put("event", FLD_EVERY)
    else if (is.null(goal$event)) put("event", FLD_EVERY)
  }
  by <- if (!is.null(goal$by)) put("by", goal$by)
  domain <- if (length(goal$domain)) {
    conditions <- utils::head(goal$domain, 3L)
    put("domain", as.list(stats::setNames(conditions, paste0("condition_", c("one", "two", "three"))[seq_along(conditions)])))
  }
  c(event, by, domain)
}

# The first message about the goal: the reader picks the columns, and the postdoc starts.
panel_read_goal <- function(state, live, rs, make_chat) {
  goal <- role_goal(fld_data(state), analyst_words(state), make_chat)
  if (is.null(goal) || isTRUE(goal$none)) return(goal)
  if (!length(goal$columns)) return(list(text = goal$question))
  problems <- c(panel_write_goal(state, goal), fld_request_problems(state, panel_get(state)))
  if (length(problems)) return(list(text = paste(unique(problems), collapse = " ")))
  panel_propose(state, live, rs)
  why <- ifelse(nzchar(goal$reasons), paste0(" (", sub("[.]+$", "", goal$reasons), ")"), "")
  list(text = paste0("Columns chosen: ", paste0(goal$columns, why, collapse = ", "), ". ",
                     "I am now finding the sample design in your file; the summary comes next."))
}

# What the tool does with a chat message itself (mod_chat_server(own =)). NULL leaves the message to
# the interviewer. No message approves anything. With a data file, one plan call says whether the
# message is a question for the expert, something to estimate, or a value for the fields.
panel_turn <- function(msg, who, state, live, rs, make_chat, expert = NULL) {
  if (is.null(make_chat)) return(NULL)
  typed <- identical(who, "you")
  asked <- typed || identical(who, "suggestion")
  if (isTRUE(rs$running)) return(if (asked) list(text = paste0(rs$now, ". Send that again when this step is done.")))
  if (typed && !is.null(live$ctx$question) && !grepl("[?]\\s*$", msg)) {
    return(list(text = if (panel_answer(state, live, rs, msg)) "I have passed that answer to the run."
                       else live$ctx$message))
  }
  if (typed && grepl(PANEL_FIND_WORDS, msg, perl = TRUE) && !is.null(fld_data(state)) && panel_filled(state)) {
    panel_propose(state, live, rs)
    return(list(text = paste("I am looking in your file for the weight, the strata and the clusters again.",
                             "The summary comes next.")))
  }
  if (!asked) return(NULL)
  if (!is.null(expert) && report_asked(msg)) return(expert_try(expert_summarize(msg, state, expert)))
  if (is.null(fld_data(state))) return(if (!is.null(expert)) expert_turn(msg, state, expert))
  if (!is.null(fld_now(state, "variable")) && panel_answers_chat(state) && !grepl("[?]\\s*$", msg)) return(NULL)
  r <- if (!is.null(expert) && nchar(msg) <= MESSAGE_MAX_CHARS) {
    expert_try(expert_ask(msg, state, expert, expert_file(state)))
  }
  if (identical(r$text, EXPERT_FAILED)) return(r)
  route <- if (is.null(r)) "unread" else r$route %||% "question"
  if (route == "question") return(expert_try(expert_say(msg, r, state, expert)))
  if (!typed || !is.null(fld_now(state, "variable")) || route == "fields") return(NULL)
  goal <- panel_read_goal(state, live, rs, make_chat)
  if (!isTRUE(goal$none)) return(goal)
  # Nothing to estimate after all: the message is answered as a question, with the plan already made.
  if (!is.null(r$plan)) expert_turn(msg, state, expert, expert_file(state), r$plan)
}

# TRUE when the entry before this message is the interviewer's question or proposal.
panel_answers_chat <- function(state) {
  log <- shiny::isolate(state$chat_log)
  before <- if (length(log) > 1L) log[[length(log) - 1L]]
  identical(before$who, "chat") && isTRUE(before$kind %in% c("ask", "set"))
}

# --- showing the run ------------------------------------------------------------

panel_findings <- function(checks) {
  if (is.null(checks) || !nrow(checks)) return(NULL)
  tags$ul(class = "small", purrr::map2(checks$action, checks$card, function(action, card) {
    tags$li(tags$strong(action), " ", card)
  }))
}

panel_verdict <- function(ctx, stage, title) {
  v <- run_last_verdict(ctx, stage)
  if (is.null(v)) return(NULL)
  current <- identical(v$design_id, ctx$decl$design_id) &&
    (stage == "design" || identical(v[names(run_key(ctx))], run_key(ctx)))
  tags$div(class = "small",
    tags$p(class = "mb-1", tags$strong(paste0(title, ": ", v$decision)),
           if (!current) " (given for an earlier design, request or figures; it does not count now)"),
    if (nzchar(v$bias)) tags$p(class = "mb-1", tags$strong("On bias: "), v$bias),
    if (nzchar(v$variance)) tags$p(class = "mb-1", tags$strong("On variance: "), v$variance),
    if (!is.null(v$note)) tags$p(class = "mb-1", v$note),
    if (NROW(v$issues)) tags$ul(purrr::map(paste0(v$issues$field, ": ", v$issues$problem), tags$li)))
}

panel_explanation <- function(live) {
  decl <- live$ctx$decl
  if (is.null(decl) || identical(live$from, "hand")) return(NULL)
  passages <- live$ctx$passages
  cited <- if (!is.null(passages)) passages[passages$passage_id %in% decl$passages, ]
  tagList(
    if (length(decl$reasons)) tags$div(class = "small",
      tags$strong("The postdoc's explanation"),
      tags$ul(purrr::map(as.character(decl$reasons), tags$li))),
    if (NROW(cited)) tags$p(class = "small text-muted", paste0(
      "Library sources cited: ", paste(library_line(cited), collapse = "; "), ".")),
    if (length(decl$dropped)) tags$p(class = "small text-warning", paste0(
      "Set aside because no acceptable evidence held them: ",
      paste(decl$dropped, collapse = ", "), ".")))
}

PANEL_AGAIN <- c(
  review = "The faculty reviewer's review sent the design back to the postdoc.",
  analyst = "You asked the postdoc to propose the design again.")

panel_replaced_notice <- function(replaced) {
  if (is.null(replaced)) return(NULL)
  tags$p(class = "estimator-notice text-warning", paste0(
    PANEL_AGAIN[[replaced$by]], " Its new proposal replaces the values you gave in: ",
    paste(replaced$labels, collapse = ", "), ". Nothing is applied until you press Approve."))
}

panel_other_notice <- function(live) {
  other <- panel_other_attempts(live$ctx$attempts, live$data_id)
  if (!other) return(NULL)
  tags$p(class = "small text-warning", paste0(
    "Failed comparisons of this session made on another version of the data file, or another file: ",
    other, ". They still count: reproduce each figure, or withdraw it with the reason 'different ",
    "file version'. For an unrelated survey, open the app in a new session."))
}

# What a waiting run asks of the analyst.
panel_waiting <- function(ns, live) {
  ctx <- live$ctx
  blocked <- ctx$blocked
  question <- ctx$question
  retry <- identical(blocked$kind, "call")
  answerable <- !retry && !is.null(live$make_chat) &&
    isTRUE(blocked$source %in% c("postdoc", "review", "r")) && !identical(question$id, "design")
  tags$div(class = "estimator-question",
    tags$p(class = "text-warning", ctx$message),
    if (answerable) tagList(
      if (!identical(question$explain, ctx$message)) tags$p(class = "small", question$explain),
      textInput(ns("answer_text"), question$ask, width = "100%"),
      actionButton(ns("answer"), "Send the answer", class = "btn-sm btn-primary")),
    if (!answerable && !retry) tags$p(class = "small",
      "Correct the fields it names, by chat or by hand, and press Approve under the summary."),
    if (retry) actionButton(ns("resume"), "Try again", class = "btn-sm"))
}

panel_run_body <- function(ns, state, live, rs, has_key) {
  ctx <- live$ctx
  status <- if (!is.null(ctx)) run_status_now(ctx)
  tagList(
    if (!has_key) tags$p(class = "small", if (!is.null(ctx) && isTRUE(run_estimates_current(ctx))) PANEL_NO_KEY_DONE else PANEL_NO_KEY),
    if (has_key && !isTRUE(rs$running)) actionButton(ns("propose"), "Propose the design",
                                                     class = "btn-sm btn-primary mb-2"),
    if (isTRUE(rs$running)) tagList(
      tags$p(tags$strong("Now: "), paste0(rs$now, ".")),
      actionButton(ns("stop"), PANEL_STOP_LABEL, class = "btn-sm btn-danger mb-2")),
    if (!is.null(ctx)) tagList(
      if (status == "stopped") tagList(
        tags$p(class = "text-warning", "Stopped. The steps after this one have not been run."),
        actionButton(ns("resume"), "Continue", class = "btn-sm mb-2")),
      if (nrow(ctx$trace)) tags$p(class = "small text-muted", paste0(
        "Steps run: ", paste(purrr::map_chr(ctx$trace$step, function(s) {
          if (s %in% names(PANEL_STEPS)) PANEL_STEPS[[s]] else s
        }), collapse = "; "), ".")),
      if (isTRUE(live$changed)) tags$p(class = "estimator-notice text-warning", PANEL_CHANGED),
      panel_other_notice(live),
      if (status == "needs_user") panel_waiting(ns, live),
      if (status == "needs_user" && panel_can_restore(state, live)) {
        actionButton(ns("restore"), "Go back to the earlier design", class = "btn-sm mb-2")
      },
      if (status == "await_approval") panel_replaced_notice(live$replaced),
      if (status == "await_approval" && identical(live$from, "postdoc")) tags$p(
        "The proposal is in the design fields. Nothing is applied until you press Approve, in the chat."),
      if (length(live$unfilled)) tags$p(class = "text-warning", paste0(
        "These proposed values could not be put in their fields: ",
        paste(live$unfilled, collapse = ", "), ". Fill them in by hand.")),
      panel_explanation(live),
      if (identical(live$from, "postdoc")) panel_findings(ctx$checks),
      panel_verdict(ctx, "design", "Faculty review of the design"),
      panel_verdict(ctx, "results", "Faculty review of the results")))
}

panel_run_card <- function(ns, state, live, rs, has_key) {
  if (!panel_approved(state) && !panel_filled(state)) {
    return(app_card("The run", "Waits for the data file and what to estimate.", NULL, "waiting"))
  }
  app_card("The run", "", panel_run_body(ns, state, live, rs, has_key), "open")
}

# --- the report -----------------------------------------------------------------

# NULL when run_report() would write one for what is on the page, else why not.
panel_report_reason <- function(state, live) {
  ctx <- live$ctx
  needs <- paste("It needs the faculty reviewer's approval of the design and of the results,",
                 "and results that are current.")
  if (is.null(ctx)) return(paste("Nothing has been run.", needs))
  if (!panel_approved(state) || !is.null(live$problem) ||
      !identical(fld_data_id(state), live$data_id)) {
    return(paste("A value changed, or an Approve does not hold.", needs))
  }
  if (isTRUE(run_report_allowed(ctx))) return(NULL)
  missing <- c(if (!run_design_passed(ctx)) "no faculty approval of this design",
               if (!run_results_passed(ctx)) "no faculty approval of these results")
  paste0(if (length(missing)) paste0("There is ", paste(missing, collapse = " and "), ". "), needs)
}

panel_download <- function(ns, state, live) {
  reason <- panel_report_reason(state, live)
  div(class = "estimator-download",
      if (is.null(reason)) downloadButton(ns("report"), "Download report", class = "btn-sm btn-success")
      else tagList(
        tags$button(type = "button", class = "btn btn-sm btn-success", disabled = NA, "Download report"),
        tags$p(class = "small text-muted", paste("The report cannot be downloaded.", reason))))
}

# FALSE once the run was started again and has not yet computed what the card shows.
panel_behind <- function(live, run) {
  ctx <- live$ctx
  !is.null(ctx) && ((!is.null(run$estimates) && is.null(ctx$estimates)) ||
                      (!is.null(run$match) && is.null(ctx$match)))
}

# --- showing the results --------------------------------------------------------

panel_table <- function(header, rows) {
  tags$div(class = "estimator-table",
    tags$table(class = "table table-sm",
      tags$thead(tags$tr(purrr::map(header, tags$th))),
      tags$tbody(purrr::map(rows, function(r) tags$tr(purrr::map(r, tags$td))))))
}

# Decimals that show the standard error (or else the margin of error) to three
# significant digits; with neither, the estimate to four. Never fewer than none,
# so whole units are not rounded away.
panel_decimals <- function(estimate, se = NA_real_, moe = NA_real_) {
  size <- if (isTRUE(is.finite(estimate))) abs(estimate) else 0
  spread <- c(se, moe)
  spread <- spread[is.finite(spread) & spread > 1e-10 * max(1, size)]
  places <- if (length(spread)) {
    2 - floor(log10(spread[1]))
  } else if (size > 0) {
    3 - floor(log10(size))
  } else {
    1
  }
  min(10, max(0, places))
}

panel_number <- function(x, decimals) {
  if (!isTRUE(is.finite(x))) return("")
  formatC(x, format = "f", digits = decimals, big.mark = ",")
}

panel_row <- function(row, show_review, label = PANEL_NOT_REVIEWED) {
  scale <- if (row$stat == "proportion") 100 else 1
  decimals <- panel_decimals(scale * row$estimate, scale * row$se, scale * row$moe)
  number <- function(x) panel_number(scale * x, decimals)
  unit <- if (row$stat == "proportion") "%" else ""
  points <- if (row$stat == "proportion") " points" else ""
  hidden <- row$status == "held" || (row$status == "review" && !show_review)
  status <- switch(row$status, shown = label,
                   review = paste(label, "- marked for review"), held = "Held back")
  # Report rule 4: the missing count in every table, a zero included.
  missing <- estrep_count(row$n_missing, zero = TRUE)
  df <- panel_number(row$df, 0)
  if (hidden) {
    return(list(row$group, "", "", "", "", row$n, missing, df, status, row$note))
  }
  list(row$group,
       tags$strong(paste0("+/- ", number(row$moe), points)),
       paste0(number(row$estimate), unit),
       paste0(number(row$ci_low), " to ", number(row$ci_high), unit),
       paste0(number(row$se), points),
       row$n, missing, df, status, row$note)
}

panel_estimates <- function(estimates, show_review, reviewed) {
  label <- if (reviewed) PANEL_REVIEWED else PANEL_NOT_REVIEWED
  several <- length(unique(estimates$request_id)) > 1L
  rows <- purrr::map(seq_len(nrow(estimates)), function(i) {
    c(if (several) list(estimates$label[i]), panel_row(estimates[i, ], show_review, label))
  })
  caution <- rules_caution_line(estimates)
  tagList(
    tags$p(class = "estimator-label", label),
    tags$p(class = "small text-muted", "The margin of error comes first: 95 percent, from sampling only."),
    if (!is.null(caution)) tags$p(class = "text-warning fw-bold", caution),
    panel_table(c(if (several) "Estimate of", "Group", "Margin of error", "Estimate", "Interval", "Standard error", "Cases",
                  "Missing", "Degrees of freedom", "Status", "Note"), rows))
}

# Our values only where the report rules show them.
panel_figures <- function(match) {
  if (is.null(match) || !nrow(match)) return(NULL)
  # At least one decimal more than was printed, so that what is seen is what was compared.
  ours <- function(x, se, printed, status) {
    if (!identical(status, "shown")) return("")
    panel_number(x, max(panel_decimals(x, se), match_parse(printed)$decimals + 1))
  }
  rows <- purrr::map(seq_len(nrow(match)), function(i) {
    m <- match[i, ]
    list(m$figure_id, m$published_estimate,
         ours(m$our_estimate, m$our_se, m$published_estimate, m$our_status), m$estimate_result,
         m$published_se, ours(m$our_se, m$our_se, m$published_se, m$our_status), m$se_result,
         if (m$withdrawn) paste("withdrawn:", m$reason) else m$refused)
  })
  panel_table(c("Figure", "Published", "Ours", "Estimate", "Published SE", "Our SE", "Standard error", "Note"),
              rows)
}

panel_result <- function(run, stale, show_review) {
  body <- tagList(
    if (!is.null(stale)) tags$p(class = "text-warning", stale),
    if (!is.null(run$sentence)) tags$p(class = "estimator-notice", run$sentence),
    if (!is.null(run$problem)) tags$p(class = "text-warning", run$problem),
    if (!is.null(run$estimates) || NROW(run$match)) tags$p(tags$strong(run$label), tags$br(),
                                                           paste0("About: ", run$population, ".")),
    panel_figures(run$match),
    if (!is.null(run$estimates)) panel_estimates(run$estimates, show_review, isTRUE(run$reviewed)))
  app_card("Result", "", body, if (is.null(stale)) "open" else "stale")
}

# R's checks on the latest design values, in the words for the analyst's screen.
panel_checks <- function(state) {
  data <- fld_data(state)
  if (is.null(data) || is.null(fld_now(state, "weight"))) {
    return(app_card("Design checks", "Waits for the data file and the weight.", NULL, "waiting"))
  }
  found <- fld_checks(state)
  counts <- tryCatch(design_counts(data, fld_decl(state, fld_now, lenient = TRUE)), error = function(e) NULL)
  app_card("Design checks", "", tagList(
    if (!is.null(counts)) tags$p(class = "small",
      paste0(counts$n_cases, " cases, ", counts$n_strata, " strata, ", counts$n_clusters,
             " first-stage units, ", counts$df, " degrees of freedom.")),
    if (!nrow(found)) tags$p(class = "small", "No findings. This does not show that the design is right.")
    else panel_findings(found)))
}

# --- the server -----------------------------------------------------------------

run_panel_server <- function(input, output, session, state, live_chat, expert = NULL) {
  live <- new.env(parent = emptyenv())
  panel_drop(live)
  live$refusals <- list()
  live$chat <- live_chat
  live$make_chat <- NULL
  live$armed <- FALSE
  live$closed <- FALSE
  rs <- reactiveValues(tick = 0L, running = FALSE, now = NULL)
  session$userData$estimator_run <- live
  session$onSessionEnded(function() {
    live$closed <- TRUE
    if (!is.null(live$ctx)) live$ctx$stop()
  })

  # Start over ends the run. Failed comparisons stay in state$attempts, refusals in live$refusals.
  observeEvent(state$restarts, {
    panel_drop(live)
    rs$running <- FALSE
    rs$tick <- rs$tick + 1L
  }, priority = 5)

  # Follows the fields and the approvals.
  observe({
    panel_approved(state)
    panel_key(state)
    shiny::isolate({
      panel_sync(state, live)
      panel_advance(state, live, rs)
    })
  })

  # One step per turn, a turn after the page has been told which.
  observe({
    if (!isTRUE(rs$running)) {
      live$armed <- FALSE
      return()
    }
    if (!live$armed) {
      live$armed <- TRUE
      invalidateLater(PANEL_STEP_MS, session)
      return()
    }
    shiny::isolate({
      if (panel_can_step(state, live)) panel_step(state, live)
      panel_advance(state, live, rs)
    })
    if (shiny::isolate(rs$running)) invalidateLater(PANEL_STEP_MS, session) else live$armed <- FALSE
  })

  observeEvent(input$propose, {
    if (!panel_filled(state) || isTRUE(rs$running)) {
      problems <- fld_request_problems(state, panel_get(state))
      if (length(problems)) showNotification(paste(problems, collapse = " "), type = "warning")
      return()
    }
    if (is.null(live_chat())) return(showNotification(PANEL_NO_KEY, type = "warning"))
    panel_propose(state, live, rs)
  })
  observeEvent(input$stop, {
    if (is.null(live$ctx)) return()
    live$ctx$stop()
    rs$running <- FALSE
    rs$tick <- rs$tick + 1L
  }, priority = 10)
  observeEvent(input$resume, {
    if (is.null(live$ctx)) return()
    live$ctx$resume()
    panel_advance(state, live, rs)
  })
  observeEvent(input$restore, {
    if (is.null(live$ctx) || isTRUE(rs$running) || !panel_can_restore(state, live)) return()
    panel_restore(state, live)
    panel_advance(state, live, rs)
  })
  observeEvent(input$answer, {
    if (is.null(live$ctx) || is.null(live$ctx$question)) return()
    typed <- trimws(input$answer_text %||% "")
    if (!nzchar(typed)) return(showNotification("Type an answer first.", type = "warning"))
    if (!panel_answer(state, live, rs, typed)) showNotification(live$ctx$message, type = "warning")
  })

  state$plan_turn <- function(msg, who) {
    shiny::isolate(panel_turn(msg, who, state, live, rs, live_chat(), expert))
  }

  has_key <- function() {
    state$key_ok
    !is.null(live_chat())
  }
  output$run <- renderUI({
    rs$tick
    panel_run_card(session$ns, state, live, rs, has_key())
  })
  output$checks <- renderUI(panel_checks(state))
  output$result <- renderUI({
    rs$tick
    run <- state$run
    data <- fld_data(state)
    # Another file voids everything computed from the one before.
    # With no file chosen (after Start over) the last result stays, out of date.
    if (is.null(run) || (!is.null(data) && !identical(run$data_id, fld_data_id(state)))) {
      return(app_card("Result", "Waits for your Approve of the summary, in the chat.", NULL, "waiting"))
    }
    if (!is.null(run$estimates)) results_shown(state)
    stale <- if (!panel_approved(state) || !identical(run$key, panel_key(state))) {
      PANEL_STALE
    } else if (panel_behind(live, run)) {
      PANEL_EARLIER_RUN
    }
    panel_result(run, stale, isTRUE(input$show_review))
  })
  output$download <- renderUI({
    rs$tick
    panel_download(session$ns, state, live)
  })
  output$report <- downloadHandler(
    filename = "estimates-report.html",
    content = function(file) {
      reason <- shiny::isolate(panel_report_reason(state, live))
      if (!is.null(reason)) stop(reason, call. = FALSE)
      estimates <- live$ctx$estimates
      live$ctx$show_review <- if (isTRUE(shiny::isolate(input$show_review))) {
        estrep_key(estimates[estimates$status == "review", ])
      }
      made <- run_report(live$ctx, file)
      if (inherits(made, "est_refusal")) stop(made$message, call. = FALSE)
    })
}

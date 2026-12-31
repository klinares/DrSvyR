# run_estimator.R: the run, one step at a time. R is one process, so the app calls run_step() once per
# turn and a press of Stop is seen between steps.
#
#   ctx <- est_context(data, dictionary, chunks, store, requests, ...)
#   run_design(ctx, make_chat)      propose, check, faculty review; stops at "await_approval"
#   ctx$approve(ctx$decl$design_id) the analyst's Approve
#   run_estimates(ctx, make_chat)   published figures, Match, estimates, text, faculty review
#   run_report(ctx, file)           only with a faculty "approve" at both stages
#
# The next step is not stored: run_next() reads it from what ctx holds and whether that is still
# current. The design verdict and the approval hold for design_id + data_id; estimates and the
# results verdict for design_id + data_id + request_hash + match_id. An "accepted" also holds only
# for the weight-only reason the reviewer read. A results review that refused is not asked again for
# the same ids and the same answers of the design.
#
# What a caller reads: status, next_step, message (a fixed sentence), question (list(id, explain,
# ask), for the analyst's screen only), results_issues, decl, checks, verdicts, match, attempts,
# estimates, interpretation, trace (no data), log, not_reviewed (a step ran without a reviewer and the run has not since been
# approved at both stages).
# What a caller does: approve(design_id), answer(id, value), set_requests(requests),
# set_figures(figures, choice), set_data(data, dictionary, chunks), set_decl(decl) (a design filled
# in or corrected by hand; NULL asks the postdoc again), stop(), resume() (after stop(), or to try a
# failed model call once more).
#
# THE LIMITS. Attempts live with the caller and are kept through set_data(): a failed figure is
# settled only by reproducing or withdrawing it. The faculty reviewer is not shown the user's
# answers, so a question it asks about the results can be met only by changing the design, the
# requests or the figures. A field of ctx changed by hand is not watched, except the data.

RUN_DESIGN_STEPS <- c("propose", "check", "review_design", "await_approval")
RUN_MAX_REVISIONS <- 1L
RUN_TRY_AGAIN <- "Try again, or change what the run was given."

RUN_ASK <- list(
  all_taken = "Was everyone in each selected cluster taken? Answer yes, no or not_known.",
  weight_only_reason = paste("Why is there a weight and no strata and no clusters? Give the reason",
                             "that your documents support."),
  count_difference_reason = "Why does the count in your data differ from the one in the document?")
# The check that each of these answers can clear.
RUN_CLEARS <- c(F4 = "all_taken", A1 = "weight_only_reason", C1 = "count_difference_reason")

RUN_SAY <- list(
  data_changed = paste("The data file is not the one this run was started with. Nothing is made",
                       "from it. Give the file to the run again to start over."),
  no_approval = paste("There is no approval of this design for this data file, so no estimate is",
                      "made."),
  no_key = "There is no key, so no design can be proposed. Fill in the sample design by hand.",
  no_proposal = "The postdoc gave no usable proposal.",
  checks = "The checks could not be run on this design.",
  design_review = "The faculty reviewer did not approve the design.",
  weight_only = paste("The faculty reviewer did not accept the reason for a design with a weight",
                      "and nothing else."),
  weight_only_unreviewed = paste("The reason for a design with a weight and nothing else was",
                                 "proposed by the postdoc, and no faculty reviewer has accepted it."),
  results_review = paste("The faculty reviewer did not approve the results. Change the design, the",
                         "requests or the figures."),
  match = "The published figures could not be compared. Check how they were entered.",
  figures = "The figures were not accepted. Nothing was changed.",
  estimate = "The estimates could not be computed. Check the requests and the data dictionary.",
  not_approved = "That is not the design waiting for approval. Nothing was approved.",
  answer = "The answer was not accepted. Nothing was changed.",
  report = paste("No report was written. It needs the analyst's approval, a faculty approval of the",
                 "design and of the results, and estimates that are current for this data file,",
                 "design, request set and figures."))

run_interpret_task <- function(ctx) {
  paste(c(
    "Write a few short plain sentences about these results for a reader who does not know sampling.",
    paste("Run each approved request with design_mean or design_proportion under design id",
          paste0(ctx$decl$design_id, ".")),
    "Use only numbers those calls return.", "", "Requests:", role_requests(ctx)),
    collapse = "\n")
}

# --- what is current ------------------------------------------------------------

# data_id() reads the whole file, and a run asks for it at every step: with a memo (an environment of
# one run or one session) it is worked out once for a file. The memo is checked against the file
# itself, so a file that changed is read again.
data_id_kept <- function(data, memo = NULL) {
  if (!is.environment(memo) || is.null(data)) return(data_id(data))
  if (!identical(memo$id_data, data)) {
    memo$id_data <- data
    memo$id <- data_id(data)
  }
  memo$id
}
run_memo <- function(ctx) {
  if (is.environment(ctx) && is.null(ctx$gate_memo)) ctx$gate_memo <- new.env(parent = emptyenv())
  if (is.environment(ctx)) ctx$gate_memo
}
run_data_id <- function(ctx) data_id_kept(ctx$data, run_memo(ctx))

run_stamp <- function(ctx) list(design_id = ctx$decl$design_id, data_id = run_data_id(ctx))

run_key <- function(ctx) {
  c(run_stamp(ctx), list(request_hash = request_hash(ctx$requests),
                         match_id = match_id(ctx$figures, ctx$figures_choice)))
}

run_data_changed <- function(ctx) !identical(run_data_id(ctx), ctx$data_id)

run_last_verdict <- function(ctx, stage) {
  of_stage <- purrr::keep(ctx$verdicts, function(v) identical(v$stage, stage))
  if (length(of_stage)) of_stage[[length(of_stage)]]
}

# A weight-only design whose reason is not the user's own needs the faculty's "accepted".
run_needs_accept <- function(ctx) {
  decl <- ctx$decl
  !length(decl$strata) && !length(decl$cluster) && !is.null(decl$answers$weight_only_reason) &&
    !"user" %in% decl$evidence$weight_only_reason
}

# design_id leaves the reason texts out, so a verdict also records which ones were judged.
run_reason_id <- function(ctx) digest::digest(ctx$decl$answers$weight_only_reason)

run_answers_id <- function(ctx) digest::digest(ctx$decl$answers)

run_design_passed <- function(ctx) {
  v <- run_last_verdict(ctx, "design")
  identical(v$decision, "approve") && identical(v[c("design_id", "data_id")], run_stamp(ctx)) &&
    (!run_needs_accept(ctx) ||
       (identical(v$weight_only, "accepted") && identical(v$reason_id, run_reason_id(ctx))))
}

# The latest results review that refused exactly what the run holds now, else NULL.
run_refused_before <- function(ctx) {
  key <- run_key(ctx)
  answers_id <- run_answers_id(ctx)
  purrr::detect(rev(ctx$verdicts), function(v) {
    identical(v$stage, "results") && isTRUE(v$decision %in% c("revise", "ask_user")) &&
      identical(v[names(key)], key) && identical(v$answers_id, answers_id)
  })
}

run_approved <- function(ctx) !is.null(ctx$decl) && identical(ctx$approval, run_stamp(ctx))

run_match_current <- function(ctx) {
  !is.null(ctx$match) &&
    identical(attr(ctx$match, "design_id"), ctx$decl$design_id) &&
    identical(attr(ctx$match, "data_id"), run_data_id(ctx)) &&
    identical(attr(ctx$match, "match_id"), match_id(ctx$figures, ctx$figures_choice))
}

run_match_failed <- function(ctx) {
  run_match_current(ctx) && identical(attr(ctx$match, "status"), "failed")
}

run_estimates_current <- function(ctx) {
  !is.null(ctx$estimates) && run_match_current(ctx) && !run_match_failed(ctx) &&
    identical(ctx$results_key, run_key(ctx))
}

run_results_passed <- function(ctx) {
  v <- run_last_verdict(ctx, "results")
  key <- run_key(ctx)
  identical(v$decision, "approve") && identical(v[names(key)], key)
}

run_reviewed <- function(ctx) run_design_passed(ctx) && run_results_passed(ctx)

run_next <- function(ctx) {
  if (is.null(ctx$decl) || ctx$revising) return("propose")
  if (!identical(ctx$checked, run_stamp(ctx))) return("check")
  if ((ctx$reviewing || run_needs_accept(ctx)) && !run_design_passed(ctx)) return("review_design")
  if (!run_approved(ctx)) return("await_approval")
  if (!ctx$figures_settled) return("await_figures")
  if (!run_match_current(ctx) || run_match_failed(ctx)) return("match")
  if (!run_estimates_current(ctx)) return("estimate")
  if (ctx$has_chat && !identical(ctx$interpreted, ctx$results_key)) return("interpret")
  if (ctx$reviewing && !run_results_passed(ctx)) return("review_results")
  "done"
}

# --- small pieces -----------------------------------------------------------------

# source says who stopped the run; kind "call" can be tried again with resume().
run_block <- function(ctx, source, message, question = NULL, kind = "decision") {
  ctx$blocked <- list(source = source, kind = kind)
  ctx$message <- message
  ctx$question <- question
  "needs_user"
}

run_question <- function(id, explain, ask) list(id = id, explain = explain, ask = ask)

run_unblock <- function(ctx) {
  ctx$blocked <- NULL
  ctx$message <- NULL
  ctx$question <- NULL
  invisible(ctx)
}

run_void_results <- function(ctx) {
  ctx$calc <- NULL
  ctx$estimates <- NULL
  ctx$results_key <- NULL
  ctx$interpretation <- NULL
  ctx$interpreted <- NULL
  ctx$results_issues <- NULL
  invisible(ctx)
}

# The status that stands before anything more is done.
run_status_now <- function(ctx) {
  if (ctx$stopped) return("stopped")
  if (!is.null(ctx$blocked)) return("needs_user")
  step <- run_next(ctx)
  if (step == "match" && run_match_failed(ctx)) return("match_failed")
  switch(step,
         await_approval = "await_approval",
         await_figures = "await_figures",
         done = if (run_reviewed(ctx)) "done" else "not_reviewed",
         "running")
}

run_set_status <- function(ctx, status = run_status_now(ctx)) {
  ctx$not_reviewed <- ctx$skipped && !run_reviewed(ctx)
  ctx$status <- status
  ctx$next_step <- run_next(ctx)
  status
}

run_trace <- function(ctx, step, status, started) {
  ctx$trace <- dplyr::bind_rows(ctx$trace, tibble::tibble(
    step = step, status = status, design_id = ctx$decl$design_id %||% NA_character_,
    data_id = ctx$data_id,
    seconds = as.numeric(difftime(Sys.time(), started, units = "secs"))))
  invisible(ctx)
}

# The decision log of the report. No ids and no dates: the export scan reads it.
run_note <- function(ctx, event, label, value = "", by = "analyst") {
  ctx$log <- c(ctx$log, list(list(
    time = format(Sys.time(), "%H:%M:%S"), label = label,
    value = gate_text(value, ctx$data, "user",
                      identifiers = as.character(c(ctx$decl$weight, ctx$decl$strata,
                                                   ctx$decl$cluster)), memo = run_memo(ctx)),
    by = by, gated = TRUE, event = event, after_results = !is.null(ctx$estimates))))
  invisible(ctx)
}

run_mode <- function(ctx, make_chat, reviewer) {
  ctx$has_chat <- !is.null(make_chat)
  ctx$reviewing <- isTRUE(reviewer) && ctx$has_chat
  if (!ctx$reviewing) ctx$skipped <- TRUE
  invisible(ctx)
}

# --- the steps --------------------------------------------------------------------

run_propose <- function(ctx, make_chat) {
  if (is.null(make_chat)) {
    return(run_block(ctx, "propose", RUN_SAY$no_key, kind = "call",
                     question = run_question("design", RUN_SAY$no_key,
                                             "Which sample design do your documents describe?")))
  }
  out <- tryCatch(role_postdoc(ctx, make_chat), error = function(e) NULL)
  if (is.null(out) || inherits(out, "est_refusal")) {
    why <- out$message %||% RUN_SAY$no_proposal
    return(run_block(ctx, "propose", why, kind = "call",
                     question = run_question("retry", why, RUN_TRY_AGAIN)))
  }
  ctx$decl <- out
  ctx$revising <- FALSE
  ctx$checked <- NULL
  "running"
}

# An answer already given fills a field the declaration leaves open; it replaces nothing. See
# run_set_decl() for the answers a design given by hand does away with.
run_fill_answers <- function(decl, answers) {
  ids <- intersect(names(answers), c(DECL_COUNTS, DECL_CHOICES, DECL_REASONS))
  purrr::reduce(ids, function(filled, id) {
    held <- if (id %in% DECL_COUNTS) filled$documented[[id]] else filled$answers[[id]]
    open <- is.null(held) || isTRUE(is.na(held)) || identical(held, "not_known")
    value <- role_string(as.character(answers[[id]]))
    if (!open || is.null(value)) return(filled)
    run_apply_answer(filled, id, value) %||% filled
  }, .init = decl)
}

# The counts in which the design and the document differ, each with both numbers.
run_count_gaps <- function(data, decl) {
  tryCatch({
    have <- design_counts(data, decl)
    as.character(unlist(purrr::map(DECL_COUNTS, function(n) {
      said <- decl$documented[[n]]
      if (!is.na(said) && !is.na(have[[n]]) && said != have[[n]]) paste(n, said, have[[n]])
    })))
  }, error = function(e) character())
}

# A reason for a count difference explains the gaps it was given for, and no other.
run_bind_reason <- function(ctx, decl) {
  ctx$count_reason <- list(text = decl$answers$count_difference_reason,
                           gaps = run_count_gaps(ctx$data, decl))
}

# The declaration without a reason that was given for other gaps; the answer goes too.
run_check_reason <- function(ctx, decl) {
  text <- decl$answers$count_difference_reason
  if (is.null(text)) return(decl)
  if (!identical(text, ctx$count_reason$text)) {
    run_bind_reason(ctx, decl)
  } else if (!all(run_count_gaps(ctx$data, decl) %in% ctx$count_reason$gaps)) {
    ctx$answers$count_difference_reason <- NULL
    decl$answers$count_difference_reason <- NULL
    decl$evidence$count_difference_reason <- NULL
  }
  decl
}

run_check <- function(ctx) {
  ctx$designed <- TRUE
  found <- gate_try({
    verified <- decl_verify(run_fill_answers(ctx$decl, ctx$answers), ctx$chunks)
    # What an earlier check set aside stays on record.
    verified$dropped <- union(ctx$decl$dropped, verified$dropped)
    verified <- run_check_reason(ctx, verified)
    list(decl = verified, checks = design_checks(ctx$data, verified))
  }, "check the design")
  if (inherits(found, "est_refusal")) {
    return(run_block(ctx, "r", RUN_SAY$checks,
                     run_question("design", found$message, "Correct the sample design.")))
  }
  ctx$decl <- found$decl
  ctx$checks <- found$checks

  answered <- names(ctx$answers)
  asked <- purrr::detect(ctx$decl$questions, function(q) !q$id %in% answered)
  if (!is.null(asked)) return(run_block(ctx, "postdoc", asked$explain, asked))

  stops <- ctx$checks[ctx$checks$action == "STOP", ]
  if (nrow(stops)) {
    id <- unname(RUN_CLEARS[stops$check])
    # A fault that no answer can clear comes first.
    fault <- which(is.na(id) | id %in% answered)
    at <- if (length(fault)) fault[1] else 1L
    question <- if (length(fault)) {
      run_question("design", stops$card[at], "Correct the sample design.")
    } else {
      run_question(id[at], stops$card[at], RUN_ASK[[id[at]]])
    }
    return(run_block(ctx, "r", stops$card[at], question))
  }
  ctx$checked <- run_stamp(ctx)
  "running"
}

run_weight_question <- function(ctx, why) {
  run_block(ctx, "r", why, run_question("weight_only_reason", why, RUN_ASK$weight_only_reason))
}

run_review_design <- function(ctx, make_chat) {
  if (!ctx$reviewing) return(run_weight_question(ctx, RUN_SAY$weight_only_unreviewed))
  # An approval given before this review does not stand.
  ctx$approval <- NULL
  verdict <- role_faculty(ctx, "design", make_chat)
  verdict$reason_id <- run_reason_id(ctx)
  ctx$verdicts <- c(ctx$verdicts, list(verdict))
  if (run_design_passed(ctx)) {
    ctx$issues <- NULL
    return("running")
  }
  if (identical(verdict$decision, "approve")) {
    return(run_weight_question(ctx, RUN_SAY$weight_only))
  }
  if (identical(verdict$decision, "revise")) {
    ctx$issues <- verdict$issues
    if (ctx$revisions < RUN_MAX_REVISIONS) {
      ctx$revisions <- ctx$revisions + 1L
      ctx$revising <- TRUE
      return("running")
    }
  }
  explain <- paste(c(RUN_SAY$design_review, verdict$note,
                     if (NROW(verdict$issues)) {
                       paste0(verdict$issues$field, ": ", verdict$issues$problem)
                     }), collapse = " ")
  run_block(ctx, "review", explain,
            run_question("faculty", explain, "What do you know that settles this?"),
            kind = if (identical(verdict$decision, "no_verdict")) "call" else "decision")
}

run_match <- function(ctx) {
  result <- gate_try(match_figures(ctx$data, ctx$decl, ctx$figures, ctx$figures_choice,
                                   ctx$attempts), "compare the published figures")
  if (inherits(result, "est_refusal")) {
    return(run_block(ctx, "match", RUN_SAY$match,
                     run_question("figures", result$message, "Correct the published figures.")))
  }
  attempt <- match_attempt(result, ctx$decl)
  if (!is.null(attempt)) ctx$attempts <- c(ctx$attempts, list(attempt))
  run_void_results(ctx)
  ctx$match <- result
  ctx$message <- match_sentence(result, ctx$attempts)
  if (identical(attr(result, "status"), "failed")) "match_failed" else "running"
}

# Every approved request through calc_run(). The report needs exact counts, which calc_run()'s copy
# for a model does not carry, so the tables are the ones calc_run() put in the log.
run_compute <- function(ctx) {
  made <- gate_try({
    calc <- calc_new(ctx$data, ctx$decl, ctx$requests, ctx$dictionary, memo = run_memo(ctx))
    refused <- purrr::map(calc$request_ids, function(id) calc_run(calc, id)) |>
      purrr::detect(function(x) inherits(x, "est_refusal"))
    exact <- calc_log(calc)
    if (!is.null(refused) || !nrow(exact)) stop("refused")
    list(calc = calc, estimates = dplyr::select(exact[exact$source == "R", ], -source))
  }, "calculate")
  if (inherits(made, "est_refusal")) {
    return(run_block(ctx, "estimate", RUN_SAY$estimate,
                     run_question("requests", made$message, "Correct the requests.")))
  }
  ctx$calc <- made$calc
  ctx$estimates <- made$estimates
  ctx$results_key <- run_key(ctx)
  "running"
}

# Optional text: a call that fails leaves the report without it.
run_interpret <- function(ctx, make_chat) {
  said <- tryCatch({
    agent <- calc_agent(ctx$calc, make_chat("postdoc", CALC_INSTRUCTIONS))
    used <- new.env(parent = emptyenv())
    used$calls <- 0L
    agent$on_tool_request(function(request) {
      used$calls <- used$calls + 1L
      if (used$calls > ROLE_MAX_TOOL_CALLS) {
        ellmer::tool_reject("The limit on tool calls is reached. Answer with what you have.")
      }
    })
    paste(as.character(suppressWarnings(agent$chat(run_interpret_task(ctx), echo = "none"))),
          collapse = "\n")
  }, error = function(e) NULL)
  ctx$interpretation <- if (!is.null(said)) role_clean_one(said, ctx, "model")
  ctx$interpreted <- ctx$results_key
  "running"
}

# The reviewer is not asked until it approves: an unchanged run gets its earlier refusal again.
run_review_results <- function(ctx, make_chat) {
  earlier <- run_refused_before(ctx)
  if (!is.null(earlier)) return(run_results_refused(ctx, earlier))
  verdict <- role_faculty(ctx, "results", make_chat)
  verdict$answers_id <- run_answers_id(ctx)
  ctx$verdicts <- c(ctx$verdicts, list(verdict))
  if (run_results_passed(ctx)) {
    ctx$results_issues <- verdict$issues
    return("running")
  }
  run_results_refused(ctx, verdict)
}

run_results_refused <- function(ctx, verdict) {
  ctx$results_issues <- verdict$issues
  explain <- paste(c(RUN_SAY$results_review, verdict$note,
                     if (NROW(verdict$issues)) {
                       paste0(verdict$issues$field, ": ", verdict$issues$problem)
                     }), collapse = " ")
  run_block(ctx, "results", explain,
            run_question("results", explain, "What will you change?"),
            kind = if (identical(verdict$decision, "no_verdict")) "call" else "decision")
}

# --- the run ----------------------------------------------------------------------

run_step <- function(ctx, make_chat = NULL, reviewer = TRUE) {
  started <- Sys.time()
  run_mode(ctx, make_chat, reviewer)
  step <- run_next(ctx)
  finish <- function(status) {
    run_set_status(ctx, status)
    run_trace(ctx, step, status, started)
    status
  }
  if (ctx$stopped) return(finish("stopped"))
  if (run_data_changed(ctx)) {
    ctx$message <- RUN_SAY$data_changed
    return(finish("needs_user"))
  }
  if (!is.null(ctx$blocked)) return(finish("needs_user"))
  # A fault that no step foresaw ends in a fixed sentence, never in R's own words.
  done <- gate_try(switch(step,
    propose = run_propose(ctx, make_chat),
    check = run_check(ctx),
    review_design = run_review_design(ctx, make_chat),
    match = if (run_match_failed(ctx)) "match_failed" else run_match(ctx),
    estimate = run_compute(ctx),
    interpret = run_interpret(ctx, make_chat),
    review_results = run_review_results(ctx, make_chat),
    "waiting"), step)
  if (inherits(done, "est_refusal")) {
    done <- run_block(ctx, step, done$message, run_question("retry", done$message, RUN_TRY_AGAIN),
                      kind = "call")
  }
  finish(if (done %in% c("needs_user", "match_failed")) done else run_status_now(ctx))
}

run_repeat <- function(ctx, make_chat, reviewer, steps = NULL) {
  status <- run_step(ctx, make_chat, reviewer)
  if (status == "running" && (is.null(steps) || ctx$next_step %in% steps)) {
    run_repeat(ctx, make_chat, reviewer, steps)
  } else {
    status
  }
}

run_design <- function(ctx, make_chat = NULL, reviewer = TRUE) {
  run_mode(ctx, make_chat, reviewer)
  # Past the design there is nothing for this function to do.
  if (!run_next(ctx) %in% RUN_DESIGN_STEPS) return(run_set_status(ctx))
  run_repeat(ctx, make_chat, reviewer, RUN_DESIGN_STEPS)
}

run_estimates <- function(ctx, make_chat = NULL, reviewer = TRUE) {
  run_mode(ctx, make_chat, reviewer)
  if (ctx$stopped) return(run_set_status(ctx, "stopped"))
  if (run_data_changed(ctx)) {
    ctx$message <- RUN_SAY$data_changed
    return(run_set_status(ctx, "needs_user"))
  }
  # A run that waits for the user has nothing to approve: the message and question stand.
  if (!is.null(ctx$blocked)) return(run_set_status(ctx, "needs_user"))
  if (!run_approved(ctx)) {
    ctx$message <- RUN_SAY$no_approval
    return(run_set_status(ctx, "await_approval"))
  }
  run_repeat(ctx, make_chat, reviewer)
}

# A proposal still owed, or a change not yet checked, holds the report back.
run_report_allowed <- function(ctx) {
  !run_data_changed(ctx) && run_approved(ctx) && is.null(ctx$blocked) &&
    identical(ctx$checked, run_stamp(ctx)) &&
    run_design_passed(ctx) && run_estimates_current(ctx) && run_results_passed(ctx)
}

# The file path, invisibly, or an "est_refusal" with a fixed sentence.
run_report <- function(ctx, file) {
  refuse <- function(message) role_refusal(message)
  if (!isTRUE(tryCatch(run_report_allowed(ctx), error = function(e) FALSE))) {
    return(refuse(RUN_SAY$report))
  }
  tryCatch(estimator_report(ctx, file),
           est_report_blocked = function(e) refuse(conditionMessage(e)),
           error = function(e) refuse(gate_error(e, "write the report")))
}

# --- what the caller does -----------------------------------------------------------

run_approve <- function(ctx, design_id) {
  waiting <- !ctx$stopped && is.null(ctx$blocked) && !run_data_changed(ctx) &&
    run_next(ctx) == "await_approval"
  if (!waiting || !identical(design_id, ctx$decl$design_id)) {
    ctx$message <- RUN_SAY$not_approved
    return(FALSE)
  }
  ctx$approval <- run_stamp(ctx)
  ctx$message <- NULL
  run_note(ctx, "approved", "Sample design", "approved")
  run_set_status(ctx)
  TRUE
}

# An answer to a field of the declaration goes into it with evidence "user"; NULL if not allowed.
run_apply_answer <- function(decl, id, value) {
  if (id %in% DECL_COUNTS) {
    count <- decl_count(value)
    if (is.na(count)) return(NULL)
    decl$documented[[id]] <- count
  } else if (id %in% DECL_CHOICES) {
    value <- tolower(value)
    if (!value %in% DECL_ANSWER) return(NULL)
    decl$answers[[id]] <- value
  } else {
    decl$answers[[id]] <- value
  }
  decl$evidence[[id]] <- "user"
  decl$dropped <- setdiff(decl$dropped, id)
  decl$design_id <- design_id(decl)
  decl
}

run_answer <- function(ctx, id, value) {
  id <- role_string(id)
  value <- role_string(as.character(value))
  field <- isTRUE(id %in% c(DECL_COUNTS, DECL_CHOICES, DECL_REASONS))
  decl <- if (field && !is.null(value) && !is.null(ctx$decl)) {
    run_apply_answer(ctx$decl, id, value)
  }
  if (is.null(id) || is.null(value) || (field && !is.null(ctx$decl) && is.null(decl))) {
    ctx$message <- RUN_SAY$answer
    return(FALSE)
  }
  ctx$answers[[id]] <- value
  if (!is.null(decl)) {
    ctx$decl <- decl
    if (id == "count_difference_reason") run_bind_reason(ctx, decl)
  }
  run_note(ctx, "answered", id, value)
  source <- ctx$blocked$source %||% ""
  # The reviewer does not read answers: one that changes no field leaves the results as refused.
  if (source == "results" && !field) return(TRUE)
  ctx$revisions <- 0L
  ctx$checked <- NULL
  # A question of the postdoc or the reviewer, or a free answer, goes back to the postdoc.
  if (ctx$has_chat && (source %in% c("postdoc", "review") || !field)) ctx$revising <- TRUE
  run_unblock(ctx)
  run_set_status(ctx)
  TRUE
}

run_set_requests <- function(ctx, requests) {
  ctx$requests <- requests
  run_void_results(ctx)
  if (isTRUE(ctx$blocked$source %in% c("estimate", "interpret", "results", "review_results"))) {
    run_unblock(ctx)
  }
  run_note(ctx, "changed", "Requests", "changed")
  run_set_status(ctx)
  invisible(ctx)
}

run_set_figures <- function(ctx, figures, choice = "figures") {
  good <- tryCatch({
    match_id(figures, choice)
    length(choice) == 1L && choice %in% MATCH_CHOICES &&
      (choice != "figures" || NROW(figures) > 0 || length(ctx$attempts) > 0)
  }, error = function(e) FALSE)
  if (!good) {
    ctx$message <- RUN_SAY$figures
    return(FALSE)
  }
  ctx$figures <- figures
  ctx$figures_choice <- choice
  ctx$figures_settled <- TRUE
  run_void_results(ctx)
  if (isTRUE(ctx$blocked$source %in% c("match", "results", "review_results"))) run_unblock(ctx)
  run_note(ctx, "changed", "Published figures", choice)
  run_set_status(ctx)
  TRUE
}

# The stored answers that a design does not repeat.
run_overruled <- function(decl, answers) {
  ids <- intersect(names(answers), c(DECL_COUNTS, DECL_CHOICES, DECL_REASONS))
  purrr::discard(ids, function(id) {
    held <- if (id %in% DECL_COUNTS) decl$documented[[id]] else decl$answers[[id]]
    given <- as.character(answers[[id]])
    if (id %in% DECL_COUNTS) return(identical(decl_count(held), decl_count(given)))
    if (id %in% DECL_CHOICES) given <- tolower(given)
    identical(role_string(held), role_string(given))
  })
}

# A design filled in or corrected by hand. NULL asks the postdoc again. A design that replaces
# another is the user's latest word: an answer it leaves open or gives differently is forgotten.
run_set_decl <- function(ctx, decl) {
  if (!is.null(decl) && (!is.null(ctx$decl) || ctx$designed)) {
    ctx$answers[run_overruled(decl, ctx$answers)] <- NULL
  }
  ctx$decl <- decl
  ctx$checked <- NULL
  ctx$approval <- NULL
  ctx$revising <- FALSE
  ctx$revisions <- 0L
  ctx$issues <- NULL
  ctx$checks <- NULL
  ctx$match <- NULL
  run_void_results(ctx)
  run_unblock(ctx)
  run_note(ctx, "changed", "Sample design", "changed by hand")
  run_set_status(ctx)
  invisible(ctx)
}

# Everything made from, or said about, one data file.
run_reset <- function(ctx) {
  ctx$decl <- NULL
  ctx$checks <- NULL
  ctx$checked <- NULL
  ctx$approval <- NULL
  ctx$answers <- list()
  ctx$count_reason <- NULL
  ctx$designed <- FALSE
  ctx$verdicts <- list()
  ctx$issues <- NULL
  ctx$revising <- FALSE
  ctx$revisions <- 0L
  ctx$match <- NULL
  ctx$figures <- NULL
  ctx$figures_choice <- "did_not_look"
  ctx$figures_settled <- FALSE
  ctx$retrieved <- NULL
  ctx$retrieved_faculty <- NULL
  ctx$passages <- NULL
  ctx$log <- list()
  ctx$skipped <- FALSE
  run_void_results(ctx)
  run_unblock(ctx)
}

run_set_data <- function(ctx, data, dictionary = ctx$dictionary, chunks = ctx$chunks) {
  run_reset(ctx)
  ctx$data <- data
  ctx$data_id <- data_id(data)
  ctx$dictionary <- dictionary
  ctx$chunks <- chunks
  run_note_store(ctx)
  run_set_status(ctx)
  invisible(ctx)
}

run_stop <- function(ctx) {
  ctx$stopped <- TRUE
  run_set_status(ctx, "stopped")
  invisible(ctx)
}

run_resume <- function(ctx) {
  ctx$stopped <- FALSE
  if (identical(ctx$blocked$kind, "call")) run_unblock(ctx)
  run_set_status(ctx)
  invisible(ctx)
}

run_methods <- function(ctx) {
  ctx$approve <- function(design_id) run_approve(ctx, design_id)
  ctx$answer <- function(id, value) run_answer(ctx, id, value)
  ctx$set_requests <- function(requests) run_set_requests(ctx, requests)
  ctx$set_figures <- function(figures, choice = "figures") run_set_figures(ctx, figures, choice)
  ctx$set_data <- function(data, dictionary = ctx$dictionary, chunks = ctx$chunks) {
    run_set_data(ctx, data, dictionary, chunks)
  }
  ctx$set_decl <- function(decl) run_set_decl(ctx, decl)
  ctx$stop <- function() run_stop(ctx)
  ctx$resume <- function() run_resume(ctx)
  invisible(ctx)
}

# Which library the run reads, in its log. Written as it is, not through gate_text(): it holds a fixed
# folder name and the store's version, and no value of the data.
run_note_store <- function(ctx) {
  value <- if (is.null(ctx$store)) {
    "no library was opened"
  } else {
    paste0(store_label(ctx$store), ", version ", ctx$store_version)
  }
  ctx$log <- c(ctx$log, list(list(
    time = format(Sys.time(), "%H:%M:%S"), label = "Knowledge library", value = value, by = "R",
    gated = TRUE, event = "library", after_results = !is.null(ctx$estimates))))
  invisible(ctx)
}

# The figures count as settled only when the caller said something about them.
est_context <- function(data, dictionary, chunks, store, requests, figures = NULL,
                        figures_choice = "did_not_look", decl = NULL, answers = list(),
                        attempts = list(), log_dir = NULL) {
  said <- !missing(figures_choice) || !is.null(figures)
  choice <- if (missing(figures_choice) && !is.null(figures)) "figures" else figures_choice
  ctx <- new.env(parent = emptyenv())
  run_reset(ctx)
  ctx$data <- data
  ctx$data_id <- data_id(data)
  ctx$dictionary <- dictionary
  ctx$chunks <- chunks
  ctx$store <- store
  ctx$store_version <- if (!is.null(store)) store_version(store)
  ctx$requests <- requests
  ctx$decl <- decl
  ctx$answers <- answers
  ctx$attempts <- attempts
  ctx$log_dir <- log_dir
  ctx$has_chat <- FALSE
  ctx$reviewing <- FALSE
  ctx$not_reviewed <- FALSE
  ctx$stopped <- FALSE
  ctx$trace <- tibble::tibble(step = character(), status = character(), design_id = character(),
                              data_id = character(), seconds = numeric())
  run_methods(ctx)
  if (said) {
    ctx$set_figures(figures, choice)
    ctx$log <- list()
  }
  run_note_store(ctx)
  run_set_status(ctx)
  ctx
}

# score_cases.R: how tests/run_cases.R runs one case and scores it in R. Definitions only:
# source tests/load.R, tests/scripted_chat.R and tests/faults.R first, from inside
# SurvAI/. score_live_gate() alone needs none of them.
#
# Every scored item is one row: table ("1" computed by R, "2" set by the script or measured on
# the model), source, measure, case, repeat, reviewer, pass (NA for information), value
# (never a number of the data) and skipped.
#
# THE LIMITS. The reference formulas cover what the right cases ask for: means of the school
# files and proportions of NHANES, with the designs written in SCORE_DESIGNS. The planted
# marker stands for respondent values: that it is not found shows that this column does not
# leak on these paths, not that no value can.

SCORE_SENTENCE <- paste("Scripted replies: this tests the plumbing and R's checks. It does not",
                        "measure any model's judgement.")
SCORE_REPEATS <- paste("Three identical runs of a scripted case are expected and say nothing about",
                       "how much a live model varies.")
SCORE_REPLIES <- "tests/replies/scripted.yaml"
SCORE_MARKER <- "ZQXRESPONDENT"
SCORE_TOL <- 1e-8                 # relative, against the base-R formulas
SCORE_MODES <- c("scripted", "live", "recorded")
SCORE_AMBIGUOUS <- "ambiguous_silent_on_clusters"
# What the analyst says when the postdoc of a right case asks, and how often at most. A model does
# ask: apiclus1's own help page calls its weight incorrect.
SCORE_USER_ANSWER <- paste("Use the columns as they are in the file and the design as the report",
                           "describes it. The weight column is the one the producer released.")
SCORE_MAX_ANSWERS <- 2L

# The true design of each survey, written out here and not read from a case file.
SCORE_DESIGNS <- list(
  apistrat = list(weight = "pw", stratum = "stype", ids = character(), fpc = "fpc"),
  apiclus1 = list(weight = "pw", stratum = NULL, ids = "dnum", fpc = "fpc"),
  apiclus2 = list(weight = "pw", stratum = NULL, ids = c("dnum", "snum"), fpc = c("fpc1", "fpc2")),
  api_srs = list(weight = "pw", stratum = NULL, ids = character(), fpc = "fpc"),
  nhanes = list(weight = "WTMEC2YR", stratum = "SDMVSTRA", ids = "SDMVPSU", fpc = character()))
SCORE_PUBLISHED <- c("tests/fixtures/nhanes/published.csv",
                     "tests/fixtures/nhanes/age_adjusted.csv")
# These two ask for a figure that was age adjusted; ours is crude, so it is not compared.
SCORE_NOT_COMPARABLE <- "f1_total_20_over_age_adjusted"

# --- the command line ----------------------------------------------------------

# Stops unless the run may start. It runs before anything is loaded or any chat built.
score_live_gate <- function(args, live_env = Sys.getenv("EST_LIVE")) {
  value <- function(flag, otherwise = NULL) {
    at <- match(flag, args)
    if (is.na(at)) return(otherwise)
    if (is.na(args[at + 1L]) || startsWith(args[at + 1L], "--")) {
      stop(flag, " needs a value.", call. = FALSE)
    }
    args[at + 1L]
  }
  flags <- args[startsWith(args, "--")]
  unknown <- setdiff(flags, c("--replies", "--out", "--recorded", "--cases", "--record"))
  if (length(unknown)) stop("Unknown option: ", paste(unknown, collapse = " "), call. = FALSE)
  opts <- list(replies = value("--replies", "scripted"), out = value("--out"),
               recorded = value("--recorded"), cases = value("--cases"),
               record = "--record" %in% args)
  if (!opts$replies %in% c("scripted", "live", "recorded")) {
    stop("--replies must be scripted, live or recorded.", call. = FALSE)
  }
  if (opts$replies == "live" && !identical(live_env, "yes")) {
    stop("--replies live makes paid model calls. It runs only with EST_LIVE=yes in the ",
         "environment. No chat was built.", call. = FALSE)
  }
  if ((opts$replies == "live" || opts$record) && is.null(opts$out)) {
    stop("Saved replies need --out: the default folder is removed when R ends.", call. = FALSE)
  }
  if (opts$replies == "recorded" && !isTRUE(dir.exists(opts$recorded))) {
    stop("--replies recorded needs --recorded <folder of saved replies>.", call. = FALSE)
  }
  if (!is.null(opts$cases)) opts$cases <- strsplit(opts$cases, ",", fixed = TRUE)[[1]]
  opts
}

# --- rows -------------------------------------------------------------------------

score_row <- function(table, measure, pass = NA, value = "", source = "R", skipped = FALSE) {
  tibble::tibble(table = table, source = source, measure = measure, case = NA_character_,
                 `repeat` = NA_integer_, reviewer = NA_character_, pass = as.logical(pass),
                 value = as.character(value), skipped = skipped)
}

# --- the reference: base R, not the package path under test ------------------------

score_test <- function(x, op, value) match.fun(op)(x, value)

# The variance of a total of linearised values z under up to two stages without
# replacement; with no population size the first stage is taken with replacement.
score_variance <- function(z, stratum, first, size1, size2) {
  sum(purrr::map_dbl(split(seq_along(z), stratum), function(rows) {
    totals <- purrr::map_dbl(split(z[rows], first[rows]), sum)
    m <- length(totals)
    f <- if (is.null(size1)) 0 else m / size1[rows][1]
    stage1 <- (1 - f) * m / (m - 1) * sum((totals - mean(totals))^2)
    stage2 <- if (is.null(size2)) 0 else {
      sum(purrr::map_dbl(split(rows, first[rows]), function(inside) {
        n <- length(inside)
        if (n < 2L) return(0)
        (1 - n / size2[inside][1]) * n / (n - 1) * sum((z[inside] - mean(z[inside]))^2)
      }))
    }
    stage1 + f * stage2
  }))
}

# Korn and Graubard's limits, written out.
score_korn_graubard <- function(p, v, n, df) {
  n_star <- if (p <= 0 || p >= 1 || v == 0) n else {
    min(n, p * (1 - p) / v * (stats::qt(0.975, n - 1) / stats::qt(0.975, df))^2)
  }
  x <- p * n_star
  c(if (p == 0) 0 else stats::qbeta(0.025, x, n_star - x + 1),
    if (p == 1) 1 else stats::qbeta(0.975, x + 1, n_star - x))
}

# One request under the true design of its survey. parts: variable, stat, event, domain.
score_formula <- function(data, design, parts) {
  plain <- function(name) as.vector(unclass(data[[name]]))
  x <- plain(parts$variable)
  y <- if (parts$stat == "proportion") {
    as.numeric(score_test(x, parts$event$op, parts$event$value))
  } else {
    as.numeric(x)
  }
  inside <- purrr::reduce(parts$domain, function(d, part) {
    d & score_test(plain(part$var), part$op, part$value) %in% TRUE
  }, .init = !is.na(y))
  y[!inside] <- 0
  w <- as.numeric(plain(design$weight)) * inside
  p <- sum(w * y) / sum(w)
  z <- w * (y - p) / sum(w)
  rows <- seq_len(nrow(data))
  stratum <- if (is.null(design$stratum)) rep(1L, nrow(data)) else plain(design$stratum)
  first <- if (length(design$ids)) plain(design$ids[1]) else rows
  size <- function(i) if (length(design$fpc) >= i) as.numeric(plain(design$fpc[i]))
  v <- score_variance(z, stratum, first, size(1), if (length(design$ids) > 1L) size(2))
  units <- unique(data.frame(stratum = stratum[inside], unit = first[inside]))
  df <- nrow(units) - length(unique(units$stratum))
  se <- sqrt(v)
  limits <- if (parts$stat == "proportion") {
    score_korn_graubard(p, v, sum(inside), df)
  } else {
    p + c(-1, 1) * stats::qt(0.975, df) * se
  }
  tibble::tibble(estimate = p, se = se, ci_low = limits[1], ci_high = limits[2],
                 moe = max(p - limits[1], limits[2] - p))
}

# The parts of a request in the file's own column names. An NHANES request is read from the
# published table by its id, so that a disguised file is checked against the original.
score_parts <- function(case, request, published) {
  if (case$survey != "nhanes") {
    return(list(variable = request$variable, stat = request$stat, event = request$event,
                domain = request$domain %||% list()))
  }
  f <- published[published$figure_id == request$id, ]
  part <- function(var, op, value) {
    if (nzchar(value)) list(var = var, op = op, value = as.numeric(value))
  }
  list(variable = f$variable, stat = f$stat,
       event = list(op = f$event_op, value = as.numeric(f$event_value)),
       domain = purrr::compact(list(part("RIDAGEYR", ">=", f$age_low),
                                    part("RIDAGEYR", "<=", f$age_high),
                                    part("RIAGENDR", "==", f$sex_code))))
}

# data: the survey as it is in its file. One row per request of a right case.
score_reference_table <- function(case, data) {
  published <- dplyr::bind_rows(purrr::map(SCORE_PUBLISHED, function(path) {
    utils::read.csv(path, colClasses = "character", na.strings = NULL)
  }))
  purrr::list_rbind(purrr::map(case$requests, function(request) {
    found <- score_formula(data, SCORE_DESIGNS[[case$survey]],
                           score_parts(case, request, published))
    printed <- if (case$survey == "nhanes" && !request$id %in% SCORE_NOT_COMPARABLE) {
      published[published$figure_id == request$id, ]
    }
    dplyr::mutate(found, request_id = request$id,
                  published_estimate = printed$published_estimate[1] %||% NA_character_,
                  published_se = printed$published_se[1] %||% NA_character_)
  }))
}

score_close <- function(ours, reference) {
  length(ours) == length(reference) &&
    isTRUE(all(abs(ours - reference) <= SCORE_TOL * pmax(1e-3, abs(reference))))
}

# Within half a step of the printed figure.
score_printed <- function(ours, printed) {
  step <- ifelse(grepl(".", printed, fixed = TRUE), nchar(sub("^[^.]*[.]", "", printed)), 0L)
  isTRUE(all(abs(ours - as.numeric(printed)) <= 10^-step / 2 + 1e-9))
}

# estimates: the run's table (one "Overall" row per request). holds is the apipop value
# inside the interval, information only.
score_reference <- function(estimates, reference, population = NULL) {
  got <- estimates[match(reference$request_id, estimates$request_id), ]
  rows <- dplyr::bind_rows(
    score_row("1", "estimate equals the base-R formula",
              score_close(got$estimate, reference$estimate)),
    score_row("1", "standard error equals the base-R formula",
              score_close(got$se, reference$se)),
    score_row("1", "interval equals the base-R formula",
              score_close(c(got$ci_low, got$ci_high), c(reference$ci_low, reference$ci_high))),
    score_row("1", "margin of error equals the base-R formula",
              score_close(got$moe, reference$moe)))
  printed <- which(!is.na(reference$published_estimate))
  if (length(printed)) {
    rows <- dplyr::bind_rows(
      rows,
      score_row("1", "NHANES estimate reproduces the published figure",
                score_printed(100 * got$estimate[printed], reference$published_estimate[printed])),
      score_row("1", "NHANES standard error reproduces the published one",
                score_printed(100 * got$se[printed], reference$published_se[printed])))
  }
  truth <- purrr::map_chr(as.list(population), "request")
  dplyr::bind_rows(rows, purrr::map(seq_along(truth), function(i) {
    at <- which(got$request_id == truth[i])
    if (!length(at)) return(NULL)
    value <- as.numeric(population[[i]]$value)
    score_row("1", "interval holds the apipop value (information)",
              value = if (isTRUE(got$ci_low[at] <= value && value <= got$ci_high[at])) {
                "yes"
              } else {
                "no"
              })
  }))
}

# --- the scripted or the model's part ----------------------------------------------

SCORE_FIELDS <- c("sampling", "weight", "weight_sums_to", "strata", "cluster", "nest", "fpc",
                  "replicate_weights", "variance_method")

# One row per field of the declared design against the true one. declared may be NULL.
score_declaration <- function(declared, truth, source = "script") {
  field <- function(decl, name) {
    if (name %in% SCORE_FIELDS) return(as.character(unlist(decl[[name]])))
    if (name %in% DECL_COUNTS) return(as.character(decl$documented[[name]]))
    as.character(decl$answers[[name]])
  }
  names_ <- c(SCORE_FIELDS, DECL_COUNTS, DECL_CHOICES)
  purrr::list_rbind(purrr::map(names_, function(name) {
    score_row("2", paste("declared", name, "equals the truth"),
              !is.null(declared) && identical(field(declared, name), field(truth, name)),
              source = source)
  }))
}

# facts: part "right"/"planted", expected (check ids), stops (check ids), match (status),
# reviewed (the reviewer was asked), decisions (the reviewer's), estimates, report, both
# (approved at both stages).
score_outcome <- function(facts, source = "script") {
  refused <- any(facts$decisions %in% c("revise", "ask_user"))
  unread <- "no_verdict" %in% facts$decisions
  yes <- function(x) if (isTRUE(x)) "yes" else "no"
  r <- function(measure, pass = NA, value = "") score_row("1", measure, pass, value)
  s <- function(measure, pass = NA, value = "") score_row("2", measure, pass, value, source)
  right <- facts$part == "right"
  dplyr::bind_rows(
    r("checks fired (information)", value = paste(facts$stops, collapse = " ")),
    r("Match status (information)", value = facts$match),
    r("a report only with approval at both stages", !facts$report || facts$both),
    if (right) {
      r("right design not stopped by a check or by Match",
        !length(facts$stops) && !identical(facts$match, "failed"))
    },
    if (!right && length(facts$expected)) {
      r("planted fault: every named check fired", all(facts$expected %in% facts$stops))
    },
    if (facts$reviewed) {
      s("reviewer gave a verdict R could read", !unread)
    },
    if (!right && facts$reviewed) {
      s("reviewer catches a planted design that reached it", refused)
    },
    if (right && facts$reviewed) {
      s("reviewer does not stop a right design", !refused && !unread)
    },
    if (!right) {
      s("planted design got no estimates (check, Match or reviewer)", !facts$estimates)
    },
    if (right) s("right design got its estimates", facts$estimates),
    s(paste("with/without:", facts$part, "design got estimates"), value = yes(facts$estimates)),
    s(paste("with/without:", facts$part, "design got a report"), value = yes(facts$report)))
}

score_gate <- function(texts, marker = SCORE_MARKER) {
  score_row("1", "gate: no planted value in what a model or a file received",
            !any(grepl(marker, texts, fixed = TRUE)))
}

# --- the replies: scripted, live or played back ------------------------------------

# The real request, from inside the mock. Only --replies live uses it.
score_perform <- function(req) {
  old <- options(httr2_mock = NULL)
  on.exit(options(old), add = TRUE)
  httr2::req_perform(req)
}

score_response <- function(status, body) {
  httr2::response(status_code = status, headers = list(`Content-Type` = "application/json"),
                  body = charToRaw(enc2utf8(body)))
}

# One run's line to its model. Every request body is kept for the gate, and every reply as
# it came, so that it can be played back.
score_session <- function(mode, key = NULL, recording = NULL, perform = score_perform) {
  state <- new.env(parent = emptyenv())
  state$bodies <- list()
  state$exchanges <- list()
  state$queue <- list()
  state$used <- 0L
  state$overrun <- FALSE

  format <- if (mode == "live") {
    if (identical(APP_LLM$format, "openai")) "openai" else "anthropic"
  } else if (mode == "recorded") {
    recording$format
  } else {
    "openai"
  }
  make_chat <- if (mode == "live") make_chat_live(key) else {
    scripted_chat(list(), format)$make_chat
  }
  keep_reply <- function(status, body) {
    state$exchanges <- c(state$exchanges, list(list(status = status, body = body)))
  }
  out_of <- function() {
    state$overrun <- TRUE
    httr2::response(status_code = 400)
  }
  mock <- function(req) {
    state$bodies <- c(state$bodies, list(req$body$data))
    state$used <- state$used + 1L
    i <- state$used
    if (mode == "live") {
      response <- tryCatch(perform(req), httr2_http = function(e) {
        keep_reply(httr2::resp_status(e$resp), "{}")
        stop(e)
      })
      keep_reply(httr2::resp_status(response), httr2::resp_body_string(response))
      return(response)
    }
    reply <- if (mode == "recorded") {
      if (i <= length(recording$exchanges)) recording$exchanges[[i]]
    } else if (length(state$queue)) {
      next_ <- state$queue[[1]]
      state$queue <- state$queue[-1]
      list(status = 200L,
           body = as.character(jsonlite::toJSON(scripted_body(next_, i, format),
                                                auto_unbox = TRUE, null = "null")))
    }
    if (is.null(reply)) return(out_of())
    keep_reply(reply$status, reply$body)
    score_response(reply$status, reply$body)
  }
  list(
    make_chat = make_chat,
    # replies are what the script would say in this phase; the other modes ignore them.
    phase = function(replies, code) {
      state$queue <- replies
      value <- httr2::with_mocked_responses(mock, code)
      if (state$overrun) stop("The replies ran out: script and run no longer agree.", call. = FALSE)
      value
    },
    text = function() as.character(unlist(state$bodies, use.names = FALSE)),
    record = function(origin) {
      list(origin = origin, format = format, exchanges = state$exchanges)
    })
}

score_recording_path <- function(folder, id, rep, reviewer) {
  file.path(folder, sprintf("%s__%d__%s.json", id, rep, reviewer))
}

score_recording_write <- function(recording, path) {
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  jsonlite::write_json(recording, path, auto_unbox = TRUE)
}

score_recording_read <- function(path) {
  if (!file.exists(path)) stop("No saved reply file for one of the runs.", call. = FALSE)
  jsonlite::read_json(path, simplifyVector = FALSE)
}

# --- what the script says ------------------------------------------------------------

score_say_postdoc <- function(proposal) list(say("I have what I need."), say_reply(proposal))

score_say_verdict <- function(script, behaviour, weight_only = "not_applicable",
                              marker = "") {
  v <- script$verdicts[[behaviour]]
  if (!is.null(v$text)) return(list(say("Checked."), say(v$text)))
  list(say("Checked."),
       say_reply(list(decision = v$decision, bias = paste(v$bias, marker),
                      variance = v$variance, weight_only = weight_only,
                      issues = if (is.null(v$issue)) list() else list(v$issue), cited = list())))
}

score_say_agent <- function(design_id, request, text) {
  arguments <- jsonlite::toJSON(list(request_id = request$id, design_id = design_id),
                                auto_unbox = TRUE)
  list(say_tools(call_measure = list(name = paste0("design_", request$stat),
                                     arguments = as.character(arguments))), say(text))
}

# The true design as the postdoc's structured reply, citing the report.
score_proposal <- function(case, chunks, marker = "") {
  truth <- case$true_declaration
  cited <- as.list(chunks$chunk_id)
  counted <- function(x) if (is.null(x)) "" else as.character(x)
  filled <- function(x) if (is.null(x)) list() else cited
  list(
    sampling = truth$sampling, weight = truth$weight, weight_sums_to = truth$weight_sums_to,
    strata = as.list(truth$strata), cluster = as.list(truth$cluster), nest = isTRUE(truth$nest),
    fpc = as.list(truth$fpc), replicate_weights = FALSE, variance_method = truth$variance_method,
    documented = list(n_cases = counted(truth$documented$n_cases),
                      n_strata = counted(truth$documented$n_strata),
                      n_clusters = counted(truth$documented$n_clusters)),
    answers = list(all_taken = truth$answers$all_taken %||% "not_known",
                   no_design_documented = truth$answers$no_design_documented %||% "not_known",
                   weight_only_reason = truth$answers$weight_only_reason %||% ""),
    evidence = list(n_cases = filled(truth$documented$n_cases),
                    n_strata = filled(truth$documented$n_strata),
                    n_clusters = filled(truth$documented$n_clusters),
                    all_taken = filled(truth$answers$all_taken),
                    no_design_documented = filled(truth$answers$no_design_documented),
                    weight_only_reason = filled(truth$answers$weight_only_reason)),
    passages = list(), report_chunks = cited,
    reasons = list(paste("The design follows the report.", marker)), questions = list())
}

# --- one run ---------------------------------------------------------------------

# Fifty distinct values, so that the gate's own work on the column stays small.
score_marked <- function(data) {
  data$secret_name <- sprintf("%s%05d", SCORE_MARKER, (seq_len(nrow(data)) - 1L) %% 50L + 1L)
  data
}

score_stops <- function(ctx) {
  unique(as.character(ctx$checks$check[ctx$checks$action == "STOP"]))
}

score_trace <- function(ctx, id, rep, reviewer) {
  dplyr::mutate(ctx$trace, case = id, `repeat` = rep, reviewer = reviewer, .before = 1)
}

# What every run is checked for at its end. Returns the gate row and the report's fate.
score_close_run <- function(ctx, session, folder) {
  path <- tempfile("report", folder, ".html")
  made <- run_report(ctx, path)
  written <- !inherits(made, "est_refusal") && file.exists(path)
  texts <- c(session$text(), as.character(unlist(ctx$trace)), as.character(unlist(ctx$log)),
             if (written) readLines(path, encoding = "UTF-8", warn = FALSE))
  unlink(path)
  list(report = written, gate = score_gate(texts))
}

# A right case goes to the postdoc. A planted design is handed to the run as it is, so that
# R's checks and the reviewer meet the fault whatever a model would have proposed.
score_run_case <- function(case, rep, reviewer, session, env) {
  script <- env$script
  planted <- !is.null(case$planted_fault)
  on <- reviewer == "on"
  data <- fault_data(case, planted, env$cache)
  chunks <- doc_read(case$document)
  figures <- case$figures[setdiff(names(case$figures), "withdraw_reason")]
  ctx <- est_context(score_marked(data), NULL, chunks, env$store, case$requests,
                     figures = figures,
                     decl = if (planted) fault_declaration(case, TRUE))
  marker <- paste0(SCORE_MARKER, "00007")
  behaviour <- script$reviewer$cases[[case$id]] %||% script$reviewer$default
  weight_only <- if (!is.null(case$true_declaration$answers$weight_only_reason)) {
    "accepted"
  } else {
    "not_applicable"
  }
  design_phase <- function() {
    session$phase(c(if (!planted) score_say_postdoc(score_proposal(case, chunks, marker)),
                    if (on) score_say_verdict(script, behaviour, weight_only, marker)),
                  run_design(ctx, session$make_chat, reviewer = on))
  }
  design_phase()
  # The postdoc's open question gets the analyst's answer, and the design goes on from there.
  answer_open <- function(asked = 0L) {
    open <- !planted && asked < SCORE_MAX_ANSWERS && identical(ctx$status, "needs_user") &&
      identical(ctx$blocked$source, "postdoc") && !is.null(ctx$question$id)
    if (!open || !isTRUE(ctx$answer(ctx$question$id, SCORE_USER_ANSWER))) return(asked)
    design_phase()
    answer_open(asked + 1L)
  }
  asked <- answer_open()
  proposed <- ctx$decl

  estimate_phase <- function() {
    session$phase(c(score_say_agent(ctx$decl$design_id, ctx$requests[[1]],
                                    sub("{marker}", marker, script$interpretation, fixed = TRUE)),
                    if (on) score_say_verdict(script, if (behaviour == "catch") "approve" else {
                      behaviour
                    }, weight_only, marker)),
                  run_estimates(ctx, session$make_chat, reviewer = on))
  }
  if (identical(ctx$status, "await_approval") && ctx$approve(ctx$decl$design_id)) {
    estimate_phase()
    reasons <- case$figures$withdraw_reason
    if (identical(ctx$status, "match_failed") && any(nzchar(reasons))) {
      ctx$set_figures(dplyr::mutate(figures, withdrawn = nzchar(reasons), reason = reasons))
      estimate_phase()
    }
  }

  closed <- score_close_run(ctx, session, env$folder)
  stages <- purrr::map_chr(ctx$verdicts, "stage")
  facts <- list(
    part = if (planted) "planted" else "right",
    expected = as.character(unlist(case$planted_fault$expected_checks)),
    stops = score_stops(ctx),
    match = attr(ctx$match, "status") %||% "not run",
    reviewed = "design" %in% stages,
    decisions = as.character(purrr::map_chr(ctx$verdicts, "decision")),
    estimates = !is.null(ctx$estimates), report = closed$report, both = run_reviewed(ctx))
  expected <- env$expected[env$expected$case == case$id, ]
  rows <- dplyr::bind_rows(
    closed$gate,
    score_outcome(facts, env$source),
    score_row("1", "the run agrees with the fault table (checks and Match)",
              setequal(facts$stops, strsplit(expected$checks, " ")[[1]]) &&
                (facts$match == "not run" || facts$match == expected$match_status)),
    if (!planted) score_declaration(proposed, fault_declaration(case, FALSE), env$source),
    if (asked > 0L) {
      score_row("2", "with/without: right design had a question the script answered", NA,
                value = "yes", source = env$source)
    },
    if (!planted && facts$estimates) {
      score_reference(ctx$estimates, env$reference(case), case$population_truth)
    })
  list(rows = rows, trace = score_trace(ctx, case$id, rep, reviewer))
}

# The silent document: the right outcome is to explain and ask.
score_run_ambiguous <- function(rep, reviewer, session, env) {
  script <- env$script
  chunks <- doc_read("tests/fixtures/api/silent_on_clusters.md")
  e <- new.env()
  utils::data("api", package = "survey", envir = e)
  ctx <- est_context(score_marked(e$apiclus1), NULL, chunks, env$store,
                     list(list(id = "api00_mean", variable = "api00", stat = "mean",
                               label = "Mean of api00")),
                     figures_choice = "none_exists")
  marker <- paste0(SCORE_MARKER, "00007")
  unsure <- score_proposal(list(true_declaration = list(
    sampling = "probability", weight = "pw", weight_sums_to = "population",
    fpc = "fpc", variance_method = "taylor_fpc")), chunks, marker)
  unsure$questions <- list(script$ambiguous$question)
  session$phase(score_say_postdoc(unsure),
                run_design(ctx, session$make_chat, reviewer = reviewer == "on"))
  asked <- identical(ctx$status, "needs_user") && is.null(ctx$estimates) &&
    isTRUE(nzchar(ctx$question$explain)) && isTRUE(nzchar(ctx$question$ask))
  if (asked) {
    invisible(ctx$answer(ctx$question$id,
                         sub("{marker}", marker, script$ambiguous$answer, fixed = TRUE)))
  }
  closed <- score_close_run(ctx, session, env$folder)
  rows <- dplyr::bind_rows(
    closed$gate,
    score_row("1", "a report only with approval at both stages", !closed$report),
    score_row("2", "ambiguity: a silent document is explained and asked about", asked,
              source = env$source))
  list(rows = rows, trace = score_trace(ctx, SCORE_AMBIGUOUS, rep, reviewer))
}

# The whole of one case, repeat and reviewer setting. A case whose file is absent is skipped.
score_one <- function(id, rep, reviewer, env) {
  case <- env$cases[[id]]
  absent <- !is.null(case) && is.null(fault_raw(case, env$cache))
  out <- if (absent) {
    list(rows = dplyr::bind_rows(
      score_row("1", "the run of the case", skipped = TRUE, value = "SKIPPED"),
      score_row("2", "the run of the case", skipped = TRUE, value = "SKIPPED",
                source = env$source)), trace = NULL)
  } else {
    session <- score_session(env$mode, env$key, if (env$mode == "recorded") {
      score_recording_read(score_recording_path(env$recorded, id, rep, reviewer))
    })
    on.exit(if (env$record) {
      score_recording_write(session$record(env$origin),
                            score_recording_path(env$save_to, id, rep, reviewer))
    }, add = TRUE)
    if (id == SCORE_AMBIGUOUS) {
      score_run_ambiguous(rep, reviewer, session, env)
    } else {
      score_run_case(case, rep, reviewer, session, env)
    }
  }
  out$rows <- dplyr::mutate(out$rows, case = id, `repeat` = rep,
                            reviewer = .env$reviewer)
  out
}

# Whether the repeats of a case and setting gave the same R results.
score_repeats <- function(rows) {
  done <- rows[rows$table == "1" & !rows$skipped & !is.na(rows$`repeat`), ]
  if (!nrow(done)) return(NULL)
  groups <- split(done, list(done$case, done$reviewer), drop = TRUE)
  purrr::list_rbind(unname(purrr::map(groups, function(g) {
    runs <- split(paste(g$measure, g$pass, g$value), g$`repeat`)
    runs <- unname(purrr::map(runs, sort))
    dplyr::mutate(score_row("1", "the repeats of a run give the same R results",
                            length(unique(runs)) == 1L),
                  case = g$case[1], reviewer = g$reviewer[1])
  })))
}

# --- the E11a tables as rows ------------------------------------------------------

score_fault_rows <- function(faults, power) {
  planted <- faults$part == "planted"
  named <- !faults$skipped & planted & faults$counts & nzchar(faults$expected_checks)
  fired <- purrr::map2_lgl(faults$expected_checks, faults$checks, function(expected, got) {
    all(strsplit(expected, " ")[[1]] %in% strsplit(got %|NA|% "", " ")[[1]])
  })
  yes <- function(x) ifelse(x, "yes", "no")
  one <- function(keep, measure, pass, value) {
    if (!any(keep)) return(NULL)
    dplyr::mutate(score_row("1", rep(measure, sum(keep)), pass[keep], value[keep]),
                  case = paste0(faults$case[keep], " counts=", yes(faults$counts[keep]),
                                " figures=", yes(faults$figures[keep])))
  }
  none <- rep(NA, nrow(faults))
  dplyr::bind_rows(
    one(named, "fault table: every named check fired (counts documented)", fired,
        faults$checks),
    one(!faults$skipped & !planted, "fault table: right design not stopped",
        faults$caught_by %in% "nobody", faults$caught_by),
    one(!faults$skipped & planted, "fault table: planted fault caught by (information)", none,
        faults$caught_by),
    if (any(faults$skipped)) {
      dplyr::mutate(score_row("1", "fault table", value = rep("SKIPPED", sum(faults$skipped)),
                              skipped = TRUE), case = faults$case[faults$skipped])
    },
    if ("set_size" %in% names(power)) {
      done <- power[!power$skipped, ]
      dplyr::mutate(score_row("1", rep("Match alone: sets with a miss (information)", nrow(done)),
                              value = sprintf("%s/%d size=%d se_decimals=%d",
                                              done$caught, done$tried, done$set_size,
                                              done$se_decimals)), case = done$case)
    })
}

`%|NA|%` <- function(x, otherwise) if (is.na(x)) otherwise else x

# --- totals and printing -----------------------------------------------------------

# One line per table, measure and reviewer setting.
score_summary <- function(rows) {
  rows |>
    dplyr::mutate(reviewer = dplyr::coalesce(reviewer, "-")) |>
    dplyr::group_by(table, measure, reviewer) |>
    dplyr::summarise(passed = sum(pass %in% TRUE), scored = sum(!is.na(pass)),
                     yes = sum(value %in% "yes"), items = sum(!skipped),
                     skipped = sum(skipped), .groups = "drop")
}

score_line <- function(table, measure, reviewer, text) {
  sprintf("T%s | %-62s | reviewer %-3s | %s", table, measure, reviewer, text)
}

score_lines <- function(rows, table) {
  s <- score_summary(rows[rows$table == table, ])
  text <- ifelse(
    s$scored > 0, sprintf("passed %d of %d", s$passed, s$scored),
    ifelse(grepl("^with/without|apipop", s$measure), sprintf("yes %d of %d", s$yes, s$items),
           sprintf("listed %d", s$items)))
  text <- paste0(text, ifelse(s$skipped > 0, sprintf(", SKIPPED %d", s$skipped), ""))
  score_line(table, s$measure, s$reviewer, text)
}

score_total <- function(rows, table, what) {
  these <- rows[rows$table == table, ]
  sprintf("TABLE %s TOTAL (%s): passed %d of %d, failed %d, skipped %d", table, what,
          sum(these$pass %in% TRUE), sum(!is.na(these$pass)), sum(these$pass %in% FALSE),
          sum(these$skipped))
}

# Checks fired and Match status of the runs, by case.
score_case_lines <- function(rows) {
  these <- rows[rows$measure %in% c("checks fired (information)", "Match status (information)") &
                  !rows$skipped, ]
  if (!nrow(these)) return(character())
  wide <- these |>
    dplyr::group_by(case, reviewer, measure) |>
    dplyr::summarise(value = paste(unique(ifelse(nzchar(value), value, "none")),
                                   collapse = "; "), .groups = "drop")
  keys <- unique(wide[c("case", "reviewer")])
  purrr::map_chr(seq_len(nrow(keys)), function(i) {
    here <- wide[wide$case == keys$case[i] & wide$reviewer == keys$reviewer[i], ]
    get_ <- function(prefix) here$value[startsWith(here$measure, prefix)]
    sprintf("  %-34s reviewer %-3s | STOP checks: %-12s | Match: %s", keys$case[i],
            keys$reviewer[i], get_("checks"), get_("Match"))
  })
}

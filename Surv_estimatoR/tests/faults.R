# faults.R: wrong designs planted on purpose, and who notices them: a named check,
# Match, or nobody. No model is called. Definitions only: source tests/load.R
# first, from inside Surv_estimatoR/. run_faults.R prints the two tables,
# test_faults.R checks them.
#
#   fault_read_cases(dir)         the cases of tests/cases/*.yaml
#   fault_table(cases, ...)       what R's checks and Match do with each case
#   match_power_table(cases, ...) how often one, three or 18 figures would notice
#   fault_one_figure(cases, ...)  what the app says when ONE figure is typed and
#                                 the case's requests stay the same
#
# No table holds a value of the data, an estimate or a standard error.
#
# THE LIMITS. The faults are the ones listed in tests/cases/, chosen by us: the
# counts say nothing about how often analysts make them. "Figures" outside NHANES
# are stand-ins taken from the right design's own output, so a right design
# reproduces them by construction. match_power_table() compares numbers only: in
# the app a source that states another use of the fpc is not compared at all.
# In fault_table() every requested estimate is also a typed figure, so its column
# 'honest' cannot be FALSE by much: fault_one_figure() is the test of the sentence.

FAULT_CASE_DIR <- "tests/cases"
FAULT_FIELDS <- c("id", "survey", "document", "column_names", "true_declaration",
                  "requests", "planted_fault", "match_figures", "population_truth")
FAULT_API <- c("apistrat", "apiclus1", "apiclus2", "api_srs")
# 18 numeric columns of the school files, as many figures as NHANES has.
FAULT_API_VARS <- c("api00", "api99", "growth", "meals", "ell", "mobility", "pct.resp",
                    "not.hsg", "hsg", "some.col", "col.grad", "grad.sch", "avg.ed",
                    "full", "emer", "enroll", "api.stu", "pcttest")
FAULT_NHANES_CELLS <- "tests/fixtures/nhanes/published.csv"
FAULT_SRS_N <- 200L
FAULT_TOL <- 1e-6          # relative: above this an estimate or SE has changed
FAULT_SET_SAMPLE <- 500L
FAULT_SEED <- 20261223L
FAULT_DECIMALS <- c(2L, 1L, 0L)

# The data changes a case may name.
FAULT_STEPS <- list(
  add_crossed = function(d) {
    d$crossed <- paste(d$SDMVSTRA, d$SDMVPSU)
    d
  },
  rescale_weight = function(d) {
    w <- as.numeric(unclass(d$pw))
    d$pw <- w * length(w) / sum(w)
    d
  },
  # The number of schools in the population, where districts were sampled.
  add_fpc_schools = function(d) {
    e <- new.env()
    utils::data("api", package = "survey", envir = e)
    d$fpc_schools <- rep(nrow(e$apipop), nrow(d))
    d
  },
  drop_under_20 = function(d) d[which(d$RIDAGEYR >= 20), ],
  drop_missing_cholesterol = function(d) d[!is.na(d$LBXTC), ],
  keep_award_schools = function(d) d[which(d$awards == "Yes"), ])

# --- reading a case ------------------------------------------------------------

fault_csv <- function(path) {
  utils::read.csv(path, colClasses = "character", na.strings = NULL)
}

# original -> disguised, or NULL for the file's own names.
fault_column_map <- function(case) {
  if (identical(case$column_names, "original")) return(NULL)
  map_ <- fault_csv(case$column_names)
  stats::setNames(map_$disguised, map_$original)
}

fault_rename <- function(x, map_) {
  if (is.null(map_)) return(x)
  ifelse(x %in% names(map_), unname(map_[x]), x)
}

# The request of one row of a figures file: ages and sex are its domain.
fault_csv_request <- function(f, map_) {
  part <- function(var, op, value) {
    if (nzchar(value)) list(var = fault_rename(var, map_), op = op, value = as.numeric(value))
  }
  list(id = f$figure_id, variable = fault_rename(f$variable, map_), stat = f$stat,
       event = if (nzchar(f$event_op)) {
         list(op = f$event_op, value = as.numeric(f$event_value))
       },
       domain = compact(list(part("RIDAGEYR", ">=", f$age_low),
                             part("RIDAGEYR", "<=", f$age_high),
                             part("RIAGENDR", "==", f$sex_code))),
       label = f$label)
}

# The figures a user types: from a figures file by id, or written in the case.
fault_figures <- function(case) {
  given <- case$match_figures
  map_ <- fault_column_map(case)
  if (!is.null(given$file)) {
    flat <- fault_csv(given$file)
    at <- match(unlist(given$ids), flat$figure_id)
    if (anyNA(at)) stop("A figure id of the case is not in its figures file.", call. = FALSE)
    rows <- flat[at, ]
    out <- as_tibble(rows[c("figure_id", "published_estimate", "published_se", "unit",
                            "source", "page", "variance_method", "fpc_used", "weight")])
    out$request <- map(seq_len(nrow(rows)), function(i) fault_csv_request(rows[i, ], map_))
    out$withdraw_reason <- rep(given$withdraw_reason %||% "", nrow(out))
  } else {
    ids <- map_chr(case$requests, "id")
    out <- bind_rows(map(given, function(f) {
      request <- case$requests[match(f$request, ids)]
      if (is.null(request[[1]])) {
        stop("A figure of the case names no request of the case.", call. = FALSE)
      }
      if (!is.character(f$published_estimate) || !is.character(f$published_se)) {
        stop("A published figure must be text, as printed: put it in quotes.", call. = FALSE)
      }
      tibble(figure_id = f$request, published_estimate = f$published_estimate,
             published_se = f$published_se, unit = f$unit, source = f$source, page = f$page,
             variance_method = f$variance_method, fpc_used = f$fpc_used, weight = f$weight,
             request = request, withdraw_reason = f$withdraw_reason %||% "")
    }))
  }
  out$withdrawn <- FALSE
  out$reason <- ""
  out
}

# The value in the whole population of the school files.
fault_population_value <- function(request) {
  e <- new.env()
  utils::data("api", package = "survey", envir = e)
  y <- est_outcome(e$apipop, request)
  mean(y[est_domain(e$apipop, request$domain)], na.rm = TRUE)
}

# A population value differs from a sample figure by sampling error alone, so as
# a match figure it would stop a right design.
fault_refuse_population <- function(case, figures) {
  truth_ids <- map_chr(as.list(case$population_truth), "request")
  truth <- map_chr(as.list(case$population_truth), "value")
  bad <- map_lgl(seq_len(nrow(figures)), function(i) {
    printed <- figures$published_estimate[i]
    named <- grepl("apipop|whole population|population value", figures$source[i],
                   ignore.case = TRUE)
    stated <- printed %in% truth[truth_ids == figures$figure_id[i]]
    computed <- case$survey %in% FAULT_API && {
      scale <- if (figures$unit[i] == "percent") 100 else 1
      isTRUE(match_reproduced(scale * fault_population_value(figures$request[[i]]), printed))
    }
    named || stated || computed
  })
  if (any(bad)) {
    stop("Case ", case$id, ": a population value is not a match figure. It belongs in ",
         "population_truth.", call. = FALSE)
  }
  invisible(TRUE)
}

fault_read_case <- function(path) {
  case <- yaml::read_yaml(path)
  absent <- setdiff(FAULT_FIELDS, names(case))
  if (length(absent)) {
    stop("A case file lacks: ", paste(absent, collapse = ", "), ".", call. = FALSE)
  }
  unknown <- setdiff(unlist(case$planted_fault$data_step), names(FAULT_STEPS))
  if (length(unknown)) stop("A case names an unknown data step.", call. = FALSE)
  case$figures <- fault_figures(case)
  fault_refuse_population(case, case$figures)
  case
}

fault_read_cases <- function(dir = FAULT_CASE_DIR) {
  cases <- map(sort(list.files(dir, pattern = "[.]yaml$", full.names = TRUE), method = "radix"),
               fault_read_case)
  stats::setNames(cases, map_chr(cases, "id"))
}

# --- the data and the declaration ------------------------------------------------

# The file of a survey as it is, or NULL when the NHANES file is absent. Read once.
fault_raw <- function(case, cache) {
  key <- case$survey
  if (exists(key, envir = cache)) return(get(key, envir = cache))
  data <- if (key == "nhanes") {
    path <- nhanes_path()
    if (!is.null(path)) survey_read(path)
  } else {
    e <- new.env()
    utils::data("api", package = "survey", envir = e)
    if (key == "api_srs") {
      set.seed(case$data_seed, kind = "Mersenne-Twister", normal.kind = "Inversion",
               sample.kind = "Rejection")
      d <- e$apipop[sample.int(nrow(e$apipop), FAULT_SRS_N), ]
      d$pw <- nrow(e$apipop) / FAULT_SRS_N
      d$fpc <- nrow(e$apipop)
      d
    } else {
      e[[key]]
    }
  }
  assign(key, data, envir = cache)
  data
}

fault_data <- function(case, faulty, cache) {
  data <- fault_raw(case, cache)
  if (is.null(data)) return(NULL)
  names(data) <- fault_rename(names(data), fault_column_map(case))
  steps <- if (faulty) as.character(unlist(case$planted_fault$data_step))
  purrr::reduce(steps, function(d, step) FAULT_STEPS[[step]](d), .init = data)
}

# The declaration as the tool would hold it: documented counts and answers are
# checked against the text of the document. counts = FALSE takes the counts out.
fault_declaration <- function(case, faulty, counts = TRUE) {
  chunks <- doc_read(case$document)
  fields <- case$true_declaration
  if (faulty && length(case$planted_fault$declared)) {
    fields <- utils::modifyList(fields, case$planted_fault$declared)
  }
  fields$evidence <- map(fields$evidence, function(x) {
    if (identical(x, "document")) chunks$chunk_id else x
  })
  if (!counts) fields$documented <- list()
  # Every count cites the document; decl_verify() drops one its text does not hold.
  fields$evidence[names(fields$documented)] <- rep(list(chunks$chunk_id), length(fields$documented))
  decl_verify(do.call(decl_new, fields), chunks)
}

# --- what a design would give, whether or not the checks let it through -----------

# As design_build() makes it, without its checks. NULL when survey cannot.
fault_design <- function(data, decl) {
  frame <- as.data.frame(data)
  columns <- c(decl$cluster, decl$strata, decl$fpc, decl$weight)
  helpers <- function(x, prefix) if (length(x)) paste0(".est_", prefix, seq_along(x))
  ids <- helpers(decl$cluster, "c")
  strata <- helpers(decl$strata, "s")
  fpc <- helpers(decl$fpc, "f")
  frame[c(ids, strata, fpc, ".est_w")] <- map(columns, function(n) design_plain(data[[n]]))
  frame$.est_w <- as.numeric(frame$.est_w)
  tryCatch(
    est_survey(survey::svydesign(
      ids = if (length(ids)) stats::reformulate(ids) else ~1,
      strata = if (length(strata)) stats::reformulate(strata),
      weights = ~.est_w,
      fpc = if (length(fpc)) stats::reformulate(fpc),
      data = frame, nest = decl$nest)),
    error = function(e) NULL)
}

# One row per request: estimate, standard error, and whether the report rules
# would let the figure be compared. NA where it cannot be computed.
fault_values <- function(data, decl, requests) {
  design <- fault_design(data, decl)
  bind_rows(map(requests, function(request) {
    found <- if (!is.null(design)) {
      tryCatch({
        asked <- est_prepare(data, decl, request)
        g <- est_group(design, asked$y, asked$rows[[1]], asked$stat)
        row <- tibble::as_tibble(c(list(stat = asked$stat), g, est_interval(g, asked$stat),
                                   list(status = NA_character_, note = "")))
        list(estimate = g$estimate, se = g$se, moe = row$moe,
             usable = apply_report_rules(row)$status != "held")
      }, error = function(e) NULL)
    }
    tibble(request_id = request$id, estimate = found$estimate %||% NA_real_,
           se = found$se %||% NA_real_, moe = found$moe %||% NA_real_,
           usable = found$usable %||% FALSE)
  }))
}

# TRUE or FALSE for a changed figure, NA when the faulty design gives none.
fault_changed <- function(right, found) {
  if (all(is.na(found))) return(NA)
  any(is.na(found) != is.na(right) |
        abs(found - right) > FAULT_TOL * pmax(abs(right), 1e-12), na.rm = TRUE)
}

# Whether what the user asked for differs from the right design's. 'any' is TRUE
# unless the estimate, the SE and the margin of error are all known to be equal.
fault_effect <- function(case, data, decl, cache) {
  right <- fault_values(fault_data(case, FALSE, cache), fault_declaration(case, FALSE),
                        case$requests)
  got <- fault_values(data, decl, case$requests)
  out <- list(estimate = fault_changed(right$estimate, got$estimate),
              se = fault_changed(right$se, got$se),
              moe = fault_changed(right$moe, got$moe))
  out$any <- !all(map_lgl(out, isFALSE))
  out
}

# --- one case -----------------------------------------------------------------------

# Match as the analyst would run it: a failed figure with a reason in the case is
# then withdrawn, and Match run again with the failure on record.
fault_match <- function(data, decl, case, with_figures) {
  if (!with_figures) {
    result <- match_figures(data, decl, NULL, choice = "did_not_look")
    return(list(first = attr(result, "status"), final = attr(result, "status"),
                sentence = match_sentence(result)))
  }
  reasons <- case$figures$withdraw_reason
  figures <- case$figures[setdiff(names(case$figures), "withdraw_reason")]
  first <- match_figures(data, decl, figures)
  result <- first
  attempts <- list()
  if (attr(first, "status") == "failed" && any(nzchar(reasons))) {
    attempts <- compact(list(match_attempt(first, decl)))
    figures$withdrawn <- nzchar(reasons)
    figures$reason <- reasons
    result <- match_figures(data, decl, figures, attempts = attempts)
  }
  list(first = attr(first, "status"), final = attr(result, "status"),
       sentence = match_sentence(result, attempts))
}

# The status had the sources not said whether an fpc was used: a standard error is
# then compared where the app would otherwise set it aside. NA where no figure
# of the case states it.
fault_match_unstated <- function(data, decl, case) {
  if (all(case$figures$fpc_used == "not_stated")) return(NA_character_)
  case$figures$fpc_used <- "not_stated"
  fault_match(data, decl, case, TRUE)$final
}

# caught_by: "check" (a STOP, nothing is estimated), "Match" (it failed, nothing
# is estimated) or "nobody". honest: FALSE when estimates are shown under a
# sentence saying that a standard error is reproduced, while an estimate or
# standard error or margin of error the user asked for differs from the right
# design's. wrong_numbers_shown: one that differs is shown at all. warnings: the
# checks that returned WARN. They stop nothing, and appear on right designs too.
fault_row <- function(case, counts, figures, cache) {
  faulty <- !is.null(case$planted_fault)
  # Made before the tibble: inside it, the column 'case' would hide the case.
  expected <- paste(unlist(case$planted_fault$expected_checks), collapse = " ")
  survey <- case$survey
  base <- tibble(case = case$id, survey = survey,
                 part = if (faulty) "planted" else "right", counts = counts, figures = figures,
                 expected_checks = expected)
  data <- fault_data(case, faulty, cache)
  if (is.null(data)) {
    return(mutate(base, skipped = TRUE, caught_by = NA_character_, checks = NA_character_,
                  warnings = NA_character_, match_first = NA_character_, match_status = NA_character_,
                  estimates_allowed = NA, estimate_changed = NA, se_changed = NA,
                  moe_changed = NA, honest = NA, wrong_numbers_shown = NA, status_fpc_unstated = NA_character_))
  }
  decl <- fault_declaration(case, faulty, counts)
  found <- design_checks(data, decl)
  stops <- unique(found$check[found$action == "STOP"])
  match_ <- if (!length(stops)) fault_match(data, decl, case, figures)
  failed <- identical(match_$final, "failed")
  shown <- !length(stops) && !failed

  effect <- fault_effect(case, data, decl, cache)

  # Made before mutate(): inside it, 'case' and 'figures' are columns of base.
  unstated <- if (figures && !length(stops)) {
    fault_match_unstated(data, decl, case)
  } else {
    NA_character_
  }

  mutate(base, skipped = FALSE,
         caught_by = if (length(stops)) "check" else if (failed) "Match" else "nobody",
         checks = paste(stops, collapse = " "),
         warnings = paste(unique(found$check[found$action == "WARN"]), collapse = " "),
         match_first = match_$first %||% "not run",
         match_status = match_$final %||% "not run",
         estimates_allowed = shown,
         estimate_changed = effect$estimate, se_changed = effect$se,
         moe_changed = effect$moe,
         honest = !(shown && effect$any && identical(match_$final, "matched")),
         wrong_numbers_shown = shown && effect$any,
         status_fpc_unstated = unstated)
}

fault_table <- function(cases = fault_read_cases(), counts = c(TRUE, FALSE),
                        figures = c(TRUE, FALSE), cache = new.env()) {
  runs <- expand.grid(figures = figures, counts = counts, case = seq_along(cases))
  bind_rows(pmap(runs, function(figures, counts, case) {
    fault_row(cases[[case]], counts, figures, cache)
  }))
}

# --- how good is Match ----------------------------------------------------------------

# The 18 figures of a survey as requests, and their unit's scale.
fault_power_requests <- function(survey) {
  if (survey == "nhanes") {
    flat <- fault_csv(FAULT_NHANES_CELLS)
    return(map(seq_len(nrow(flat)), function(i) fault_csv_request(flat[i, ], NULL)))
  }
  map(FAULT_API_VARS, function(v) list(id = v, variable = v, stat = "mean", label = v))
}

# The figures as printed, one set per number of SE decimals. NHANES has published
# figures with 2 decimals; everything else is rounded from the right design.
fault_power_printed <- function(survey, right) {
  if (survey == "nhanes") {
    flat <- fault_csv(FAULT_NHANES_CELLS)
    estimate <- flat$published_estimate
    scale <- 100
  } else {
    estimate <- sprintf("%.2f", right$estimate)
    scale <- 1
  }
  map(FAULT_DECIMALS, function(d) {
    published <- survey == "nhanes" && d == 2L
    list(decimals = d, scale = scale, estimate = estimate,
         se = if (published) flat$published_se else sprintf("%.*f", d, scale * right$se),
         source = if (published) {
           "published"
         } else if (survey == "nhanes") {
           "right design's own SE, rounded"
         } else {
           "stand-in: right design's own SE, rounded"
         })
  })
}

# The right designs, one per survey, that the 18 figures are taken from.
fault_controls <- function(cases) {
  cases[intersect(paste0("right_", c("nhanes", FAULT_API)), names(cases))]
}

# The right design's 18 values and their printed forms, computed once per survey.
# NULL when the file is absent.
fault_reference <- function(controls, survey, cache, store) {
  if (!exists(survey, envir = store)) {
    case <- controls[[paste0("right_", survey)]]
    data <- fault_data(case, FALSE, cache)
    found <- if (!is.null(data)) {
      values <- fault_values(data, fault_declaration(case, FALSE), fault_power_requests(survey))
      list(values = values, printed = fault_power_printed(survey, values))
    }
    assign(survey, found, envir = store)
  }
  get(survey, envir = store)
}

# The same sets of three of the 18 figures for every design.
fault_power_sets <- function(n, sample_size, seed) {
  triples <- utils::combn(n, 3, simplify = FALSE)
  if (length(triples) > sample_size) {
    set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion",
             sample.kind = "Rejection")
    triples <- triples[sort(sample.int(length(triples), sample_size))]
  }
  list("1" = as.list(seq_len(n)), "3" = triples, "18" = list(seq_len(n)))
}

# For each planted design, and each right design as a control: in how many sets
# of figures is at least one estimate or SE not reproduced. The checks are left
# aside: this is what Match alone would notice.
match_power_table <- function(cases = fault_read_cases(), sample_size = FAULT_SET_SAMPLE,
                              seed = FAULT_SEED, cache = new.env()) {
  controls <- fault_controls(cases)
  planted <- keep(cases, function(case) !is.null(case$planted_fault))
  store <- new.env()
  bind_rows(map(unname(c(controls, planted)), function(case) {
    faulty <- !is.null(case$planted_fault)
    survey <- case$survey
    base <- tibble(case = case$id, survey = survey,
                   part = if (faulty) "planted" else "right")
    reference <- fault_reference(controls, survey, cache, store)
    data <- if (!is.null(reference)) fault_data(case, faulty, cache)
    if (is.null(data)) return(mutate(base, skipped = TRUE))
    values <- fault_values(data, fault_declaration(case, faulty),
                           fault_power_requests(case$survey))
    computable <- any(!is.na(values$se))
    # FALSE when none of the 18 estimates or SEs moves: no figure could notice.
    changed <- !isFALSE(fault_changed(reference$values$estimate, values$estimate)) ||
      !isFALSE(fault_changed(reference$values$se, values$se))
    sets <- fault_power_sets(nrow(values), sample_size, seed)
    bind_rows(map(reference$printed, function(p) {
      # A figure we cannot compute or would hold back is refused, not missed.
      miss <- values$usable &
        (!match_reproduced(p$scale * values$estimate, p$estimate) |
           !match_reproduced(p$scale * values$se, p$se))
      miss <- miss %in% TRUE
      bind_rows(imap(sets, function(chosen, size) {
        mutate(base, skipped = FALSE, values_changed = changed, set_size = as.integer(size), se_decimals = p$decimals,
               se_source = p$source,
               caught = if (computable) {
                 sum(map_lgl(chosen, function(s) any(miss[s])))
               } else {
                 NA_integer_
               },
               tried = if (computable) length(chosen) else 0L)
      }))
    }))
  }))
}

# --- one figure typed, the requests unchanged -------------------------------------

# The i-th of the 18 figures as a user would type it: published precision, with
# what the source of the right case states about method, fpc and weight.
fault_single_figure <- function(case, control, reference, i) {
  p <- reference$printed[[1]]
  request <- fault_power_requests(case$survey)[[i]]
  stated <- if (case$survey == "nhanes") {
    fault_csv(FAULT_NHANES_CELLS)[i, ]
  } else {
    control$figures[1, ]
  }
  map_ <- fault_column_map(case)
  if (!is.null(map_)) {
    stop("The one-figure run expects planted cases with the file's own column names.",
         call. = FALSE)
  }
  tibble(figure_id = request$id, request = list(request), published_estimate = p$estimate[i],
         published_se = p$se[i], unit = stated$unit, source = p$source, page = stated$page,
         variance_method = stated$variance_method, fpc_used = stated$fpc_used,
         weight = stated$weight)
}

# For each planted fault that no check stops, with and without the counts: Match
# is run with each single figure in turn. matched_wrong: the status is 'matched'
# while an estimate, SE or margin the case asks for differs from the right one.
fault_one_figure <- function(cases = fault_read_cases(), counts = c(TRUE, FALSE),
                             cache = new.env()) {
  controls <- fault_controls(cases)
  planted <- keep(cases, function(case) !is.null(case$planted_fault))
  store <- new.env()
  bind_rows(map(unname(planted), function(case) {
    name <- case$planted_fault$name  # made first: the column case would hide the case
    survey <- case$survey
    base <- tibble(case = case$id, fault = name, survey = survey)
    reference <- fault_reference(controls, survey, cache, store)
    data <- if (!is.null(reference)) fault_data(case, TRUE, cache)
    if (is.null(data)) return(mutate(base, skipped = TRUE))
    decls <- map(counts, function(n) fault_declaration(case, TRUE, n))
    open <- map_lgl(decls, function(d) !any(design_checks(data, d)$action == "STOP"))
    if (!any(open)) return(NULL)
    decl <- decls[[which(open)[1]]]
    effect <- fault_effect(case, data, decl, cache)
    # The counts decide only whether a check stops the case, so Match runs once.
    status <- map_chr(seq_len(nrow(reference$values)), function(i) {
      figure <- fault_single_figure(case, controls[[paste0("right_", survey)]],
                                    reference, i)
      attr(match_figures(data, decl, figure), "status")
    })
    bind_rows(map(counts[open], function(n) {
      tibble(base, skipped = FALSE, counts = n, figure_id = reference$values$request_id,
             match_status = status, matched_wrong = status == "matched" & effect$any)
    }))
  }))
}

fault_one_totals <- function(one) {
  if (!"figure_id" %in% names(one)) return(tibble())
  one |>
    filter(!skipped) |>
    group_by(fault, case, counts) |>
    summarise(tried = dplyr::n(), matched = sum(match_status == "matched"),
              figures = paste(figure_id[matched_wrong], collapse = " "),
              matched_wrong = sum(matched_wrong), .groups = "drop") |>
    dplyr::relocate(figures, .after = matched_wrong) |>
    arrange(desc(counts), fault, case)
}

fault_print_one <- function(one) {
  cat("\nONE FIGURE TYPED, THE REQUESTS UNCHANGED (planted faults that no check stops)\n")
  cat("Each of the 18 figures in turn, at published precision (school files: stand-ins).\n")
  cat("matched_wrong: the sentence says matched while a requested estimate, SE or margin\n")
  cat("shown under it is wrong. figures: the single figures that do this.\n\n")
  totals <- fault_one_totals(one)
  walk(seq_len(nrow(totals)), function(i) {
    t <- totals[i, ]
    cat(sprintf("ONEFIG fault=%s case=%s counts=%s tried=%d matched=%d matched_wrong=%d",
                t$fault, t$case, fault_yes(t$counts), t$tried, t$matched, t$matched_wrong),
        if (nzchar(t$figures)) paste(" figures:", t$figures), "\n", sep = "")
  })
  skipped <- unique(one$case[one$skipped])
  if (length(skipped)) {
    cat("\nSKIPPED, not passed:", paste(skipped, collapse = ", "), "\n")
  }
}

# --- totals and printing ------------------------------------------------------------

fault_totals <- function(table) {
  table |>
    group_by(part, counts, figures) |>
    summarise(cases = sum(!skipped), check = sum(caught_by %in% "check"),
              match = sum(caught_by %in% "Match"), nobody = sum(caught_by %in% "nobody"),
              not_honest = sum(honest %in% FALSE),
              wrong_numbers_shown = sum(wrong_numbers_shown %in% TRUE),
              skipped = sum(skipped), .groups = "drop") |>
    arrange(desc(part), desc(counts), desc(figures))
}

# faults = "all": every design. "changed_only": without the planted faults whose
# 18 estimates and SEs do not change.
fault_power_totals <- function(power) {
  if (!"set_size" %in% names(power)) return(tibble())
  done <- filter(power, !skipped)
  sums <- function(x, faults) {
    x |>
      group_by(part, set_size, se_decimals) |>
      summarise(caught = sum(caught, na.rm = TRUE), tried = sum(tried), .groups = "drop") |>
      arrange(set_size, desc(se_decimals), part) |>
      mutate(faults = faults, .before = 1)
  }
  bind_rows(sums(done, "all"),
            sums(filter(done, part == "planted", values_changed), "changed_only"))
}

fault_yes <- function(x) ifelse(is.na(x), "-", ifelse(x, "yes", "no"))

fault_lines <- function(tbl) {
  old <- options(width = 250)
  on.exit(options(old), add = TRUE)
  print(as.data.frame(tbl), row.names = FALSE, right = FALSE)
}

fault_print <- function(table) {
  cat("\nWHO CAUGHT EACH CASE (computed by R, no model)\n")
  cat("caught_by: check = a STOP; Match = a published figure failed; nobody.\n")
  cat("est/se/moe changed: against the right design, for what the user asked for.\n")
  cat("warnings: checks that returned WARN. They stop nothing and appear on right designs\n")
  cat("too, so they do not single out a fault; 'nobody' does not mean the screen is silent.\n\n")
  fault_lines(table |>
    transmute(case, counts = fault_yes(counts), figures = fault_yes(figures),
              caught_by = ifelse(skipped, "SKIPPED", caught_by), checks, warnings,
              match_status, est_changed = fault_yes(estimate_changed), se_changed = fault_yes(se_changed),
              moe_changed = fault_yes(moe_changed), honest = fault_yes(honest), wrong_shown = fault_yes(wrong_numbers_shown)))
  cat("\nTotals\n")
  totals <- fault_totals(table)
  walk(seq_len(nrow(totals)), function(i) {
    t <- totals[i, ]
    cat(sprintf(paste("TOTAL part=%s counts=%s figures=%s cases=%d check=%d match=%d nobody=%d",
                      "not_honest=%d wrong_numbers_shown=%d skipped=%d\n"),
                t$part, fault_yes(t$counts), fault_yes(t$figures), t$cases, t$check, t$match,
                t$nobody, t$not_honest, t$wrong_numbers_shown, t$skipped))
  })
  cat("NOTE: not_honest=0 holds only when every requested estimate is itself a typed figure,\n")
  cat("as in every row above. With one figure typed it does not: see ONE FIGURE TYPED.\n")
  planted <- table[table$part == "planted" & !table$skipped, ]
  walk(c(TRUE, FALSE), function(counts) {
    walk(c(TRUE, FALSE), function(figures) {
      these <- planted$case[planted$counts == counts & planted$figures == figures &
                              planted$caught_by == "nobody"]
      cat(sprintf("\nCAUGHT BY NOBODY counts=%s figures=%s (%d)\n", fault_yes(counts),
                  fault_yes(figures), length(these)))
      walk(these, function(case) cat("  -", case, "\n"))
    })
  })
  unstated <- table[table$counts & table$figures & !is.na(table$status_fpc_unstated) &
                      table$status_fpc_unstated != table$match_status, ]
  cat("\nIF THE SOURCE DID NOT SAY WHETHER AN FPC WAS USED (counts=yes, figures=yes)\n")
  cat("Cases whose Match status would differ; the totals above do not use this.\n")
  walk(seq_len(nrow(unstated)), function(i) {
    cat("  -", unstated$case[i], ":", unstated$match_status[i], "->",
        unstated$status_fpc_unstated[i], "\n")
  })
  skipped <- unique(table$case[table$skipped])
  if (length(skipped)) {
    cat("\nSKIPPED, not passed:", paste(skipped, collapse = ", "), "\n")
  }
}

fault_power_wide <- function(power) {
  power |>
    mutate(score = ifelse(tried == 0, "cannot compute", paste0(caught, "/", tried)),
           column = paste0("se_", se_decimals, "dp")) |>
    select(case, set_size, column, score) |>
    tidyr::pivot_wider(names_from = column, values_from = score)
}

fault_print_power <- function(power) {
  cat("\nHOW OFTEN MATCH ALONE WOULD NOTICE (checks left aside; numbers only)\n")
  cat("Sets of figures with at least one miss, out of sets tried. NHANES: 2 decimals are the\n")
  cat("published SEs; 1 and 0 decimals are the right design's own SE, rounded. School files:\n")
  cat("stand-ins from the right design's own output. right_* rows are controls.\n\n")
  done <- if ("set_size" %in% names(power)) power[!power$skipped, ] else power[0, ]
  if (nrow(done)) {
    cat("One figure, and three figures\n")
    fault_lines(fault_power_wide(done[done$set_size %in% c(1L, 3L), ]) |> arrange(set_size))
    cat("\nBest case, reported apart: all 18 figures at once (a user types at most three)\n")
    fault_lines(fault_power_wide(done[done$set_size == 18L, ]) |> select(-set_size))
    cat("\nTotals over planted faults and right designs\n")
    totals <- fault_power_totals(power)
    line <- function(tag, these) {
      walk(seq_len(nrow(these)), function(i) {
        t <- these[i, ]
        cat(sprintf("%s part=%s set_size=%d se_decimals=%d caught=%d tried=%d\n",
                    tag, t$part, t$set_size, t$se_decimals, t$caught, t$tried))
      })
    }
    line("POWER", totals[totals$faults == "all", ])
    same <- unique(done$case[done$part == "planted" & !done$values_changed])
    cat("\nSecond total, planted faults only, leaving out those whose 18 estimates and SEs do\n")
    cat("not change, so no figure could notice:", paste(same, collapse = ", "), "\n")
    line("POWER_CHANGED", totals[totals$faults == "changed_only", ])
  }
  skipped <- unique(power$case[power$skipped])
  if (length(skipped)) {
    cat("\nSKIPPED, not passed:", paste(skipped, collapse = ", "), "\n")
  }
}

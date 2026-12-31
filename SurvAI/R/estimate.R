# estimate.R: a mean or a proportion under the declared design, its interval and
# margin of error, and the same standard error under simpler designs.
#
# request: list(id, variable, stat = "mean" | "proportion",
#   event = NULL or list(op, value), domain = list of list(var, op, value),
#   by = column names, label). Proportions are on the 0-1 scale.
#
# Each group is estimated on its own subset of the design object, never of the
# rows, without the cases that have no valid answer, and with its own degrees of
# freedom: clusters holding a valid case minus their strata. confint() is not
# used: by default it takes the normal distribution.
#
# THE LIMITS. A code that means "refused" or "do not know" is a value unless the
# file already reads it as missing; a mean of labelled codes only says to check. Degrees of freedom do not treat a cluster
# sampled with certainty differently: this slice has no way to declare one.

EST_VERSION <- "0.1.0"
EST_SCRIPT <- "estimate.R"
EST_LEVEL <- 0.95
EST_OPS <- c(">=", ">", "<=", "<", "==", "in")
EST_STATS <- c("mean", "proportion")
EST_MAX_GROUPS <- 50L
EST_OVERALL <- "Overall"
EST_OP_WORDS <- c(">=" = "at least", ">" = "above", "<=" = "at most", "<" = "below",
                  "==" = "equal to", "in" = "one of")
# gate_estimates() reads a group of this name, in any case, as the overall row.
EST_RESERVED <- c("overall", "all")
# A standard error this small (for a mean, relative to it) is rounding noise.
EST_ZERO_SE <- 1e-10
CONTRAST_WARNING <- paste(
  "A ratio near 1 is not evidence that the design is right;",
  "it cannot reveal a feature that was not declared.")

# --- the interval of a proportion ---------------------------------------------

# Korn and Graubard: Clopper and Pearson's limits with an effective number of
# cases, never more than the actual number. p and var_p are of the group, n its
# cases, df its degrees of freedom.
kg_interval <- function(p, var_p, n, df, level = 0.95) {
  none <- c(ci_low = NA_real_, ci_high = NA_real_)
  if (!isTRUE(is.finite(p) && p >= 0 && p <= 1 && n > 0 && df >= 1)) return(none)
  tail <- (1 - level) / 2
  n_star <- if (p == 0 || p == 1 || isTRUE(var_p == 0)) {
    n
  } else if (isTRUE(var_p > 0 && n > 1)) {
    t_ratio <- stats::qt(1 - tail, n - 1) / stats::qt(1 - tail, df)
    min(n, p * (1 - p) / var_p * t_ratio^2)
  } else {
    NA_real_
  }
  if (is.na(n_star)) return(none)
  x <- p * n_star
  c(ci_low = if (p == 0) 0 else stats::qbeta(tail, x, n_star - x + 1),
    ci_high = if (p == 1) 1 else stats::qbeta(1 - tail, x + 1, n_star - x))
}

# --- reading a request --------------------------------------------------------

# Messages name columns, never a value of the data or of the request.
est_stop <- function(...) stop(..., call. = FALSE)

est_column <- function(data, name) {
  name <- as.character(unlist(name))
  if (length(name) != 1L || is.na(name) || !name %in% names(data)) {
    est_stop("The request names a column that is not in the data file.")
  }
  data[[name]]
}

est_is_number <- function(x) {
  is.numeric(unclass(x)) && !is.factor(x) && !inherits(x, c("Date", "POSIXt"))
}

est_numbers <- function(x) {
  x <- as.numeric(unclass(x))
  x[!is.finite(x)] <- NA_real_
  x
}

# A column as text: value labels where there are some.
est_text <- function(x) {
  if (inherits(x, "haven_labelled")) x <- haven::as_factor(x)
  x <- as.character(design_plain(x))
  x[!is.na(x) & !nzchar(trimws(x))] <- NA_character_
  x
}

# TRUE, FALSE or NA (missing stays missing) for one condition on one column.
est_condition <- function(x, op, value) {
  op <- as.character(unlist(op))
  value <- unlist(value)
  if (length(op) != 1L || !op %in% EST_OPS) {
    est_stop("A condition needs one of the operators ", paste(EST_OPS, collapse = " "), ".")
  }
  if (!length(value) || anyNA(value) || (op != "in" && length(value) != 1L)) {
    est_stop("A condition needs a value, and only 'in' takes more than one.")
  }
  by_number <- is.numeric(value) && est_is_number(x)
  if (!by_number && !op %in% c("==", "in")) {
    est_stop("An order comparison needs a number and a column of numbers.")
  }
  if (by_number) {
    v <- est_numbers(x)
    # A code that nobody gave and nothing labels would give 0% with a margin.
    if (inherits(x, "haven_labelled") && op %in% c("==", "in") &&
        !all(value %in% c(unclass(attr(x, "labels", exact = TRUE)), v))) {
      est_stop("A value in a condition is not one of the column's categories.")
    }
    return(switch(op, ">=" = v >= value, ">" = v > value, "<=" = v <= value,
                  "<" = v < value, "==" = v == value,
                  "in" = replace(v %in% value, is.na(v), NA)))
  }
  v <- est_text(x)
  categories <- if (is.factor(x)) {
    levels(x)
  } else if (inherits(x, "haven_labelled")) {
    levels(haven::as_factor(x))
  } else {
    unique(v)
  }
  value <- as.character(value)
  # A misspelt category would otherwise give 0% with a margin of error.
  if (!all(value %in% categories)) {
    est_stop("A value in a condition is not one of the column's categories.")
  }
  replace(v %in% value, is.na(v), NA)
}

# The outcome as numbers, 0 and 1 for a proportion, NA where there is no answer.
est_outcome <- function(data, request) {
  x <- est_column(data, request$variable)
  stat <- as.character(unlist(request$stat))
  if (length(stat) != 1L || !stat %in% EST_STATS) {
    est_stop("The request's statistic must be 'mean' or 'proportion'.")
  }
  event <- request$event
  if (stat == "mean") {
    if (length(event)) est_stop("An event turns a variable into yes or no: ask for a proportion.")
    if (!est_is_number(x)) est_stop("A mean needs a column of numbers.")
    y <- est_numbers(x)
    if (length(unique(y[!is.na(y)])) <= 2L) {
      est_stop("This variable has two values or fewer. Ask for a proportion, not a mean.")
    }
    return(y)
  }
  if (length(event)) return(as.numeric(est_condition(x, event$op, event$value)))
  if (is.logical(x)) return(as.numeric(x))
  if (est_is_number(x) && all(est_numbers(x) %in% c(0, 1, NA))) return(est_numbers(x))
  est_stop("A proportion needs an event that says which answers count as yes.")
}

# The event a proportion counts: the one asked, or for a yes or no column asked without
# one, what est_outcome() counts (1, or TRUE). NULL for a mean.
est_event <- function(data, request) {
  if (!identical(as.character(unlist(request$stat)), "proportion")) return(NULL)
  if (length(request$event)) return(request$event)
  list(op = "==", value = if (is.logical(est_column(data, request$variable))) "TRUE" else 1)
}

# A code of a labelled column is written by its label, when one label names it and no other code.
est_share_label <- function(variable, event, x = NULL) {
  value <- unlist(event$value)
  labels <- attr(x, "labels", exact = TRUE)
  words <- if (is.numeric(value) && is.numeric(labels) && length(names(labels))) {
    purrr::map_chr(value, function(code) {
      label <- names(labels)[labels == code]
      if (length(label) == 1L && nzchar(label) && sum(names(labels) == label) == 1L) label else as.character(code)
    })
  } else {
    as.character(value)
  }
  paste("Share with", variable, EST_OP_WORDS[[as.character(unlist(event$op))]], paste(words, collapse = ", "))
}

# TRUE for a row in the domain. A row with no answer to a domain question is not.
est_domain <- function(data, domain) {
  purrr::reduce(as.list(domain), function(inside, part) {
    hit <- est_condition(est_column(data, part$var), part$op, part$value)
    inside & !is.na(hit) & hit
  }, .init = rep(TRUE, nrow(data)))
}

est_by_factor <- function(data, decl, name) {
  x <- est_column(data, name)
  if (name %in% c(decl$cluster, decl$weight, decl$fpc) || gate_is_identifier(x)) {
    est_stop("Groups cannot be made from a cluster, weight, population size or identifier column.")
  }
  est_group_factor(if (inherits(x, "haven_labelled")) {
    haven::as_factor(x)
  } else if (is.factor(x)) {
    x
  } else {
    factor(design_plain(x))
  })
}

# A blank value is no answer, as in est_text(). A category called "all" or
# "overall" is renamed: its count would otherwise pass the gate as it is.
est_group_factor <- function(f) {
  labels <- levels(f)
  labels[!nzchar(trimws(labels))] <- NA_character_
  reserved <- tolower(trimws(labels)) %in% EST_RESERVED
  labels[reserved] <- paste(labels[reserved], "(category)")
  # Renaming must not merge two categories.
  labels[!is.na(labels)] <- make.unique(labels[!is.na(labels)])
  levels(f) <- labels
  f
}

# The groups of a request: a named list of row flags, and a note.
est_groups <- function(data, decl, request, inside) {
  by <- as.character(unlist(request$by))
  if (!length(by)) {
    return(list(rows = stats::setNames(list(inside), EST_OVERALL), note = ""))
  }
  factors <- purrr::map(by, function(name) est_by_factor(data, decl, name))
  key <- interaction(factors, drop = FALSE, sep = " | ", lex.order = TRUE)
  key[!inside] <- NA
  key <- droplevels(key)
  if (nlevels(key) > EST_MAX_GROUPS) {
    est_stop("The request makes more than ", EST_MAX_GROUPS, " groups.")
  }
  note <- if (any(inside & is.na(key))) "cases with no group value are in no group" else ""
  if (!nlevels(key)) {
    none <- stats::setNames(list(rep(FALSE, nrow(data))), EST_OVERALL)
    return(list(rows = none, note = note))
  }
  rows <- purrr::map(purrr::set_names(levels(key)), function(g) !is.na(key) & key == g)
  list(rows = rows, note = note)
}

# Labelled codes that are not answers on the scale: one whose label says no answer was given, in
# English or Spanish, or one that stands apart above the others (96 beside a scale from 0 to 10). A
# named vector, code by label, of those some case holds.
EST_NO_ANSWER <- paste0("don.?t know|do(es)? not know|no answer|not answer|refus|not applicable|not asked|",
                        "missing|no sabe|no responde|no contesta|no aplica|sin respuesta|\\bns ?/ ?nr\\b")
est_stray_codes <- function(x) {
  labels <- attr(x, "labels", exact = TRUE)
  if (!inherits(x, "haven_labelled") || !is.numeric(labels)) return(numeric())
  seen <- sort(unique(est_numbers(x)))
  held <- labels[labels %in% seen]
  said <- grepl(EST_NO_ANSWER, tolower(names(held)), perl = TRUE)
  rest <- setdiff(seen, held[said])
  # From the top down: a labelled code further above the next value than all the values below it span.
  apart <- purrr::accumulate(rev(seq_along(rest)), .init = TRUE, function(still, i) {
    still && i > 1L && rest[i] %in% held && rest[i] - rest[i - 1L] > max(1, rest[i - 1L] - rest[1L])
  })[-1L]
  stray <- held[said | held %in% rest[rev(seq_along(rest))[apart]]]
  stray[order(stray)]
}

# "96 (Don't know him), 10,490 cases": what a stray code is and how many of the cases hold it.
est_stray_text <- function(x, stray = est_stray_codes(x)) {
  v <- est_numbers(x)
  cases <- purrr::map_int(unname(stray), function(code) sum(v == code, na.rm = TRUE))
  paste(sprintf("%s (%s), %s cases", format(unname(stray), trim = TRUE), names(stray),
                format(cases, big.mark = ",", trim = TRUE)), collapse = "; ")
}

# A note for a mean of a column in which some observed values carry a label: a code for no answer
# is named with its cases; other labelled codes get the general caution.
est_label_note <- function(x, stat) {
  labelled <- stat == "mean" && inherits(x, "haven_labelled") &&
    any(est_numbers(x) %in% unclass(attr(x, "labels", exact = TRUE)), na.rm = TRUE)
  if (!labelled) return("")
  stray <- est_stray_codes(x)
  if (length(stray)) {
    return(paste0("this mean counts a code that is not an answer as a number: ", est_stray_text(x, stray),
                  "; limit the estimate to the answers on the scale"))
  }
  paste("some values of this variable carry value labels: check that no code such as",
        "refused or do not know is counted as a number")
}

est_prepare <- function(data, decl, request) {
  y <- est_outcome(data, request)
  groups <- est_groups(data, decl, request, est_domain(data, request$domain))
  list(y = y, rows = groups$rows, note = groups$note,
       stat = as.character(unlist(request$stat)))
}

# --- one group ----------------------------------------------------------------

# survey reads these options when it computes a variance. It is loaded first, or
# restoring the old values would remove the ones it sets on loading. Nothing it
# prints or says gets out: it can quote codes.
est_survey <- function(code) {
  loadNamespace("survey")
  old <- options(survey.lonely.psu = "fail", survey.adjust.domain.lonely = FALSE)
  on.exit(options(old), add = TRUE)
  value <- NULL
  utils::capture.output(
    value <- tryCatch(
      withCallingHandlers(code, warning = function(w) invokeRestart("muffleWarning")),
      error = function(e) stop(gate_error(e, "estimate"), call. = FALSE)))
  value
}

est_group <- function(design, y, rows, stat) {
  cases <- rows & stats::weights(design, "sampling") > 0
  valid <- cases & !is.na(y)
  out <- list(estimate = NA_real_, se = NA_real_, df = NA_real_,
              n = sum(valid), n_missing = sum(cases & is.na(y)))
  if (!out$n) return(out)
  design$variables$.est_y <- y
  est_survey({
    part <- design[valid, ]
    mean_ <- survey::svymean(~.est_y, part)
    out$estimate <- unname(stats::coef(mean_))[1]
    out$se <- unname(as.numeric(survey::SE(mean_)))[1]
    out$df <- as.numeric(survey::degf(part))
  })
  if (stat == "proportion") {
    # All or none is read off the cases, so that rounding cannot hide it.
    values <- y[valid]
    out$estimate <- if (all(values == 1)) {
      1
    } else if (all(values == 0)) {
      0
    } else {
      min(1, max(0, out$estimate))
    }
    if (out$estimate %in% c(0, 1) || isTRUE(out$se < EST_ZERO_SE)) out$se <- 0
  }
  out
}

# Interval, margin of error and effective size for one group.
est_interval <- function(g, stat) {
  p <- g$estimate
  usable <- isTRUE(is.finite(p) && is.finite(g$se) && g$df >= 1)
  if (stat == "mean") {
    half <- if (usable) stats::qt(1 - (1 - EST_LEVEL) / 2, g$df) * g$se else NA_real_
    return(list(ci_low = p - half, ci_high = p + half, moe = half,
                moe_basis = "t x SE", n_eff = NA_real_))
  }
  limits <- if (usable) {
    kg_interval(p, g$se^2, g$n, g$df, EST_LEVEL)
  } else {
    c(ci_low = NA_real_, ci_high = NA_real_)
  }
  n_eff <- if (!isTRUE(is.finite(p))) {
    NA_real_
  } else if (p %in% c(0, 1) || isTRUE(g$se == 0)) {
    g$n
  } else {
    min(g$n, p * (1 - p) / g$se^2)
  }
  list(ci_low = limits[["ci_low"]], ci_high = limits[["ci_high"]],
       # The larger side: t x SE is 0 when the SE is 0.
       moe = max(p - limits[["ci_low"]], limits[["ci_high"]] - p),
       moe_basis = "larger side of the interval", n_eff = as.numeric(n_eff))
}

# --- the estimates ------------------------------------------------------------

# The raw table, one row per group, before the report rules.
estimate_request <- function(data, decl, request) {
  design <- design_build(data, decl)
  asked <- est_prepare(data, decl, request)
  # Of the cases the request is about: a condition that leaves the code out ends the note.
  coded <- est_label_note(est_column(data, request$variable)[purrr::reduce(asked$rows, `|`)], asked$stat)
  id <- data_id(data)
  label <- as.character(unlist(request$label))
  if (!length(label)) {
    label <- if (asked$stat == "proportion") {
      est_share_label(as.character(unlist(request$variable)), est_event(data, request),
                      est_column(data, request$variable))
    } else {
      as.character(unlist(request$variable))
    }
  }
  purrr::list_rbind(unname(purrr::imap(asked$rows, function(rows, group) {
    g <- est_group(design, asked$y, rows, asked$stat)
    i <- est_interval(g, asked$stat)
    flat <- if (asked$stat == "mean" && isTRUE(g$se <= EST_ZERO_SE * abs(g$estimate))) {
      paste("the standard error is zero because the value does not vary within the",
            "sampled groups; this does not mean the figure is exact")
    } else {
      ""
    }
    notes <- c(asked$note, coded, flat)
    note <- paste(notes[nzchar(notes)], collapse = "; ")
    tibble::tibble(
      request_id = as.character(unlist(request$id)), label = label[1],
      variable = as.character(unlist(request$variable)), stat = asked$stat, group = group,
      estimate = g$estimate, se = g$se, ci_low = i$ci_low, ci_high = i$ci_high,
      moe = i$moe, moe_basis = i$moe_basis, df = g$df, n = as.integer(g$n),
      n_missing = as.integer(g$n_missing), n_eff = i$n_eff,
      status = NA_character_, note = note, design_id = decl$design_id, data_id = id,
      script = EST_SCRIPT, version = EST_VERSION)
  })))
}

request_hash <- function(requests) {
  paste0("q-", substr(digest::digest(requests, serializeVersion = 2L), 1, 10))
}

# --- the design contrast ------------------------------------------------------

# A comparison design with no finite population correction. These are not built
# with design_build(), whose checks would rightly stop most of them.
est_plain_design <- function(data, weight, stratum, cluster) {
  frame <- as.data.frame(data)
  frame$.est_w <- as.numeric(design_plain(data[[weight]]))
  frame$.est_s <- stratum
  frame$.est_c <- cluster
  est_survey(survey::svydesign(
    ids = if (is.null(cluster)) ~1 else ~.est_c,
    strata = if (!is.null(stratum)) ~.est_s,
    weights = ~.est_w, data = frame, nest = !is.null(cluster) && !is.null(stratum)))
}

# For each contrast: why it cannot be tested, or the design that tests it. Only
# the first stage is used: without fpc that is the ultimate cluster variance.
est_contrasts <- function(data, decl) {
  code <- function(columns) {
    if (length(columns)) as.character(design_plain(data[[columns[1]]]))
  }
  stratum <- code(decl$strata)
  cluster <- code(decl$cluster)
  # Codes that restart in each stratum stay separate clusters.
  crossed <- if (!is.null(cluster) && !is.null(stratum)) {
    paste(stratum, cluster, sep = "\r")
  } else {
    cluster
  }
  one <- function(testable, why, note, s, c) {
    list(testable = testable,
         note = if (testable) note else paste("not testable:", why),
         design = if (testable) {
           function() est_plain_design(data, decl$weight, s, c)
         })
  }
  plain <- "computed without the finite population correction"
  list(
    "no fpc" = one(length(decl$fpc) > 0, "no fpc declared", plain, stratum, cluster),
    "weight only" = one(!is.null(stratum) || !is.null(cluster), "no strata or clusters declared",
                        plain, NULL, NULL),
    "no clusters" = one(!is.null(cluster), "no clusters declared", plain, stratum, NULL),
    "no strata" = one(!is.null(stratum), "no strata declared",
                      if (is.null(cluster)) plain else {
                        paste0(plain, "; cluster codes crossed with the declared strata")
                      },
                      NULL, crossed))
}

# The standard error of each group under the declared design and under simpler
# ones. se_ratio is that standard error over the declared one. A group the report
# rules hold back shows no numbers here either.
design_contrast <- function(data, decl, request) {
  declared <- apply_report_rules(estimate_request(data, decl, request))
  asked <- est_prepare(data, decl, request)
  held <- stats::setNames(declared$status == "held", declared$group)
  base <- tibble::tibble(group = declared$group, design = "declared", testable = TRUE,
                         estimate = declared$estimate, se = declared$se, df = declared$df,
                         se_ratio = ifelse(declared$se > 0, 1, NA_real_), note = "")
  base$note[held] <- paste("held back:", declared$note[held])
  others <- purrr::imap(est_contrasts(data, decl), function(contrast, name) {
    design <- if (contrast$testable) {
      tryCatch(contrast$design(), error = function(e) NULL)
    }
    purrr::list_rbind(unname(purrr::imap(asked$rows, function(rows, group) {
      g <- if (!is.null(design)) {
        tryCatch(est_group(design, asked$y, rows, asked$stat), error = function(e) NULL)
      }
      at <- match(group, declared$group)
      hide <- held[[at]]
      note <- contrast$note
      if (contrast$testable && is.null(g)) note <- paste0(note, "; could not be computed")
      if (hide) note <- paste0(note, "; held back by the report rules")
      number <- function(field) {
        if (is.null(g) || (hide && field != "df")) NA_real_ else g[[field]]
      }
      own <- declared$se[at]
      se <- number("se")
      tibble::tibble(group = group, design = name, testable = contrast$testable,
                     estimate = number("estimate"), se = se, df = number("df"),
                     se_ratio = if (isTRUE(own > 0)) se / own else NA_real_, note = note)
    })))
  })
  out <- dplyr::bind_rows(base, dplyr::bind_rows(others))
  out[order(match(out$group, declared$group)), ]
}

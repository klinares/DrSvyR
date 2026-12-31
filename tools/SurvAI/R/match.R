# match.R: whether the declared design reproduces figures the data producer
# published from this same file (specification 19, section 6, in git history before 30 December 2026).
#
# figures: one row per published figure, all text as printed: figure_id,
#   request (list column), published_estimate, published_se ("" if none),
#   unit "percent" | "value", source, page, variance_method, fpc_used,
#   weight (column name or ""), withdrawn, reason.
# A value from a population file is not a figure from the sample: it never goes
# in here.
#
# match_figures() returns one row per figure and these attributes: status,
# design_id, data_id, match_id, choice, figures (as typed), misses (what did not
# reproduce now), owed (what did not reproduce in an earlier attempt) and
# attempts (how many earlier attempts were passed in).
# The table is for the analyst's screen. It never goes to a model: a row whose
# our_status is "review" carries our values, which stay out of the report and
# any record until the analyst chooses to show them.
#
# A figure is followed across attempts by what it measures (variable, statistic,
# event, group), not by figure_id, so that deleting it or giving its id to
# another figure does not clear its failure.
#
# THE LIMITS. The attempts list lives with the caller: a new session without it
# starts clean. No calibration variable, rounding to tens or hundreds, or
# single-cluster rule can be declared here. When the declared design has an fpc,
# the designs without clusters or strata also run without it, so a "no" for them
# is given only where the lost fpc cannot explain it: one fpc stage, and a
# standard error already below the printed one (an fpc only lowers it). Anything
# else that does not match is "could not be tested". With fpcs at two or more
# stages every such non-match is "could not be tested".

MATCH_REASONS <- c(
  "different file version",
  "different group of people",
  "different treatment of missing answers",
  "different definition",
  "different weight",
  "different or unstated variance method",
  "the source truncates and does not round",
  "I cannot explain it")

MATCH_CHOICES <- c("figures", "none_exists", "did_not_look")
MATCH_UNITS <- c("percent", "value")
MATCH_METHODS <- c("taylor", "jackknife", "brr", "fay", "bootstrap", "other", "not_stated")
MATCH_FPC <- c("yes", "no", "not_stated")
MATCH_MAX_FIGURES <- 3L
MATCH_SLACK <- 1e-9  # one part in a billion, for computer arithmetic
MATCH_TEXT <- c("figure_id", "published_estimate", "published_se", "unit", "source",
                "page", "variance_method", "fpc_used", "weight", "reason")
MATCH_CONTRASTS <- c(also_without_clusters = "no clusters",
                     also_without_strata = "no strata",
                     also_without_fpc = "no fpc")
MATCH_FEATURES <- c(also_without_clusters = "missing clusters",
                    also_without_strata = "missing strata",
                    also_without_fpc = "a missing fpc")

# --- the tolerance rule --------------------------------------------------------

# A printed number: an optional sign, digits with or without thousands commas,
# optional decimals and percent sign. NA for anything else.
match_parse <- function(printed) {
  if (!is.character(printed)) {
    stop("A published figure must be text, as printed: a number loses its trailing zeros.",
         call. = FALSE)
  }
  text <- sub("[[:space:]]*%$", "", trimws(printed))
  good <- grepl("^-?(([0-9]+|[0-9]{1,3}(,[0-9]{3})+)([.][0-9]*)?|[.][0-9]+)$", text)
  text[!good] <- NA_character_
  text <- gsub(",", "", text)
  decimals <- ifelse(grepl(".", text, fixed = TRUE), nchar(sub("^[^.]*[.]", "", text)), 0L)
  list(value = as.numeric(text), decimals = decimals)
}

# TRUE when ours is within half a rounding step of the printed figure.
match_reproduced <- function(ours, printed) {
  typed <- match_parse(printed)
  abs(ours - typed$value) <=
    10^-typed$decimals / 2 + MATCH_SLACK * pmax(1, abs(typed$value))
}

# --- the figures as typed ------------------------------------------------------

match_clean <- function(figures) {
  if (is.null(figures) || !nrow(figures)) {
    empty <- stats::setNames(rep(list(character()), length(MATCH_TEXT)), MATCH_TEXT)
    return(tibble::as_tibble(c(empty, list(request = list(), withdrawn = logical()))))
  }
  if (!all(c("figure_id", "request", "published_estimate", "unit") %in% names(figures))) {
    stop("Figures need figure_id, request, published_estimate and unit.", call. = FALSE)
  }
  if (!is.character(figures$published_estimate) ||
      ("published_se" %in% names(figures) && !is.character(figures$published_se))) {
    stop("Published figures must be text, as printed.", call. = FALSE)
  }
  n <- nrow(figures)
  column <- function(name, default) {
    x <- if (name %in% names(figures)) as.character(figures[[name]]) else rep(default, n)
    x[is.na(x)] <- default
    trimws(x)
  }
  defaults <- c(variance_method = "not_stated", fpc_used = "not_stated")
  out <- tibble::as_tibble(purrr::map(purrr::set_names(MATCH_TEXT), function(name) {
    column(name, if (name %in% names(defaults)) defaults[[name]] else "")
  }))
  out$request <- as.list(figures$request)
  out$withdrawn <- if ("withdrawn" %in% names(figures)) {
    as.logical(figures$withdrawn) %in% TRUE
  } else {
    rep(FALSE, n)
  }
  allowed <- list(unit = MATCH_UNITS, variance_method = MATCH_METHODS, fpc_used = MATCH_FPC)
  purrr::iwalk(allowed, function(values, field) {
    if (!all(out[[field]] %in% values)) {
      stop("The figure field '", field, "' must be one of: ",
           paste(values, collapse = ", "), ".", call. = FALSE)
    }
  })
  if (any(out$withdrawn & !out$reason %in% MATCH_REASONS)) {
    stop("A withdrawn figure needs a reason from the list: ",
         paste(MATCH_REASONS, collapse = "; "), ".", call. = FALSE)
  }
  if (sum(!out$withdrawn) > MATCH_MAX_FIGURES) {
    stop("Match takes up to ", MATCH_MAX_FIGURES, " figures.", call. = FALSE)
  }
  out
}

match_id <- function(figures, choice = "figures") {
  typed <- match_clean(figures)
  fields <- list(choice = as.character(choice),
                 text = unname(as.list(typed[MATCH_TEXT])),
                 request = purrr::map(typed$request, function(r) {
                   lapply(r, function(x) as.character(unlist(x)))
                 }),
                 withdrawn = typed$withdrawn)
  paste0("m-", substr(digest::digest(fields, serializeVersion = 2L), 1, 10))
}

# What a figure measures, whatever it is called.
match_key <- function(request) {
  text <- function(x) as.character(unlist(x))
  condition <- function(part) {
    paste(c(text(part$var), text(part$op), sort(text(part$value))), collapse = " ")
  }
  what <- list(text(request$variable), text(request$stat),
               if (length(request$event)) condition(request$event) else "",
               sort(purrr::map_chr(as.list(request$domain), condition)),
               sort(text(request$by)))
  substr(digest::digest(what, serializeVersion = 2L), 1, 10)
}

# --- one figure ------------------------------------------------------------------

# Our estimate under the report rules, or why there is none to compare. The
# original error is never passed on: it could quote the data.
match_ours <- function(data, decl, request) {
  if (length(unlist(request$by))) {
    return(list(refused = paste("a figure is compared for one group: name the group as a",
                                "condition, not with 'by'")))
  }
  row <- tryCatch(apply_report_rules(estimate_request(data, decl, request)),
                  error = function(e) NULL)
  if (is.null(row) || nrow(row) != 1L) {
    return(list(refused = "our estimate could not be computed for this request"))
  }
  if (!row$status %in% c("shown", "review")) {
    return(list(refused = paste("our estimate would be held back:", row$note)))
  }
  list(refused = "", row = row)
}

# Would a simpler design have reproduced the standard error too?
match_contrasts <- function(data, decl, request, printed, scale) {
  found <- tryCatch(design_contrast(data, decl, request), error = function(e) NULL)
  has_fpc <- decl$variance_method == "taylor_fpc"
  published <- match_parse(printed)$value
  purrr::map(MATCH_CONTRASTS, function(design) {
    se <- found$se[found$design == design]
    if (length(se) != 1L || is.na(se)) return("could not be tested")
    if (match_reproduced(se * scale, printed)) return("yes")
    # These two contrasts lose the declared fpc too (see THE LIMITS).
    lost_fpc <- has_fpc && design != "no fpc"
    if (lost_fpc && (length(decl$fpc) > 1L || se * scale > published)) {
      return("could not be tested")
    }
    "no"
  })
}

# The row of one figure before anything is compared.
match_row <- function(figure, request) {
  label <- as.character(unlist(request$label))
  list(
    figure_id = figure$figure_id, key = match_key(request),
    label = if (length(label)) label[1] else as.character(unlist(request$variable))[1],
    variable = as.character(unlist(request$variable))[1],
    stat = as.character(unlist(request$stat))[1],
    unit = figure$unit, source = figure$source, page = figure$page,
    weight = figure$weight, variance_method = figure$variance_method,
    fpc_used = figure$fpc_used, published_estimate = figure$published_estimate,
    published_se = figure$published_se,
    our_estimate = NA_real_, our_se = NA_real_, our_status = NA_character_, note = "",
    estimate_result = "refused", se_result = "refused",
    also_without_clusters = NA_character_, also_without_strata = NA_character_,
    also_without_fpc = NA_character_, refused = "",
    withdrawn = figure$withdrawn, reason = figure$reason)
}

# The table with no rows, for a Match with no figure.
match_empty <- function() {
  text <- stats::setNames(rep(list(""), length(MATCH_TEXT)), MATCH_TEXT)
  figure <- c(text, list(withdrawn = FALSE))
  tibble::as_tibble(match_row(figure, list(variable = "", stat = "")))[0, ]
}

match_one <- function(data, decl, figure) {
  request <- figure$request[[1]]
  # The estimate table has no row for a request without an id.
  if (!length(request$id)) request$id <- "figure"
  out <- match_row(figure, request)
  refuse <- function(why) {
    out$refused <- why
    tibble::as_tibble(out)
  }
  has_se <- nzchar(figure$published_se)
  typed <- c(figure$published_estimate, if (has_se) figure$published_se)
  if (anyNA(match_parse(typed)$value)) {
    return(refuse("the published figure is not a number as printed"))
  }
  if (nzchar(figure$weight) && !identical(figure$weight, decl$weight)) {
    return(refuse("not comparable: the figure uses a different weight column"))
  }
  # A mean is not a share: ours times 100 would fail a right design for good.
  if (figure$unit == "percent" && identical(as.character(unlist(request$stat)), "mean")) {
    return(refuse(paste("a mean cannot be compared in percent: enter the figure with the",
                        "unit 'value'")))
  }
  ours <- match_ours(data, decl, request)
  if (nzchar(ours$refused)) return(refuse(ours$refused))

  scale <- if (figure$unit == "percent") 100 else 1
  out$our_estimate <- ours$row$estimate * scale
  out$our_se <- ours$row$se * scale
  out$our_status <- ours$row$status
  out$note <- ours$row$note
  verdict <- function(x, printed) {
    if (isTRUE(match_reproduced(x, printed))) "reproduced" else "not reproduced"
  }
  out$estimate_result <- verdict(out$our_estimate, figure$published_estimate)
  declared_fpc <- if (decl$variance_method == "taylor_fpc") "yes" else "no"
  out$se_result <- if (!has_se) {
    "no standard error published"
  } else if (!figure$variance_method %in% c("taylor", "not_stated")) {
    "not comparable: different method"
  } else if (!figure$fpc_used %in% c(declared_fpc, "not_stated")) {
    "not comparable: different fpc"
  } else {
    verdict(out$our_se, figure$published_se)
  }
  if (out$se_result == "reproduced") {
    also <- match_contrasts(data, decl, request, figure$published_se, scale)
    out[names(also)] <- also
  }
  tibble::as_tibble(out)
}

# --- all figures and the status -----------------------------------------------

match_no_misses <- function() tibble::tibble(key = character(), component = character())

# The (figure, component) pairs that did not reproduce.
match_misses <- function(rows) {
  dplyr::bind_rows(
    match_no_misses(),
    tibble::tibble(key = rows$key[rows$estimate_result %in% "not reproduced"],
                   component = "estimate"),
    tibble::tibble(key = rows$key[rows$se_result %in% "not reproduced"],
                   component = "se"))
}

# The (figure, component) pairs that are reproduced.
match_reproductions <- function(rows) {
  dplyr::bind_rows(
    match_no_misses(),
    tibble::tibble(key = rows$key[rows$estimate_result %in% "reproduced"],
                   component = "estimate"),
    tibble::tibble(key = rows$key[rows$se_result %in% "reproduced"], component = "se"))
}

match_status <- function(rows, owed, choice, tried) {
  # An earlier failure is settled only by reproducing that part, or by
  # withdrawing the figure: not by deleting it, and not by no longer comparing it.
  settled <- dplyr::bind_rows(
    match_reproductions(rows),
    tibble::tibble(key = rows$key[rows$withdrawn], component = "estimate"),
    tibble::tibble(key = rows$key[rows$withdrawn], component = "se"))
  unsettled <- dplyr::anti_join(owed, settled, by = c("key", "component"))
  live <- rows[!rows$withdrawn, ]
  compared <- live$estimate_result %in% "reproduced"
  if (nrow(match_misses(live)) || nrow(unsettled)) return("failed")
  if (any(rows$withdrawn)) return("not_reproduced")
  if (any(compared)) {
    return(if (any(live$se_result %in% "reproduced")) "matched" else "matched_estimates_only")
  }
  if (tried) return("failed")
  if (choice == "none_exists") "no_published_figure" else "not_attempted"
}

match_figures <- function(data, decl, figures, choice = "figures", attempts = list()) {
  if (length(choice) != 1L || !choice %in% MATCH_CHOICES) {
    stop("The choice must be one of: ", paste(MATCH_CHOICES, collapse = ", "), ".",
         call. = FALSE)
  }
  attempts <- purrr::compact(attempts)
  typed <- match_clean(figures)
  if (choice == "figures" && !nrow(typed) && !length(attempts)) {
    stop("Type at least one published figure, or choose that none exists or that you ",
         "did not look.", call. = FALSE)
  }
  # Another choice sets the figures aside, but not once one of them has failed.
  if (choice != "figures" && !length(attempts)) typed <- typed[0, ]
  # An open design check stops the run here, not as a refusal of every figure.
  design_build(data, decl)

  owed <- dplyr::distinct(dplyr::bind_rows(match_no_misses(),
                                           purrr::map(attempts, "failed")))
  rows <- dplyr::bind_rows(match_empty(), purrr::map(seq_len(nrow(typed)), function(i) {
    match_one(data, decl, typed[i, ])
  }))
  # Only a figure with a part that fails now, or failed before and is not
  # reproduced now, can be withdrawn. Otherwise the withdrawal is ignored.
  failed_now <- rows$estimate_result %in% "not reproduced" |
    rows$se_result %in% "not reproduced"
  still_owed <- dplyr::anti_join(owed, match_reproductions(rows),
                                 by = c("key", "component"))
  rows$withdrawn <- rows$withdrawn & (failed_now | rows$key %in% still_owed$key)
  rows$reason[!rows$withdrawn] <- ""

  attr(rows, "status") <- match_status(rows, owed, choice, length(attempts) > 0)
  attr(rows, "design_id") <- decl$design_id
  attr(rows, "data_id") <- data_id(data)
  attr(rows, "match_id") <- match_id(figures, choice)
  attr(rows, "choice") <- choice
  attr(rows, "figures") <- typed
  attr(rows, "misses") <- match_misses(rows)
  attr(rows, "owed") <- owed
  attr(rows, "attempts") <- length(attempts)  # failed attempts before this Match
  rows
}

# --- attempts and the sentence ------------------------------------------------

# The entry to keep after a Match, or NULL when there is nothing to keep. One is
# made for every failed Match, and for a miss not yet on record that was
# withdrawn at once. Our values are kept only where the rules show them.
match_attempt <- function(result, decl) {
  misses <- attr(result, "misses")
  fresh <- dplyr::anti_join(misses, attr(result, "owed"), by = c("key", "component"))
  if (attr(result, "status") != "failed" && !nrow(fresh)) return(NULL)
  shown <- result$our_status %in% "shown"
  results <- tibble::tibble(
    figure_id = result$figure_id, key = result$key,
    estimate_result = result$estimate_result, se_result = result$se_result,
    refused = result$refused,
    our_estimate = replace(result$our_estimate, !shown, NA_real_),
    our_se = replace(result$our_se, !shown, NA_real_))
  list(time = format(Sys.time(), "%Y-%m-%d %H:%M:%S %z"),
       figures = attr(result, "figures"), results = results, failed = misses,
       design_id = decl$design_id, data_id = attr(result, "data_id"))
}

match_count <- function(n, one) paste(n, if (n == 1L) one else paste0(one, "s"))

# What the matched standard errors say about features left out of a design.
match_rules_out <- function(rows) {
  matched <- rows[rows$se_result %in% "reproduced" & !rows$withdrawn, ]
  found <- purrr::imap_chr(MATCH_FEATURES, function(feature, column) {
    answers <- matched[[column]]
    if ("no" %in% answers) "out" else if ("yes" %in% answers) "not_out" else "untested"
  })
  say <- function(kind, start) {
    features <- unname(MATCH_FEATURES[names(found)[found == kind]])
    if (length(features)) paste0(start, " ", paste(features, collapse = " or "), ".")
  }
  c(say("out", "The matched standard errors rule out"),
    say("not_out", "They do not rule out"),
    say("untested", "It could not be tested whether they rule out"))
}

match_sentence <- function(result, attempts = list()) {
  status <- attr(result, "status")
  # The result knows how many attempts it was given, if the caller passes none.
  tried <- max(length(purrr::compact(attempts)), attr(result, "attempts"))
  live <- result[!result$withdrawn, ]
  refused <- live[live$estimate_result %in% "refused", ]
  reasons <- paste(unique(refused$refused), collapse = "; ")
  after <- if (tried) {
    paste0("Matched after ", match_count(tried, "failed attempt"), ".")
  }
  others <- if (nrow(refused)) {
    paste0(match_count(nrow(refused), "other figure"), " could not be compared: ",
           reasons, ".")
  }
  unstated <- live$se_result %in% c("reproduced", "not reproduced") &
    (live$variance_method == "not_stated" | live$fpc_used == "not_stated")
  text <- switch(status,
    failed = c(
      "The declared design does not reproduce a published figure.",
      paste("No estimates are made until every figure that failed is reproduced, or is",
            "withdrawn with a reason. Deleting a figure does not clear its failure.")),
    not_reproduced = c(
      paste0("Design declared, not matched. ",
             match_count(length(unique(result$key[result$withdrawn])), "published figure"),
             " tried and not reproduced (",
             paste(unique(result$reason[result$withdrawn]), collapse = "; "), ")."),
      others),
    matched = c(
      paste0("The declared design reproduces ",
             match_count(sum(live$estimate_result %in% "reproduced"), "published figure"),
             " and ",
             match_count(sum(live$se_result %in% "reproduced"), "standard error"), "."),
      match_rules_out(result),
      if (any(unstated)) {
        paste("A source does not state the variance method or the use of an fpc;",
              "its standard error was compared all the same.")
      },
      others, after),
    matched_estimates_only = c(
      paste("The published estimate was reproduced. No standard error was compared,",
            "so the variance design is declared, not matched."),
      others, after),
    no_published_figure = "Design declared, not matched. No published figure was found.",
    not_attempted = if (nrow(refused)) {
      paste0("Design declared, not matched. ",
             match_count(nrow(refused), "published figure"),
             " entered and could not be compared: ", reasons, ".")
    } else {
      "Design declared, not matched. No published figure was looked for."
    })
  paste(text, collapse = " ")
}

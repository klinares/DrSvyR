# design_build.R: the design declaration, its identity, and the survey design
# object. This slice is Taylor linearisation only: one or more stages, strata,
# weights and an optional finite population correction (fpc).
#
# strata, cluster and fpc are given stage by stage. Crossed stratum variables
# must be joined into one column first.

DECL_SAMPLING <- c("probability", "nonprobability", "not_known")
DECL_SUMS_TO <- c("population", "sample", "other", "not_known")
DECL_VARIANCE <- c("taylor_wr", "taylor_fpc")
DECL_ANSWER <- c("yes", "no", "not_known")
DECL_COUNTS <- c("n_cases", "n_strata", "n_clusters")
DECL_CHOICES <- c("all_taken", "no_design_documented")
DECL_REASONS <- c("weight_only_reason", "count_difference_reason")

decl_names <- function(x) {
  x <- as.character(unlist(x))
  enc2utf8(unname(x[!is.na(x) & nzchar(x)]))
}

decl_one <- function(x, allowed, field) {
  x <- decl_names(x)
  if (length(x) != 1L || !x %in% allowed) {
    stop("The declaration field '", field, "' must be one of: ",
         paste(allowed, collapse = ", "), ".", call. = FALSE)
  }
  x
}

decl_flag <- function(x, field) {
  if (!isTRUE(x) && !isFALSE(x)) {
    stop("The declaration field '", field, "' must be TRUE or FALSE.", call. = FALSE)
  }
  isTRUE(x)
}

# A documented count: a whole number, or NA where the document does not say.
decl_count <- function(x) {
  if (is.null(x) || !length(x)) return(NA_real_)
  x <- x[[1]]
  if (is.character(x)) x <- suppressWarnings(as.numeric(gsub(",", "", trimws(x))))
  x <- as.numeric(x)
  if (is.finite(x) && x >= 0 && x == round(x)) x else NA_real_
}

decl_part <- function(given, known, field) {
  given <- as.list(given)
  if (length(given) && (is.null(names(given)) || !all(names(given) %in% known))) {
    stop("The declaration field '", field, "' has an unknown entry.", call. = FALSE)
  }
  given
}

decl_reason <- function(x) {
  x <- trimws(decl_names(x))
  x <- x[nzchar(x)]
  if (length(x)) paste(x, collapse = " ") else NULL
}

decl_new <- function(sampling = "not_known", weight = NULL, weight_sums_to = "not_known",
                     strata = character(), cluster = character(), nest = FALSE,
                     fpc = character(), replicate_weights = FALSE,
                     variance_method = "taylor_wr", documented = list(), answers = list(),
                     evidence = list(), passages = character(), report_chunks = character(),
                     reasons = character(), questions = list()) {
  documented <- decl_part(documented, DECL_COUNTS, "documented")
  answers <- decl_part(answers, c(DECL_CHOICES, DECL_REASONS), "answers")
  evidence <- decl_part(evidence, c(DECL_COUNTS, DECL_CHOICES, DECL_REASONS), "evidence")
  weight <- decl_names(weight)
  if (length(weight) > 1L) {
    stop("The declaration field 'weight' must name one column.", call. = FALSE)
  }
  choice <- function(name) {
    value <- decl_names(answers[[name]])
    decl_one(if (length(value)) value else "not_known", DECL_ANSWER, name)
  }
  decl <- list(
    sampling = decl_one(sampling, DECL_SAMPLING, "sampling"),
    weight = if (length(weight)) weight,
    weight_sums_to = decl_one(weight_sums_to, DECL_SUMS_TO, "weight_sums_to"),
    strata = decl_names(strata),
    cluster = decl_names(cluster),
    nest = decl_flag(nest, "nest"),
    fpc = decl_names(fpc),
    replicate_weights = decl_flag(replicate_weights, "replicate_weights"),
    variance_method = decl_one(variance_method, DECL_VARIANCE, "variance_method"),
    documented = purrr::map(purrr::set_names(DECL_COUNTS), function(n) decl_count(documented[[n]])),
    answers = list(all_taken = choice("all_taken"),
                   no_design_documented = choice("no_design_documented"),
                   weight_only_reason = decl_reason(answers$weight_only_reason),
                   count_difference_reason = decl_reason(answers$count_difference_reason)),
    evidence = purrr::keep(purrr::map(evidence, decl_names), function(x) length(x) > 0),
    passages = decl_names(passages),
    report_chunks = decl_names(report_chunks),
    reasons = decl_names(reasons),
    questions = as.list(questions))
  decl$design_id <- design_id(decl)
  decl
}

# Only the statistical fields: reasons, evidence and passages are outside it.
design_id <- function(decl) {
  fields <- list(
    decl_names(decl$sampling), decl_names(decl$weight), decl_names(decl$weight_sums_to),
    decl_names(decl$strata), decl_names(decl$cluster), isTRUE(decl$nest), decl_names(decl$fpc),
    isTRUE(decl$replicate_weights), decl_names(decl$variance_method),
    unname(purrr::map_dbl(DECL_COUNTS, function(n) decl_count(decl$documented[[n]]))),
    decl_names(decl$answers$all_taken), decl_names(decl$answers$no_design_documented))
  paste0("d-", substr(digest::digest(fields, serializeVersion = 2L), 1, 10))
}

# Arguments svydesign() does not know are ignored by it without a word.
design_unknown_arguments <- function(args) {
  setdiff(args, setdiff(names(formals(survey::svydesign)), "..."))
}

# A column of the file as a plain vector: labels and classes are dropped.
design_plain <- function(x) {
  if (is.factor(x) || inherits(x, c("Date", "POSIXt"))) return(as.character(x))
  x <- unclass(x)
  attributes(x) <- NULL
  x
}

# Builds the design from neutral column names, so that a name from the file is
# never read as code. All rows are kept, zero weights included.
design_build <- function(data, decl) {
  found <- design_checks(data, decl)
  open <- unique(found$check[found$action == "STOP"])
  if (length(open)) {
    stop("The design cannot be built. Open checks: ", paste(open, collapse = ", "), ".",
         call. = FALSE)
  }
  # survey sets its options when it loads: load it first, or restoring the old
  # values would remove them.
  loadNamespace("survey")
  old <- options(survey.lonely.psu = "fail", survey.adjust.domain.lonely = FALSE)
  on.exit(options(old), add = TRUE)

  frame <- as.data.frame(data)
  helpers <- function(columns, prefix) {
    if (!length(columns)) return(character())
    paste0(".est_", prefix, seq_along(columns))
  }
  ids_names <- helpers(decl$cluster, "c")
  strata_names <- helpers(decl$strata, "s")
  fpc_names <- helpers(decl$fpc, "f")
  added <- c(ids_names, strata_names, fpc_names, ".est_w")
  if (any(added %in% names(frame))) {
    stop("The data file has a column whose name starts with '.est_'.", call. = FALSE)
  }
  frame[added] <- purrr::map(c(decl$cluster, decl$strata, decl$fpc, decl$weight),
                             function(name) design_plain(data[[name]]))
  frame$.est_w <- as.numeric(frame$.est_w)

  ids <- if (length(ids_names)) stats::reformulate(ids_names) else ~1
  strata <- if (length(strata_names)) stats::reformulate(strata_names)
  fpc <- if (length(fpc_names)) stats::reformulate(fpc_names)
  nest <- decl$nest
  unknown <- design_unknown_arguments(c("ids", "strata", "weights", "fpc", "data", "nest"))
  if (length(unknown)) {
    stop("svydesign() does not know an argument this tool passes to it.", call. = FALSE)
  }
  # survey can print record values and stratum codes: nothing it says gets out.
  design <- NULL
  utils::capture.output(
    design <- tryCatch(
      withCallingHandlers(
        survey::svydesign(ids = ids, strata = strata, weights = ~.est_w, fpc = fpc,
                          data = frame, nest = nest),
        warning = function(w) invokeRestart("muffleWarning")),
      error = function(e) stop(gate_error(e, "build the design"), call. = FALSE)))
  design
}

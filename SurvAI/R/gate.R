# gate.R: what may leave R for a model, a log or an error message.
#
# gate_text() works by the ORIGIN of a text. "error", "user" and "model" text
# has data values replaced by "[removed]". "store", "report_doc", "skill",
# "prompt" and "table" text is returned unchanged.
#
# Removed: a whole token (or run of whole tokens) of at least 4 characters that
# equals a value of a text, factor or date column, or of an identifier, stratum,
# cluster or weight column; and any run of 7 or more digits. Kept: column names
# and `keep` (category labels of the requested variables). Matching ignores case
# and punctuation at the ends of a value.
#
# An identifier column is one named in `identifiers`, or a whole-number or text
# column with distinct values in more than half the rows. R cannot tell which
# columns are strata, clusters or weights: a caller that knows names them in
# `identifiers` too.
#
# THE LIMITS. A code shorter than 4 characters (NHANES clusters 1 and 2, school
# types E, H and M) is NOT caught here: replacing every such value would destroy
# ordinary sentences. These are kept out because R's own messages are fixed and
# never hold a code. Also not caught: a number written another way than R prints
# it (rounded, or with thousands separators), and a value of more than
# GATE_MAX_WORDS words. A numeric identifier written with a leading zero
# (012345 for 12345) is not caught. A date is caught only as year-month-day.
#
# gate_estimates() cannot tell from the table that a request had a domain: the
# caller names those requests in `domain_ids`, or a small domain's n is shown on
# its overall row. The `note` column passes unchanged, so notes must not state
# small counts. A count hidden as "fewer than 10" can be worked out by
# subtraction when the overall n and the other groups' n are shown: no second
# count is hidden to prevent it.

GATE_ORIGINS_CLEANED <- c("error", "user", "model")
GATE_ORIGINS_PASSED <- c("store", "report_doc", "skill", "prompt", "table")
GATE_MIN_CHARS <- 4L
GATE_MAX_WORDS <- 20L
GATE_REMOVED <- "[removed]"
GATE_FEW <- "fewer than 10"

gate_utf8 <- function(x) {
  x <- as.character(x)
  bad <- !is.na(x) & !validUTF8(x)
  x[bad] <- iconv(x[bad], "latin1", "UTF-8")
  enc2utf8(x)
}

# Typographic hyphens and dashes compare as "-".
gate_dashes <- function(x) gsub("[\u2010-\u2015\u2212]", "-", x)

# The form in which a value and a piece of text are compared.
gate_norm <- function(x) {
  x <- gsub("[[:space:]]+", " ", gate_dashes(tolower(gate_utf8(x))))
  gsub("^[^[:alnum:]]+|[^[:alnum:]]+$", "", x)
}

gate_type <- function(x) {
  if (is.factor(x)) return("category")
  if (inherits(x, "haven_labelled")) {
    # A number that only labels some codes (99 = Refused) stays a number.
    observed <- unclass(x)[!is.na(x)]
    unlabelled <- is.numeric(observed) &&
      !all(observed %in% unclass(attr(x, "labels", exact = TRUE)))
    return(if (unlabelled) "number" else "category")
  }
  if (is.character(x)) return("text")
  if (is.logical(x)) return("boolean")
  if (inherits(x, "Date")) return("date")
  if (inherits(x, "POSIXt")) return("datetime")
  if (inherits(x, "difftime")) return("time")
  if (is.numeric(x)) "number" else "other"
}

gate_is_text <- function(x) is.factor(x) || typeof(x) == "character"

gate_is_whole <- function(x) {
  if (!is.numeric(x)) return(FALSE)
  v <- as.numeric(unclass(x))
  v <- v[is.finite(v)]
  length(v) > 0 && all(v == round(v))
}

gate_is_identifier <- function(x) {
  (gate_is_text(x) || gate_is_whole(x)) &&
    length(unique(x[!is.na(x)])) > length(x) / 2
}

# The ways a column's values may be written in a sentence.
gate_forms <- function(x) {
  if (gate_is_text(x)) return(unique(as.character(x[!is.na(x)])))
  if (!is.numeric(x)) return(unique(as.character(x[!is.na(x)])))
  v <- unique(as.numeric(unclass(x)))
  v <- v[is.finite(v)]
  unique(c(sprintf("%.15g", v), sprintf("%.7g", v)))
}

gate_values <- function(data, identifiers = character()) {
  if (is.null(data)) return(character())
  hit <- purrr::imap_lgl(data, function(x, name) {
    name %in% identifiers || gate_is_text(x) || gate_is_identifier(x) ||
      inherits(x, c("Date", "POSIXt"))
  })
  values <- unique(gate_norm(unlist(purrr::map(data[hit], gate_forms), use.names = FALSE)))
  values[!is.na(values) & nchar(values) >= GATE_MIN_CHARS]
}

gate_word_count <- function(x) {
  if (!length(x)) return(1L)
  min(GATE_MAX_WORDS, max(1L, lengths(regmatches(x, gregexpr("[[:alnum:]]+", x)))))
}

# Every run of one to k whole words of one string, with its position.
gate_spans <- function(s, k) {
  at <- gregexpr("[[:alnum:]]+", s)[[1]]
  if (at[1] < 0) {
    return(tibble::tibble(start = integer(), end = integer(), text = character()))
  }
  start <- as.integer(at)
  end <- start + attr(at, "match.length") - 1L
  n <- length(start)
  width <- pmin(k, n - seq_len(n) + 1L)
  i <- rep(seq_len(n), width)
  j <- i + sequence(width) - 1L
  from <- start[i]
  to <- end[j]
  tibble::tibble(start = from, end = to,
                 text = gsub("[[:space:]]+", " ",
                             gate_dashes(tolower(substring(s, from, to)))))
}

gate_clean_one <- function(s, values, protected, k) {
  if (is.na(s) || !nzchar(s)) return(s)
  spans <- gate_spans(s, k)
  kept <- spans[spans$text %in% protected, ]
  runs <- gregexpr("[0-9]{7,}", s)[[1]]
  digits <- if (runs[1] < 0) {
    tibble::tibble(start = integer(), end = integer())
  } else {
    tibble::tibble(start = as.integer(runs),
                   end = as.integer(runs) + attr(runs, "match.length") - 1L)
  }
  hits <- dplyr::bind_rows(spans[spans$text %in% values, c("start", "end")], digits)
  inside <- purrr::map2_lgl(hits$start, hits$end,
                            function(a, b) any(kept$start <= a & kept$end >= b))
  hits <- hits[!inside, ]
  if (!nrow(hits)) return(s)
  hits <- hits[order(hits$start, hits$end), ]
  block <- cumsum(hits$start > dplyr::lag(cummax(hits$end), default = 0L))
  start <- unname(purrr::map_int(split(hits$start, block), min))
  end <- unname(purrr::map_int(split(hits$end, block), max))
  between <- substring(s, c(1L, end + 1L), c(start - 1L, nchar(s)))
  paste0(paste0(utils::head(between, -1), GATE_REMOVED, collapse = ""),
         utils::tail(between, 1))
}

# The values of a file that may not be quoted, and the most words one of them has. Collecting them
# reads every text and identifier column, and a run cleans many texts against the same file: with a
# memo (an environment that belongs to one run or one session, never a shared one) they are collected
# once for a file and a set of identifier columns. The memo is checked against the file itself, so a
# changed file is never cleaned with the values of another.
gate_known <- function(data, identifiers, memo = NULL) {
  collect <- function() {
    values <- gate_values(data, identifiers)
    list(values = values, words = gate_word_count(values))
  }
  if (!is.environment(memo) || is.null(data)) return(collect())
  if (!identical(memo$gate_data, data)) {
    memo$gate_data <- data
    memo$gate_known <- list()
  }
  key <- paste(c("ids", sort(unique(as.character(identifiers)))), collapse = "\r")
  if (is.null(memo$gate_known[[key]])) {
    # The values without any identifier column are read once; a set of identifier columns adds only
    # the values of those columns, so the design being named does not read the whole file again.
    if (is.null(memo$gate_known[["ids"]])) memo$gate_known[["ids"]] <- collect()
    base <- memo$gate_known[["ids"]]$values
    named <- intersect(as.character(identifiers), names(data))
    values <- unique(c(base, gate_values(data[named], named)))
    memo$gate_known[[key]] <- list(values = values, words = gate_word_count(values))
  }
  memo$gate_known[[key]]
}

gate_text <- function(x, data = NULL, origin, keep = character(), identifiers = character(), memo = NULL) {
  if (missing(origin)) stop("gate_text() needs an origin.", call. = FALSE)
  origin <- match.arg(origin, c(GATE_ORIGINS_CLEANED, GATE_ORIGINS_PASSED))
  if (origin %in% GATE_ORIGINS_PASSED || !length(x)) return(x)
  known <- gate_known(data, identifiers, memo)
  values <- known$values
  protected <- gate_norm(c(names(data), as.character(keep)))
  protected <- protected[!is.na(protected) & nzchar(protected)]
  k <- max(known$words, gate_word_count(protected))
  purrr::map_chr(gate_utf8(x), gate_clean_one, values = values,
                 protected = protected, k = k)
}

# The original message is never read, so it cannot be passed on.
gate_error <- function(e, where) {
  sprintf(paste("The step '%s' stopped with an error. The details are not shown,",
                "so that no data value can appear in them."), where)
}

# Warnings and messages are dropped: R prints them to the log, and they can
# quote values.
gate_try <- function(expr, where) {
  tryCatch(
    withCallingHandlers(expr,
                        warning = function(w) invokeRestart("muffleWarning"),
                        message = function(m) invokeRestart("muffleMessage")),
    error = function(e) {
      structure(list(refused = TRUE, message = gate_error(e, where)), class = "est_refusal")
    })
}

gate_count <- function(n) {
  ifelse(is.na(n), NA_character_,
         ifelse(n < 10, GATE_FEW, sprintf("%.0f", as.numeric(n))))
}

# Names, types, labels and two counts. Never a value, minimum or maximum.
gate_columns <- function(data) {
  distinct <- unname(purrr::map_int(data, function(x) length(unique(x[!is.na(x)]))))
  tibble::tibble(
    name = names(data),
    type = unname(purrr::map_chr(data, gate_type)),
    label = unname(purrr::map_chr(data, function(x) {
      label <- attr(x, "label", exact = TRUE)
      if (is.null(label)) "" else gate_utf8(label)[1]
    })),
    n_missing = gate_count(unname(purrr::map_int(data, function(x) sum(is.na(x))))),
    n_distinct = ifelse(distinct > 100L, "100+", as.character(distinct)))
}

# The estimate table as a model may see it. A row whose group is missing, empty,
# "overall" or "all" is the overall row: its n is shown as it is, unless its
# request is in `domain_ids` (the ids of the requests that have a domain), when it
# is a count like any other. n and n_missing come back as text.
gate_estimates <- function(tbl, domain_ids = character()) {
  if (inherits(tbl, "est_refusal")) return(tbl)
  if (!all(c("status", "group") %in% names(tbl))) {
    stop("gate_estimates() needs the estimate table, with status and group.", call. = FALSE)
  }
  held <- !tbl$status %in% c("shown", "review")
  overall <- is.na(tbl$group) | tolower(tbl$group) %in% c("", "overall", "all")
  if (length(domain_ids)) {
    if (!"request_id" %in% names(tbl)) {
      stop("gate_estimates() needs request_id to apply domain_ids.", call. = FALSE)
    }
    overall <- overall & !tbl$request_id %in% domain_ids
  }
  numbers <- intersect(c("estimate", "se", "ci_low", "ci_high", "moe", "n_eff", "df"), names(tbl))
  tbl[numbers] <- purrr::map(tbl[numbers], function(x) replace(x, held, NA))
  if ("n" %in% names(tbl)) {
    n <- ifelse(overall & !is.na(tbl$n), sprintf("%.0f", as.numeric(tbl$n)), gate_count(tbl$n))
    tbl$n <- replace(n, held & !overall, NA)
  }
  if ("n_missing" %in% names(tbl)) {
    tbl$n_missing <- replace(gate_count(tbl$n_missing), held, NA)
  }
  tbl
}

# design_checks.R: what R checks before it calls survey, which accepts a negative
# weight, a misspelt argument and a size that varies inside a stratum.
#
# Every finding has two messages. `card` is for the analyst's screen and may name
# a stratum or unit. `chat` is for a model, the report and any log: it names the
# check, never a code, and gives a count only if it is at least 10.
#
# THE LIMITS. A documented count is accepted when the cited chunk holds the number,
# which may be there for another reason; numbers written as words are not read.
# F4 sees a cluster only where a last-stage unit holds more than one row. S4
# refuses later-stage codes that start again inside each earlier unit: join the
# codes into one column. None of these checks can find a cluster variable that
# was left out, unless the document gives counts.

DCHK_MIN_SHOWN <- 10L
DCHK_NAMED <- 5L
DCHK_SEP <- "\r"

# --- verifying what the proposer says the document says ------------------------

# The whole numbers written in a text, commas dropped. Digits joined to letters
# (a variable name) and parts of decimals do not count.
dchk_numbers <- function(text) {
  text <- paste(text[!is.na(text)], collapse = " ")
  # Possessive, so a run of digits is taken whole or not at all.
  found <- regmatches(text, gregexpr(
    "(?<![[:alnum:]_])(?<![0-9][.,])[0-9]++(?:[.,][0-9]++)*+(?![[:alnum:]_])",
    text, perl = TRUE))[[1]]
  whole <- found[grepl("^([0-9]+|[0-9]{1,3}(,[0-9]{3})+)$", found)]
  as.numeric(gsub(",", "", whole))
}

dchk_cited_text <- function(cited, chunks) {
  if (is.null(chunks) || !nrow(chunks)) return(character())
  chunks$text[chunks$chunk_id %in% cited]
}

dchk_has_source <- function(cited, chunks) {
  "user" %in% cited || (!is.null(chunks) && any(cited %in% chunks$chunk_id))
}

decl_verify <- function(decl, chunks) {
  count_ok <- function(name) {
    cited <- decl$evidence[[name]]
    "user" %in% cited ||
      decl$documented[[name]] %in% dchk_numbers(dchk_cited_text(cited, chunks))
  }
  counts <- purrr::keep(DECL_COUNTS, function(n) !is.na(decl$documented[[n]]) && !count_ok(n))
  choices <- purrr::keep(DECL_CHOICES, function(n) {
    decl$answers[[n]] != "not_known" && !dchk_has_source(decl$evidence[[n]], chunks)
  })
  # The count reason counts only from the user; the weight-only reason also from
  # a chunk that exists.
  reasons <- purrr::keep(DECL_REASONS, function(n) {
    cited <- decl$evidence[[n]]
    sourced <- if (n == "count_difference_reason") "user" %in% cited else {
      dchk_has_source(cited, chunks)
    }
    !is.null(decl$answers[[n]]) && !sourced
  })
  decl$documented[counts] <- rep(list(NA_real_), length(counts))
  decl$answers[choices] <- rep(list("not_known"), length(choices))
  decl$answers <- decl$answers[!names(decl$answers) %in% reasons]
  dropped <- c(counts, choices, reasons)
  decl$evidence <- decl$evidence[!names(decl$evidence) %in% dropped]
  decl$dropped <- dropped
  decl$design_id <- design_id(decl)
  decl
}

# --- shared pieces ------------------------------------------------------------

dchk_row <- function(check, action, card, chat) {
  tibble::tibble(check = check, action = action, card = card,
                 chat = paste0(check, ": ", chat))
}

dchk_none <- function() {
  tibble::tibble(check = character(), action = character(), card = character(),
                 chat = character())
}

# "12 rows have ..." for a model only when the count is at least 10.
dchk_some <- function(n) if (n >= DCHK_MIN_SHOWN) as.character(n) else "Some"

dchk_named <- function(x) {
  x <- unique(x)
  paste0(paste(utils::head(x, DCHK_NAMED), collapse = ", "),
         if (length(x) > DCHK_NAMED) " and others" else "")
}

dchk_columns <- function(decl) c(decl$weight, decl$strata, decl$cluster, decl$fpc)

dchk_weight_usable <- function(x) {
  !is.factor(x) && !inherits(x, c("Date", "POSIXt")) && is.numeric(unclass(x))
}

# The weight as numbers, or NULL when there is none to use.
dchk_weight <- function(data, decl) {
  if (is.null(decl$weight) || !decl$weight %in% names(data)) return(NULL)
  x <- data[[decl$weight]]
  if (!dchk_weight_usable(x)) return(NULL)
  as.numeric(unclass(x))
}

dchk_positive <- function(data, decl) {
  w <- dchk_weight(data, decl)
  if (is.null(w)) return(rep(TRUE, nrow(data)))
  is.finite(w) & w > 0
}

# A code column as text, NA where the code is missing or blank.
dchk_code <- function(x) {
  x <- as.character(design_plain(x))
  x[!is.na(x) & !nzchar(trimws(x))] <- NA_character_
  x
}

dchk_join <- function(parts, n) {
  if (!length(parts)) return(rep("", n))
  do.call(paste, c(unname(parts), sep = DCHK_SEP))
}

# For each stage: the group the units were drawn within, and the units. As in
# survey, later stages are drawn within the earlier unit, and first-stage codes
# are kept apart by stratum only when nest is TRUE.
dchk_stages <- function(data, decl) {
  n <- nrow(data)
  strata <- purrr::map(decl$strata, function(name) dchk_code(data[[name]]))
  cluster <- purrr::map(decl$cluster, function(name) dchk_code(data[[name]]))
  if (!length(cluster)) cluster <- list(as.character(seq_len(n)))
  purrr::map(seq_along(cluster), function(i) {
    stratum <- if (length(strata)) strata[[min(i, length(strata))]] else rep("", n)
    parent <- if (i > 1L) dchk_join(cluster[seq_len(i - 1L)], n) else rep("", n)
    if (i > 1L && decl$nest && length(strata)) {
      parent <- paste(strata[[1]], parent, sep = DCHK_SEP)
    }
    within <- paste(stratum, parent, sep = DCHK_SEP)
    list(stratum = stratum, within = within,
         unit = paste(if (i > 1L || decl$nest) within else "",
                      dchk_join(cluster[seq_len(i)], n), sep = DCHK_SEP),
         code = cluster[[i]])
  })
}

design_counts <- function(data, decl) {
  w <- dchk_weight(data, decl)
  positive <- dchk_positive(data, decl)
  has <- function(columns) all(columns %in% names(data))
  n_strata <- if (!has(decl$strata)) NA_integer_ else if (!length(decl$strata)) 1L else {
    length(unique(stats::na.omit(dchk_code(data[[decl$strata[1]]])[positive])))
  }
  n_clusters <- if (!has(decl$cluster)) NA_integer_ else if (!length(decl$cluster)) {
    sum(positive)
  } else {
    cluster <- dchk_code(data[[decl$cluster[1]]])
    stratum <- if (length(decl$strata) && has(decl$strata)) {
      dchk_code(data[[decl$strata[1]]])
    } else {
      rep("", nrow(data))
    }
    keep <- positive & !is.na(cluster) & !is.na(stratum)
    length(unique(paste(stratum[keep], cluster[keep], sep = DCHK_SEP)))
  }
  list(n_rows = nrow(data),
       n_cases = sum(positive),
       n_zero_weight = if (is.null(w)) NA_integer_ else sum(w == 0, na.rm = TRUE),
       n_strata = n_strata,
       n_clusters = n_clusters,
       df = n_clusters - n_strata,
       weight_sum = if (is.null(w)) NA_real_ else sum(w[positive]))
}

# --- what this slice refuses --------------------------------------------------

dchk_scope <- function(decl) {
  refuse <- function(card, chat) dchk_row("SCOPE", "STOP", card, chat)
  stages <- max(1L, length(decl$cluster))
  dplyr::bind_rows(
    if (decl$sampling == "nonprobability") {
      refuse(paste("This sample was not drawn at random. Design-based standard errors do not",
                   "apply to it, and this tool does not estimate from it."),
             "a nonprobability sample is not handled.")
    },
    if (decl$sampling == "not_known") {
      refuse(paste("It is not known whether the sample was drawn at random at every stage.",
                   "This tool does not guess. Ask whoever produced the data."),
             "it is not known whether selection was random.")
    },
    if (decl$replicate_weights) {
      refuse("This version does not handle replicate weights. It works from strata and clusters.",
             "replicate weights are not handled in this version.")
    },
    if (length(decl$strata) > stages) {
      refuse(paste("Strata are given stage by stage, and there are more of them than stages.",
                   "Join crossed stratum variables into one column."),
             "there are more stratum columns than stages.")
    },
    if (decl$variance_method == "taylor_wr" && length(decl$fpc)) {
      refuse(paste("The variance method is 'with replacement', which uses no population size,",
                   "but a population size column is named."),
             "a with-replacement method cannot take a population size column.")
    },
    if (decl$variance_method == "taylor_fpc" && !length(decl$fpc)) {
      refuse(paste("The variance method uses a population size, but no population size column",
                   "is named."),
             "the method needs a population size column and none is named.")
    })
}

dchk_missing_columns <- function(data, decl) {
  absent <- setdiff(dchk_columns(decl), names(data))
  if (!length(absent)) return(NULL)
  dchk_row("COL", "STOP", paste0("Not in the data file: ", paste(absent, collapse = ", "), "."),
           "a declared column is not in the data file.")
}

# --- weights ------------------------------------------------------------------

dchk_weights <- function(data, decl) {
  if (is.null(decl$weight)) {
    return(dchk_row("W1", "STOP", "No weight column is named.", "no weight column is named."))
  }
  if (!decl$weight %in% names(data)) return(NULL)
  x <- data[[decl$weight]]
  usable <- dchk_weight_usable(x)
  missing <- if (usable) sum(!is.finite(as.numeric(unclass(x)))) else sum(is.na(x))
  no_weight <- if (missing) {
    dchk_row("W1", "STOP", sprintf("%d rows have no weight.", missing),
             paste(dchk_some(missing), "rows have no weight."))
  }
  if (!usable) {
    return(dplyr::bind_rows(
      no_weight,
      dchk_row("W4", "STOP", "The weight column holds text.",
               "the weight column does not hold numbers.")))
  }
  w <- as.numeric(unclass(x))
  w <- w[is.finite(w)]
  negative <- sum(w < 0)
  zero <- sum(w == 0)
  positive <- w[w > 0]
  total <- sum(positive)
  n <- length(positive)
  empty_stratum <- zero > 0 && length(decl$strata) && all(decl$strata %in% names(data)) && {
    stratum <- dchk_code(data[[decl$strata[1]]])
    length(setdiff(stats::na.omit(stratum), stratum[dchk_positive(data, decl)])) > 0
  }
  dplyr::bind_rows(
    no_weight,
    if (negative) {
      dchk_row("W2", "STOP", sprintf("%d weights are below zero.", negative),
               paste(dchk_some(negative), "weights are below zero."))
    },
    if (zero) {
      note <- if (empty_stratum) " A whole stratum has weight zero." else ""
      dchk_row("W3", "WARN",
               paste0(sprintf("%d rows have weight zero and are not counted as cases.", zero), note),
               paste0(dchk_some(zero), " rows have weight zero and are not counted as cases.", note))
    },
    if (decl$weight_sums_to == "population" && n && abs(total - n) / n <= 0.01) {
      dchk_row("W5", "STOP",
               sprintf("These weights add up to %.0f, about your sample size.", total),
               "the weights add up to about the sample size, not a population.")
    },
    if (n > 1 && diff(range(positive)) <= 1e-8 * max(positive)) {
      dchk_row("W6", "WARN", "Every case has the same weight. Is this the final weight?",
               "every case has the same weight.")
    })
}

# --- a weight and nothing else ------------------------------------------------

# Every design with a weight and no strata or clusters is a finding, with equal
# weights too: leaving clusters out of a self-weighting sample looks the same.
dchk_weight_only <- function(data, decl) {
  if (length(decl$strata) || length(decl$cluster) || is.null(dchk_weight(data, decl))) {
    return(NULL)
  }
  cleared <- !is.null(decl$answers$weight_only_reason)
  dchk_row("A1", if (cleared) "CLEARED" else "STOP",
           "This design is a guess. The standard errors are probably too small.",
           "only a weight is declared, with no strata and no clusters.")
}

# --- strata and clusters ------------------------------------------------------

dchk_structure <- function(data, decl) {
  columns <- c(decl$strata, decl$cluster)
  codes <- purrr::map(purrr::set_names(columns), function(name) dchk_code(data[[name]]))
  lacking <- function(names_) {
    if (!length(names_)) return(0L)
    sum(Reduce(`|`, purrr::map(unname(codes[names_]), is.na)))
  }
  missing <- purrr::imap(list(stratum = decl$strata, cluster = decl$cluster), function(cols, what) {
    n <- lacking(cols)
    if (n) {
      dchk_row("S1", "STOP", sprintf("%d rows have no %s code.", n, what),
               sprintf("%s rows have no %s code.", dchk_some(n), what))
    }
  })
  missing <- dplyr::bind_rows(missing)
  # The other checks need complete codes.
  if (nrow(missing)) return(missing)

  stages <- dchk_stages(data, decl)
  positive <- dchk_positive(data, decl)

  repeated <- if (length(decl$strata) && length(decl$cluster) && !decl$nest) {
    pairs <- unique(data.frame(stratum = codes[[decl$strata[1]]], code = codes[[decl$cluster[1]]]))
    twice <- pairs$code[duplicated(pairs$code)]
    if (length(twice)) {
      dchk_row("S2", "STOP",
               paste0("The same cluster code appears in more than one stratum (",
                      dchk_named(twice), "). Do the codes start again in each stratum?"),
               "the same cluster code appears in more than one stratum.")
    }
  }

  # One unit in a first-stage stratum, counted over cases and over all rows.
  first <- stages[[1]]
  stratum <- first$stratum
  single <- function(rows) {
    pairs <- unique(data.frame(stratum = stratum[rows], unit = first$unit[rows]))
    names(which(table(pairs$stratum) == 1L))
  }
  lonely <- if (!length(decl$strata)) {
    if (length(unique(first$unit[positive])) < 2L) "the whole sample"
  } else {
    union(single(positive), single(rep(TRUE, nrow(data))))
  }
  alone <- if (length(lonely)) {
    dchk_row("S3", "STOP",
             sprintf("%s has one %s.",
                     if (length(decl$strata)) paste("Stratum", dchk_named(lonely)) else "The file",
                     if (length(decl$cluster)) "cluster" else "case"),
             "a stratum has only one first-stage unit.")
  }

  crossing <- purrr::map(seq_along(decl$cluster)[-1], function(i) {
    pairs <- unique(data.frame(code = stages[[i]]$code, parent = stages[[i]]$within))
    twice <- pairs$code[duplicated(pairs$code)]
    if (length(twice)) {
      dchk_row("S4", "STOP",
               sprintf(paste("Unit %s of stage %d appears in more than one unit of the stage",
                             "before. If the codes start again inside each, make one column",
                             "that joins the two codes."), dchk_named(twice), i),
               "a later-stage unit appears in more than one earlier unit.")
    }
  })

  dplyr::bind_rows(repeated, alone, dplyr::bind_rows(crossing))
}

# --- finite population correction ---------------------------------------------

dchk_fpc <- function(data, decl) {
  if (!length(decl$fpc)) return(NULL)
  stop_row <- function(check, card, chat) dchk_row(check, "STOP", card, chat)
  stages <- dchk_stages(data, decl)
  every <- "Give a population size for every stage, or for none."
  numeric <- purrr::map_lgl(decl$fpc, function(name) dchk_weight_usable(data[[name]]))
  values <- if (all(numeric)) {
    purrr::map(decl$fpc, function(name) as.numeric(unclass(data[[name]])))
  }
  short <- if (length(decl$fpc) != length(stages)) {
    stop_row("F3", every, "population sizes are not given for every stage.")
  } else if (!all(numeric) || !all(is.finite(unlist(values)))) {
    stop_row("F3", paste(every, "A size is missing or is not a number."),
             "a population size is missing or is not a number.")
  }

  # F4 does not depend on the sizes being usable.
  last <- stages[[length(stages)]]
  taken <- if (length(decl$cluster) && anyDuplicated(last$unit)) {
    dchk_row("F4", if (decl$answers$all_taken == "yes") "CLEARED" else "STOP",
             "Was everyone in each selected cluster taken?",
             "the last declared stage is a cluster with a population size.")
  }
  if (!is.null(short)) return(dplyr::bind_rows(short, taken))

  # survey reads all the columns together as sizes if any value is above 1,
  # else as fractions.
  all_values <- unlist(values)
  sizes <- any(all_values > 1)
  unreadable <- if (any(all_values <= 0)) {
    stop_row("F1", "A population size is zero or below.", "a population size is zero or below.")
  } else if (sizes && any(all_values < 1)) {
    stop_row("F1", "Some values are population sizes and some are fractions, or a fraction is above 1.",
             "population sizes and fractions are mixed, or a fraction is above 1.")
  } else if (all(all_values == 1)) {
    stop_row("F1", "Every value is 1, which could be a size or a fraction. Give the sizes.",
             "every value is 1, so sizes and fractions cannot be told apart.")
  }
  if (!is.null(unreadable)) return(dplyr::bind_rows(unreadable, taken))

  by_stage <- purrr::map2(seq_along(stages), values, function(i, size) {
    stage <- stages[[i]]
    pairs <- unique(data.frame(within = stage$within, unit = stage$unit))
    sampled <- table(pairs$within)
    varies <- names(which(purrr::map_int(split(size, stage$within),
                                         function(v) length(unique(v))) > 1L))
    at <- match(names(sampled), stage$within)
    population <- size[at]
    n <- as.integer(sampled)
    below <- which(sizes & population < n)
    # One sampled unit of several, at a later stage: survey stops at estimate time.
    partial <- if (sizes) population > 1 else population < 1
    where <- function(keys) {
      rows <- match(keys, stage$within)
      if (i == 1L) stage$stratum[rows] else stages[[i - 1L]]$code[rows]
    }
    place <- if (i == 1L) "stratum" else "unit"
    dplyr::bind_rows(
      if (length(below)) {
        stop_row("F1", sprintf("The population size %s is smaller than the %d sampled (stage %d).",
                               format(population[below[1]]), n[below[1]], i),
                 "a population size is smaller than the number sampled.")
      },
      if (length(varies)) {
        stop_row("F2", sprintf("Population size changes inside %s %s (stage %d).", place,
                               dchk_named(where(varies)), i),
                 "a population size changes where it should be constant.")
      },
      if (i > 1L && any(n == 1L & partial)) {
        stop_row("S3", sprintf("One unit was sampled at stage %d inside %s, out of more than one.",
                               i, dchk_named(where(names(sampled)[n == 1L & partial]))),
                 "only one unit was sampled inside an earlier unit that holds more.")
      })
  })
  dplyr::bind_rows(dplyr::bind_rows(by_stage), taken)
}

# --- the documented counts ----------------------------------------------------

dchk_documented <- function(data, decl) {
  counts <- design_counts(data, decl)
  words <- c(n_cases = "cases", n_strata = "strata", n_clusters = "clusters")
  said <- unlist(decl$documented[DECL_COUNTS])
  have <- unlist(counts[DECL_COUNTS])
  unknown <- words[DECL_COUNTS[is.na(said)]]
  differ <- DECL_COUNTS[!is.na(said) & !is.na(have) & said != have]
  reason <- !is.null(decl$answers$count_difference_reason) &&
    "user" %in% decl$evidence$count_difference_reason
  different <- purrr::map(differ, function(name) {
    shown <- if (min(said[[name]], have[[name]]) >= DCHK_MIN_SHOWN) {
      sprintf(" (document %.0f, declaration %.0f)", said[[name]], have[[name]])
    } else ""
    dchk_row("C1", if (reason) "CLEARED" else "STOP",
             sprintf("The document says %.0f %s; your declaration gives %.0f.", said[[name]],
                     words[[name]], have[[name]]),
             paste0("the number of ", words[[name]], " differs from the document", shown, "."))
  })
  dplyr::bind_rows(
    if (length(unknown)) {
      sentence <- paste0("The counts were not compared: ", paste(unknown, collapse = ", "), ".")
      dchk_row("C1", "WARN", sentence, sentence)
    },
    dplyr::bind_rows(different))
}

design_checks <- function(data, decl) {
  columns <- dchk_missing_columns(data, decl)
  present <- function(x) all(x %in% names(data))
  dplyr::bind_rows(
    dchk_none(),
    dchk_scope(decl),
    columns,
    dchk_weights(data, decl),
    dchk_weight_only(data, decl),
    if (present(c(decl$strata, decl$cluster))) dchk_structure(data, decl),
    # The stages need complete codes.
    if (present(c(decl$strata, decl$cluster, decl$fpc)) &&
        length(decl$strata) <= max(1L, length(decl$cluster)) &&
        !anyNA(unlist(purrr::map(c(decl$strata, decl$cluster),
                                 function(name) dchk_code(data[[name]]))))) {
      dchk_fpc(data, decl)
    },
    if (is.null(columns)) dchk_documented(data, decl))
}

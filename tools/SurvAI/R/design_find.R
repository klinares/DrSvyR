# design_find.R: which columns of a file could be the weight, the strata and the clusters, found by
# R from their names, labels and structure and tried with design_checks(). The text goes to a model
# and into the chat: column names, reasons, counts and the `chat` text of checks only. Never the
# `card` text, which can name a stratum code. Nothing here computes a standard error.
# Function definitions and constants only.

# A column of countries is a stratum candidate: in a file that pools countries each is a sample of its
# own. A sampling point is a cluster candidate by its label.
FIND_COUNTRY <- "^pa[i\u00ed]s$|^country$|^idenpa$|^cntry$"
FIND_PATTERNS <- c(weight = "wt|weight|peso|ponder|factor de exp|^pw$",
                   strata = paste0("strat|estrat|", FIND_COUNTRY),
                   cluster = paste0("psu|upm|cluster|conglom|primary sampling|sampling point|punto muestral|",
                                    "denominaci[o\u00f3]n muestral|(unidad|lugar|punto) de muestreo"))
FIND_SAME_MEAN <- 0.02   # weights that average the same in each country, to this share of the mean
FIND_ROLE_WORDS <- c(weight = "Weight", strata = "Stratum", cluster = "Cluster")
FIND_MAX <- 3L        # candidates kept for each role

find_label <- function(x) {
  label <- attr(x, "label", exact = TRUE)
  if (is.character(label) && length(label) == 1L && !is.na(label)) label else ""
}

# Every value of the column has a value label: a classification, not a measure. (A weight may carry a
# label or two, for a missing code; it does not carry one for each value.)
find_all_labelled <- function(x) {
  labels <- attr(x, "labels", exact = TRUE)
  length(labels) > 0L && all(unique(unclass(x)[!is.na(x)]) %in% unname(labels))
}

# A weight is numeric, complete and not negative, and not a column of labelled codes, whatever its
# label says; codes are complete, repeat and differ.
find_fits <- function(x, role) {
  if (role == "weight") {
    if (!dchk_weight_usable(x) || find_all_labelled(x)) return(FALSE)
    w <- as.numeric(unclass(x))
    return(all(is.finite(w)) && all(w >= 0) && any(w > 0))
  }
  code <- dchk_code(x)
  !anyNA(code) && length(unique(code)) > 1L && anyDuplicated(code) > 0L
}

# Column names that say the role first, then those whose label does. A label does not make a column a
# candidate for one role when its own name says another (a column named strata whose label speaks of a
# weight is a stratum candidate): files carry mislaid labels more often than misnamed columns.
find_candidates <- function(data, role, taken = character()) {
  pattern <- FIND_PATTERNS[[role]]
  lower <- tolower(names(data))
  named <- grepl(pattern, lower, perl = TRUE)
  other <- purrr::reduce(purrr::map(FIND_PATTERNS[setdiff(names(FIND_PATTERNS), role)], function(p) grepl(p, lower, perl = TRUE)), `|`)
  labelled <- grepl(pattern, tolower(purrr::map_chr(data, find_label)), perl = TRUE)
  hit <- setdiff(c(names(data)[named], names(data)[!named & labelled & !other]), taken)
  as.character(utils::head(purrr::keep(hit, function(name) find_fits(data[[name]], role)), FIND_MAX))
}

# One combination through design_checks(). Cluster codes are taken to start again in each stratum
# only where the check for a repeated code fires without it.
find_try <- function(data, weight, strata, cluster) {
  declared <- function(nest) {
    decl_new(sampling = "probability", weight = weight, strata = strata, cluster = cluster, nest = nest)
  }
  decl <- declared(FALSE)
  found <- design_checks(data, decl)
  nest <- "S2" %in% found$check
  if (nest) {
    decl <- declared(TRUE)
    found <- design_checks(data, decl)
  }
  list(weight = weight, strata = strata, cluster = cluster, nest = nest, checks = found,
       counts = design_counts(data, decl), stops = sum(found$action == "STOP"))
}

# Every unit of `fine` lies inside one unit of `coarse`, and there are more of them.
find_inside <- function(data, fine, coarse, strata, nest) {
  stratum <- if (nest && length(strata)) dchk_code(data[[strata]]) else rep("", nrow(data))
  key <- function(name) paste(stratum, dchk_code(data[[name]]), sep = DCHK_SEP)
  pairs <- unique(data.frame(fine = key(fine), coarse = key(coarse)))
  !anyDuplicated(pairs$fine) && length(unique(pairs$fine)) > length(unique(pairs$coarse))
}

# Two columns divide the cases the same way: each value of one goes with one value of the other.
find_same_groups <- function(data, a, b) {
  pairs <- unique(data.frame(a = dchk_code(data[[a]]), b = dchk_code(data[[b]])))
  !anyDuplicated(pairs$a) && !anyDuplicated(pairs$b)
}

# The column of countries, when the file holds more than one: by its name or its label.
find_pooled <- function(data, strata) {
  says <- function(name) grepl(FIND_COUNTRY, tolower(c(name, find_label(data[[name]]))), perl = TRUE)
  purrr::detect(strata, function(name) any(says(name)))
}

# The weight averages the same in every country: it balances the cases inside each one and does not
# scale the countries to their populations.
find_balanced <- function(data, weight, pooled) {
  if (is.null(pooled) || !length(weight)) return(character())
  as.character(purrr::keep(weight, function(name) {
    w <- as.numeric(unclass(data[[name]]))
    means <- tapply(w, dchk_code(data[[pooled]]), mean)
    all(abs(means - mean(w)) <= FIND_SAME_MEAN * mean(w)) && length(unique(w)) > 1L
  }))
}

# The candidates, and their combinations: one with a cluster before none (a cluster column is not
# dropped to be rid of a finding: that would understate the margin of error), then by the number of
# STOP findings, then a stratum before none (without it, codes that start again in each stratum
# merge), then the coarser cluster. Never by a standard error.
design_find <- function(data) {
  weight <- find_candidates(data, "weight")
  strata <- find_candidates(data, "strata", weight)
  cluster <- find_candidates(data, "cluster", c(weight, strata))
  none <- list(character())
  tried <- if (length(weight)) {
    grid <- expand.grid(w = seq_along(weight), s = seq_len(length(strata) + 1L),
                        k = seq_len(length(cluster) + 1L))
    purrr::pmap(grid, function(w, s, k) {
      find_try(data, weight[w], c(as.list(strata), none)[[s]], c(as.list(cluster), none)[[k]])
    })
  } else {
    list()
  }
  if (length(tried)) {
    tried <- tried[order(purrr::map_lgl(tried, function(x) !length(x$cluster)),
                         purrr::map_dbl(tried, "stops"),
                         purrr::map_lgl(tried, function(x) !length(x$strata)),
                         purrr::map_dbl(tried, function(x) x$counts$n_clusters))]
  }
  first <- if (length(tried)) tried[[1]]
  pairs <- expand.grid(fine = cluster, coarse = cluster, stringsAsFactors = FALSE)
  pairs <- pairs[pairs$fine != pairs$coarse, ]
  inside <- if (nrow(pairs)) {
    pairs[purrr::map2_lgl(pairs$fine, pairs$coarse, function(fine, coarse) {
      find_inside(data, fine, coarse, first$strata, isTRUE(first$nest))
    }), ]
  } else {
    pairs
  }
  passing <- purrr::keep(strata, function(name) {
    any(purrr::map_lgl(tried, function(x) identical(x$strata, name) && x$stops == 0))
  })
  # stratum candidates that divide the cases the same way are one choice, not a conflict: each stands
  # for the first of its kind
  kind <- purrr::map_chr(strata, function(name) {
    purrr::detect(strata, function(before) find_same_groups(data, before, name))
  })
  same <- data.frame(column = strata[kind != strata], as = kind[kind != strata])
  distinct <- unique(kind[strata %in% passing])
  pooled <- find_pooled(data, strata)
  list(weight = weight, strata = strata, cluster = cluster, tried = tried, inside = inside, same = same,
       pooled = pooled, balanced = find_balanced(data, weight, pooled),
       conflict = if (length(distinct) > 1L) distinct else character(),
       constant = as.character(purrr::keep(weight, function(name) length(unique(data[[name]])) == 1L)))
}

find_candidate_line <- function(data, found, role) {
  columns <- found[[role]]
  word <- FIND_ROLE_WORDS[[role]]
  if (!length(columns)) return(paste0(word, ": no column's name or label says so, with a fitting structure."))
  why <- purrr::map_chr(columns, function(name) {
    by <- if (grepl(FIND_PATTERNS[[role]], tolower(name), perl = TRUE)) "its name says so" else "its label says so"
    paste0(name, " (", by, if (name %in% found$constant) "; the same for every case: self-weighting", ")")
  })
  paste0(word, " candidates: ", paste(why, collapse = ", "), ".")
}

find_named <- function(x) if (length(x)) paste(x, collapse = ", ") else "none"

find_combination_lines <- function(x) {
  c(paste0("weight ", x$weight, "; strata ", find_named(x$strata), "; cluster ", find_named(x$cluster),
           "; cluster codes start again in each stratum: ", if (x$nest) "yes" else "no", "."),
    paste0("Counted in the file, not documented: ", x$counts$n_cases, " cases, ", x$counts$n_strata,
           " strata, ", x$counts$n_clusters, " first-stage units, ", x$counts$df, " degrees of freedom."),
    paste("-", x$checks$action, x$checks$chat, recycle0 = TRUE))
}

# What R found, one line a piece. It holds no value of a column.
design_find_text <- function(data, found = design_find(data)) {
  first <- if (length(found$tried)) found$tried[[1]]
  # A stratum candidate left out of the first combination says why.
  left <- unlist(purrr::map(setdiff(found$strata, first$strata), function(name) {
    with <- purrr::detect(found$tried, function(x) identical(x$strata, name))
    stops <- with$checks$chat[with$checks$action == "STOP"]
    if (length(stops)) paste0("With ", name, " as strata: ", paste(stops, collapse = " "))
  }))
  c(purrr::map_chr(names(FIND_ROLE_WORDS), function(role) find_candidate_line(data, found, role)),
    paste0("Every ", found$inside$fine, " unit lies inside one ", found$inside$coarse, " unit, so ",
           found$inside$coarse, " is the earlier stage.", recycle0 = TRUE),
    if (!is.null(found$pooled)) {
      paste0("The file pools ", length(unique(dchk_code(data[[found$pooled]]))), " countries (", found$pooled,
             "): each is a sample of its own, so ", found$pooled, " is a stratum at least.")
    },
    paste0(found$balanced, " averages the same in every country: it balances the cases inside each one and does not ",
           "scale the countries to their populations. An estimate for all of them together counts each by its ",
           "number of cases; an estimate for one country, or by ", found$pooled, ", is not affected.", recycle0 = TRUE),
    paste0(found$same$column, " and ", found$same$as, " divide the cases the same way: either gives the same strata.", recycle0 = TRUE),
    if (length(found$conflict)) {
      paste0("Conflict: more than one stratum candidate passes the checks (",
             paste(found$conflict, collapse = ", "), "); the file does not settle which was used.")
    },
    if (!is.null(first)) c("The first combination found:", find_combination_lines(first)),
    left)
}

# report_rules.R: which estimates are shown, which go to review and which are
# held back. The ordered tables of the report rules (specification 16, in git history),
# rule 1: R applies the rows in order and stops at the first that decides.
#
# The rows for proportions follow the NCHS presentation standard (Series 2,
# No. 175); the table for means is local practice. A "review" row keeps its
# numbers: the screen that shows it must hold it back unless the analyst chooses.
# Notes are read by a model unchanged, so none states a count of cases below 30.
# (The few-clusters caution states degrees of freedom, a count of clusters that
# the table already carries.)

# PROVISIONAL, AWAITS KEVIN'S DECISION. Below this many degrees of freedom every
# row with numbers carries a caution that its margin of error is likely too
# small. tests/coverage.csv has 95% intervals for a mean covering 82 to 83% of the
# time at 14 degrees of freedom (one population, very unequal clusters) and
# within 93 to 97% at about 197; nothing between was simulated, so 30 is a
# cautious judgement and not a measured boundary.
FEW_CLUSTERS_DF <- 30

REPORT_RULES <- list(
  name = "defaults 2026-12",
  min_n = 30,          # cases, and effective cases for a proportion
  max_width = 0.30,    # a proportion's interval this wide or wider is held back
  min_width = 0.05,    # the relative width test applies above this width
  rel_width = 1.30,    # and holds back a width above this multiple of the estimate
  min_df = 8,          # fewer degrees of freedom go to review
  caution_df = FEW_CLUSTERS_DF  # fewer carry a caution, shown or not
)

RULES_NOTES <- list(
  few = "too few cases",
  no_df = "no degrees of freedom",
  wide = "interval too wide",
  uncertain = "too uncertain for its size",
  none = "none observed among %d sampled cases",
  all = "all of %d sampled cases",
  clusters = "few clusters: the standard error is itself uncertain",
  complement = "the complement of this figure may be unreliable",
  caution = paste("caution, the margin of error is likely too small: only %d degrees",
                  "of freedom (sampled clusters minus strata)"))

RULES_NUMBERS <- c("estimate", "se", "ci_low", "ci_high", "moe", "n_eff")

# Too wide for the size of `share`: asked of a proportion and of its complement.
rules_relative <- function(width, share, settings) {
  width > settings$min_width && width < settings$max_width &&
    width > settings$rel_width * share
}

rules_decide <- function(status, notes) list(status = status, notes = notes)

rules_proportion <- function(row, settings) {
  p <- row$estimate
  width <- row$ci_high - row$ci_low
  if (row$n < settings$min_n || isTRUE(row$n_eff < settings$min_n)) {
    return(rules_decide("held", RULES_NOTES$few))
  }
  if (!isTRUE(row$df >= 1) || is.na(width) || is.na(row$n_eff)) {
    return(rules_decide("held", RULES_NOTES$no_df))
  }
  if (width >= settings$max_width) return(rules_decide("held", RULES_NOTES$wide))
  end <- p == 0 || p == 1
  if (!end && rules_relative(width, p, settings)) {
    return(rules_decide("held", RULES_NOTES$uncertain))
  }
  review <- c(if (end) sprintf(if (p == 0) RULES_NOTES$none else RULES_NOTES$all,
                               as.integer(row$n)),
              if (row$df < settings$min_df) RULES_NOTES$clusters)
  complement <- if (!end && rules_relative(width, 1 - p, settings)) RULES_NOTES$complement
  rules_decide(if (length(review)) "review" else "shown", c(review, complement))
}

rules_mean <- function(row, settings) {
  if (row$n < settings$min_n) return(rules_decide("held", RULES_NOTES$few))
  if (!isTRUE(row$df >= 1) || is.na(row$moe)) return(rules_decide("held", RULES_NOTES$no_df))
  if (row$df < settings$min_df) return(rules_decide("review", RULES_NOTES$clusters))
  rules_decide("shown", character())
}

# The few-clusters caution of one row's degrees of freedom, or NULL.
rules_caution <- function(df, settings = REPORT_RULES) {
  if (isTRUE(df >= 1 && df < settings$caution_df)) sprintf(RULES_NOTES$caution, as.integer(df))
}

# The same caution as one sentence above a table: the fewest degrees of freedom
# among the rows that have numbers, or NULL.
rules_caution_line <- function(rows, settings = REPORT_RULES) {
  df <- rows$df[rows$status != "held" & !is.na(rows$df) & rows$df >= 1]
  found <- if (length(df)) rules_caution(min(df), settings)
  if (!is.null(found)) {
    paste0("C", substring(found, 2), ". The true uncertainty is probably larger than shown.",
           " Each row concerned says so in its note.")
  }
}

# Fills status and note. A held row loses its numbers and keeps its n, its
# missing count and its degrees of freedom. A row already held is left alone.
apply_report_rules <- function(tbl, settings = REPORT_RULES) {
  decided <- purrr::map(seq_len(nrow(tbl)), function(i) {
    row <- as.list(tbl[i, ])
    note <- if (is.na(row$note)) "" else row$note
    if (identical(row$status, "held")) return(rules_decide("held", note))
    rule <- if (row$stat == "proportion") rules_proportion else rules_mean
    found <- rule(row, settings)
    # A held row has no margin of error to be cautious about.
    if (found$status != "held") {
      found$notes <- c(found$notes, rules_caution(row$df, settings))
    }
    # A second application adds no note twice.
    found$notes <- paste(unique(c(found$notes, strsplit(note, "; ", fixed = TRUE)[[1]])),
                         collapse = "; ")
    found
  })
  tbl$status <- purrr::map_chr(decided, "status")
  tbl$note <- purrr::map_chr(decided, "notes")
  held <- tbl$status == "held"
  tbl[RULES_NUMBERS] <- purrr::map(tbl[RULES_NUMBERS], function(x) replace(x, held, NA_real_))
  tbl
}

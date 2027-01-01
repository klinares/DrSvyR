# report_estimator.R: the estimator's HTML report, written through the shared report_html().
#
# estimator_report(ctx, file). ctx is the run's context (an environment or a list):
#   data, decl, requests, estimates (after the report rules), checks (design_checks), match
#   (match_figures) or NULL, attempts, figures_choice, verdicts (list(design =, results =), or a list of
#   verdicts carrying $stage, oldest first), passages (ref, passage_id, kind, pages, show_text), chunks,
#   log (the decision log), store_version, data_id, survey_title, interpretation (optional text),
#   show_review (optional "request_id|group" keys of "review" rows the analyst chose to show).
# Returns the file path, invisibly. When it cannot make an honest report it stops with a fixed message
# that holds no data value, and writes nothing.
#
# THE LIMITS. The export scan reads the text that comes from the user or a model (title, labels,
# reasons, figure sources, review text, interpretation, the decision log) with gate_text(); R's own
# sentences, store references and report headings are not scanned. It keeps gate_text()'s limits:
# values shorter than 4 characters are not caught, a text that names a number of a row waiting for
# review is withheld even when it meant something else (a count, say), and a year or threshold typed in a label that equals
# a value of a number column with many distinct values blocks the report. No small-cell count is
# printed by R; a count written in words by a reviewer is not detected. The number check of the
# interpretation shows only that each number is one R has, not that it is used for the right thing.

ESTREP_STATUS <- "Working analysis, not cleared for release"
ESTREP_ASSUMED <- paste("The sample design was assumed, not documented.",
                        "The standard errors are probably too small.")
ESTREP_NO_DETECTION <- paste("Nothing in this tool could have found a missing cluster variable",
                             "in this file.")
ESTREP_NOT_REVIEWED <- paste("NOT REVIEWED: there is no faculty approval of both the design and",
                             "the results shown here.")
ESTREP_INTERVAL <- paste(
  "A 95% interval is a range made by a method that would contain the population value in about 95 of",
  "100 samples drawn by this design; it does not cover errors from question wording, people who did",
  "not answer, people the sample could not reach, or a wrongly declared design.")
ESTREP_MATCH_LIMIT <- paste(
  "A reproduced standard error does not prove the design: it cannot reveal a feature that was not",
  "declared, and it says nothing about estimates of other variables or groups.")
ESTREP_DROPPED <- paste("The drafted interpretation was left out: it holds a number that the tool did not",
                        "compute.")
ESTREP_WITHHELD <- paste("Not printed: the text quotes a figure that is held for the analyst's",
                         "review.")
ESTREP_FLAT_SHARE <- paste(
  "the standard error is zero because this share does not vary under the declared design; the",
  "interval is based on the number of cases and is deliberately cautious.")
ESTREP_PACKAGES <- c("survey", "haven", "ggplot2", "htmltools", "digest", "commons", "ellmer", "btw")
ESTREP_TABLE_STYLE <- "border-collapse:collapse; font-size:14px; width:100%; margin-bottom:0.8rem;"
ESTREP_TH_STYLE <- "text-align:left; border-bottom:1px solid #999; padding:4px 6px; vertical-align:bottom;"
ESTREP_TD_STYLE <- "border-bottom:1px solid #ddd; padding:4px 6px; vertical-align:top;"

estrep_stop <- function(...) {
  stop(structure(class = c("est_report_blocked", "error", "condition"),
                 list(message = paste0("No report was written. ", ...), call = NULL)))
}

# --- small pieces -------------------------------------------------------------

# A text from the user or a model: it is noted for the export scan and returned.
estrep_free <- function(scan, part, x) {
  x <- as.character(unlist(x))
  x <- x[!is.na(x)]
  if (length(x)) scan$texts <- c(scan$texts, stats::setNames(x, rep(part, length(x))))
  x
}

estrep_scan <- function(scan, ctx) {
  texts <- scan$texts
  if (!length(texts)) return(invisible(TRUE))
  decl <- ctx[["decl"]]
  # The store's own version is a checksum and may hold a long run of digits: it is not a value from
  #   the data, so it is set aside before the scan. Nothing else is.
  version <- ctx[["store_version"]]
  if (is.null(version) && !is.null(ctx[["store"]])) version <- store_version(ctx[["store"]])
  version <- as.character(version %||% "")[1]
  said <- unname(texts)
  if (!is.na(version) && grepl("^[0-9a-f]{32}$", version)) said <- gsub(version, "the store version", said, fixed = TRUE)
  cleaned <- gate_text(said, ctx[["data"]], origin = "user", keep = role_categories(ctx),
                       identifiers = as.character(c(decl$cluster, decl$strata, decl$weight)))
  found <- unique(names(texts)[cleaned != gate_utf8(said)])
  if (length(found)) {
    estrep_stop("The export scan found a value from the data file, or a run of 7 or more digits, in: ",
                paste(found, collapse = ", "), ".")
  }
  invisible(TRUE)
}

estrep_p <- function(...) htmltools::tags$p(...)

estrep_list <- function(items) {
  if (length(items)) htmltools::tags$ul(purrr::map(items, htmltools::tags$li))
}

# rows: a list of htmltools rows, or of lists of cells.
estrep_table <- function(header, rows) {
  htmltools::tags$table(
    style = ESTREP_TABLE_STYLE,
    htmltools::tags$thead(htmltools::tags$tr(purrr::map(header, function(h) {
      htmltools::tags$th(style = ESTREP_TH_STYLE, h)
    }))),
    htmltools::tags$tbody(purrr::map(rows, function(row) {
      if (inherits(row, "shiny.tag")) return(row)
      htmltools::tags$tr(purrr::map(row, function(cell) {
        htmltools::tags$td(style = ESTREP_TD_STYLE, cell)
      }))
    })))
}

# --- numbers ------------------------------------------------------------------

# A share (0 to 1), or its SE or margin, in percent or points with one decimal. A
# value that is not zero never prints as 0.0, nor one below 100 as 100.0.
estrep_pct <- function(x) {
  purrr::map_chr(as.numeric(x), function(v) {
    if (is.na(v)) return("")
    v <- 100 * v
    out <- sprintf("%.1f", v)
    if (v > 1e-9 && out == "0.0") return("under 0.1")
    if (v < 100 - 1e-9 && out == "100.0") return("over 99.9")
    out
  })
}

# TRUE for a standard error that is zero or only rounding noise.
estrep_flat <- function(se, estimate = 0) {
  is.finite(se) & se <= EST_ZERO_SE * pmax(abs(estimate), 1, na.rm = TRUE)
}

# Decimals for a mean: the smallest standard error gets two significant figures.
estrep_decimals <- function(se, estimate = 0) {
  se <- se[is.finite(se) & !estrep_flat(se, estimate)]
  if (!length(se)) return(2L)
  as.integer(min(6, max(0, 1 - floor(log10(min(se))))))
}

estrep_num <- function(x, digits) {
  purrr::map_chr(as.numeric(x), function(v) {
    if (is.na(v)) return("")
    out <- formatC(v, format = "f", digits = digits)
    if (v != 0 && as.numeric(out) == 0) formatC(v, format = "g", digits = 2) else out
  })
}

# The gate's rule for a count: below 10 it is not printed. A missing count of
# zero describes nobody and is printed (report rule 4).
estrep_count <- function(n, small_hidden = TRUE, zero = FALSE) {
  if (is.character(n)) return(n)
  if (is.na(n)) return("")
  if (zero && n == 0) return("0")
  if (small_hidden) gate_count(n) else sprintf("%.0f", as.numeric(n))
}

estrep_format <- function(rows, field, digits) {
  if (rows$stat[1] == "proportion") estrep_pct(rows[[field]]) else estrep_num(rows[[field]], digits)
}

# --- the estimates ------------------------------------------------------------

estrep_key <- function(tbl) paste(tbl$request_id, tbl$group, sep = "|")

# Which rows may be printed: "shown", and "review" rows the analyst chose.
estrep_printed <- function(tbl, ctx) {
  tbl$status %in% "shown" |
    (tbl$status %in% "review" & estrep_key(tbl) %in% as.character(ctx[["show_review"]]))
}

# The numbers of rows waiting for review: all of them as one string, and as whole numbers those
# of 10 or more, which a text may quote without decimals. No free text may quote either.
estrep_waiting <- function(tbl, ctx) {
  waiting <- tbl[tbl$status %in% "review" & !estrep_printed(tbl, ctx), ]
  fields <- intersect(c("estimate", "se", "ci_low", "ci_high", "moe"), names(waiting))
  numbers <- unlist(waiting[fields])
  numbers <- numbers[is.finite(numbers) & !numbers %in% c(0, 1)]
  scale <- ifelse(waiting$stat == "proportion", 100, 1)
  shown <- abs(unlist(purrr::map(fields, function(f) waiting[[f]] * scale)))
  shown <- shown[is.finite(shown) & shown >= 10]
  list(all = paste(sprintf("%.10f", numbers), collapse = " "),
       whole = unique(c(floor(shown + 0.5), as.numeric(sprintf("%.0f", shown)))))
}

# TRUE when a text quotes one of the waiting numbers, with decimals or as a whole number.
estrep_quotes <- function(text, waiting) {
  if (!nzchar(waiting$all)) return(FALSE)
  text <- gsub("(?<=[0-9]),(?=[0-9]{3})", "", text, perl = TRUE)
  # "95% interval" names the method, not a figure.
  text <- gsub("95 ?(%|percent)?( confidence)? interval", " ", text)
  found <- unlist(regmatches(text, gregexpr("[0-9]*[.][0-9]+", text)))
  whole <- unlist(regmatches(text, gregexpr(
    "(?<![0-9A-Za-z_.])[0-9]+(?![0-9A-Za-z_]|[.][0-9])", text, perl = TRUE)))
  any(as.numeric(whole) %in% waiting$whole) ||
    (length(found) > 0 &&
       length(setdiff(unique(found),
                      unknown_numbers(paste(found, collapse = " "), waiting$all))) > 0)
}

# A model's text as it may be printed, noted for the scan.
estrep_model <- function(scan, part, text, waiting) {
  text <- paste(as.character(unlist(text)), collapse = " ")
  if (estrep_quotes(text, waiting)) return(ESTREP_WITHHELD)
  paste(estrep_free(scan, part, text), collapse = " ")
}

estrep_condition <- function(part) {
  paste(as.character(unlist(part$var)), EST_OP_WORDS[[as.character(unlist(part$op))]],
        paste(as.character(unlist(part$value)), collapse = ", "))
}

estrep_request <- function(scan, request, row, data) {
  variable <- row$variable[1]
  what <- if (row$stat[1] == "mean") {
    paste("Mean of", variable)
  } else {
    paste("Share of cases with", estrep_condition(c(list(var = variable), est_event(data, request))))
  }
  domain <- if (length(request$domain)) {
    paste(", among cases with",
          paste(purrr::map_chr(request$domain, estrep_condition), collapse = " and "))
  }
  by <- if (length(request$by)) paste(", by", paste(unlist(request$by), collapse = " and "))
  estrep_free(scan, "request conditions", paste0(what, domain, by, "."))
}

estrep_estimate_rows <- function(rows, printed, digits) {
  cells <- purrr::map(c("estimate", "moe", "ci_low", "ci_high", "se"),
                      function(f) estrep_format(rows, f, digits))
  domain_overall <- !rows$group %in% EST_OVERALL
  purrr::map(seq_len(nrow(rows)), function(i) {
    if (!printed[i]) {
      why <- if (rows$status[i] == "review") {
        paste0("Held back until the analyst has reviewed it: ", rows$note[i])
      } else {
        paste0("Held back: ", rows$note[i])
      }
      return(htmltools::tags$tr(
        htmltools::tags$td(style = ESTREP_TD_STYLE, rows$group[i]),
        htmltools::tags$td(style = ESTREP_TD_STYLE, colspan = "6", why)))
    }
    list(rows$group[i], cells[[1]][i], cells[[2]][i],
         paste(cells[[3]][i], "to", cells[[4]][i]), cells[[5]][i],
         estrep_count(rows$n[i], small_hidden = domain_overall[i] || rows$domain[i]),
         estrep_count(rows$n_missing[i], zero = TRUE))
  })
}

# One PNG of the printed rows, as a data URI.
estrep_png <- function(plot_data, x_label, height) {
  chart <- ggplot2::ggplot(plot_data, ggplot2::aes(x = estimate, y = group)) +
    ggplot2::geom_pointrange(ggplot2::aes(xmin = low, xmax = high), linewidth = 0.9,
                             size = 0.7, colour = "#1f5a8a") +
    ggplot2::geom_text(ggplot2::aes(label = text), vjust = -1, size = 4.2, colour = "#111111") +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = 0.08)) +
    ggplot2::scale_y_discrete(expand = ggplot2::expansion(add = 0.7)) +
    ggplot2::labs(x = x_label, y = NULL) +
    ggplot2::theme_minimal(base_size = 13) +
    ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA),
                   axis.text = ggplot2::element_text(colour = "#111111"),
                   panel.grid.major.y = ggplot2::element_blank())
  path <- tempfile(fileext = ".png")
  on.exit(unlink(path))
  ggplot2::ggsave(path, chart, width = 7, height = height, dpi = 130, bg = "white")
  paste0("data:image/png;base64,", base64enc::base64encode(path))
}

# What is drawn: positions from the unrounded numbers, labels as the table prints them.
estrep_chart_data <- function(drawn, digits) {
  percent <- drawn$stat[1] == "proportion"
  scale <- if (percent) 100 else 1
  groups <- stringr::str_wrap(drawn$group, 28)
  printed_text <- paste0(estrep_format(drawn, "estimate", digits), if (percent) "%" else "")
  tibble::tibble(group = factor(groups, levels = rev(unique(groups))),
                 estimate = drawn$estimate * scale, low = drawn$ci_low * scale,
                 high = drawn$ci_high * scale, text = printed_text)
}

estrep_chart <- function(rows, printed, digits, label) {
  left_out <- rows[!printed, ]
  absent <- if (nrow(left_out)) {
    paste0(" Not drawn, because held back: ",
           paste0(left_out$group, " (", left_out$note, ")", collapse = "; "), ".")
  }
  drawn <- rows[printed, ]
  if (!nrow(drawn)) {
    return(estrep_p(paste0("No chart: every row is held back.", absent)))
  }
  percent <- rows$stat[1] == "proportion"
  data <- estrep_chart_data(drawn, digits)
  low <- estrep_format(drawn, "ci_low", digits)
  high <- estrep_format(drawn, "ci_high", digits)
  unit <- if (percent) "%" else ""
  alt <- paste0("Chart of estimates with 95% intervals for ", label, ". ",
                paste0(drawn$group, ": ", data$text, ", interval ", low, unit, " to ", high,
                       unit, collapse = "; "), ".")
  htmltools::tags$figure(
    style = "margin:0 0 1.2rem 0;",
    htmltools::tags$img(src = estrep_png(data, if (percent) "Percent" else paste("Mean of", rows$variable[1]),
                                         1 + 0.6 * nrow(drawn)),
                        alt = alt, style = "max-width:100%; height:auto; background:#fff;"),
    htmltools::tags$figcaption(style = "font-size:13px;",
                               paste0("Points are estimates, lines are 95% intervals.", absent)))
}

estrep_results <- function(scan, ctx, estimates) {
  requests <- ctx[["requests"]]
  ids <- purrr::map_chr(requests, function(r) as.character(unlist(r$id)))
  blocks <- purrr::map(unique(estimates$request_id), function(id) {
    rows <- estimates[estimates$request_id == id, ]
    at <- match(id, ids)
    if (is.na(at)) estrep_stop("An estimate belongs to no request of this run.")
    request <- requests[[at]]
    rows$domain <- length(request$domain) > 0
    rows$note[is.na(rows$note)] <- ""
    estrep_free(scan, "group names", rows$group)
    label <- estrep_free(scan, "request labels", rows$label[1])
    percent <- rows$stat[1] == "proportion"
    digits <- if (percent) 1L else estrep_decimals(rows$se, rows$estimate)
    # Rounding noise is printed as the zero it is.
    flat <- estrep_flat(rows$se, rows$estimate)
    rows$se[flat] <- 0
    if (!percent) rows$moe[flat] <- 0
    printed <- estrep_printed(rows, ctx)
    caution <- rules_caution_line(rows[printed, ])
    header <- c("Group", if (percent) "Estimate (%)" else "Estimate",
                if (percent) "Margin of error (points)" else "Margin of error",
                if (percent) "95% interval (%)" else "95% interval",
                if (percent) "Standard error (points)" else "Standard error",
                "Unweighted n", "Missing")
    notes <- purrr::map_chr(which(printed & nzchar(rows$note)), function(i) {
      paste0(rows$group[i], ": ", rows$note[i])
    })
    if (percent) {
      notes <- c(notes, purrr::map_chr(which(printed & flat), function(i) {
        paste0(rows$group[i], ": ", ESTREP_FLAT_SHARE)
      }))
    }
    htmltools::tagList(
      htmltools::tags$h3(label),
      estrep_p(estrep_request(scan, request, rows, ctx[["data"]])),
      if (!is.null(caution)) estrep_p(style = "font-weight:700;", caution),
      estrep_table(header, estrep_estimate_rows(rows, printed, digits)),
      estrep_p(style = "font-size:13px;", if (percent) {
        paste("Percentages have one decimal. The margin of error of a percentage is the larger",
              "distance to the interval, which need not be the same on both sides (Korn and",
              "Graubard's interval).")
      } else {
        paste0("Means have ", digits, if (digits == 1L) " decimal" else " decimals",
               ". The margin of error is a t value times the standard error.")
      }),
      estrep_list(notes),
      estrep_chart(rows, printed, digits, label))
  })
  htmltools::tagList(estrep_p(ESTREP_INTERVAL), blocks)
}

# --- the interpretation -------------------------------------------------------

# Every number R has that a text may state, as one string.
estrep_evidence <- function(ctx, estimates) {
  rows <- estimates[estrep_printed(estimates, ctx), ]
  numbers <- function(x) sprintf("%.10f", x[is.finite(x)])
  computed <- unlist(purrr::map(c("estimate", "se", "ci_low", "ci_high", "moe", "df"), function(f) {
    numbers(as.numeric(rows[[f]]))
  }))
  counts <- as.character(c(
    purrr::map_chr(rows$n, estrep_count, small_hidden = FALSE)[!rows$n < 10],
    rows$n_missing[rows$n_missing >= 10 | rows$n_missing == 0]))
  design <- unlist(design_counts(ctx[["data"]], ctx[["decl"]])[c(DECL_COUNTS, "df")])
  design <- design[is.finite(design) & design >= 10]
  conditions <- unlist(purrr::map(ctx[["requests"]], function(r) {
    c(unlist(r$event$value), unlist(purrr::map(r$domain, "value")))
  }))
  paste(c("95", computed, counts, design, conditions), collapse = " ")
}

estrep_interpretation <- function(scan, ctx, estimates) {
  text <- paste(as.character(unlist(ctx[["interpretation"]])), collapse = "\n")
  if (!nzchar(trimws(text))) return(NULL)
  # Column names such as api00 are not numbers, and 6,194 is one number.
  checked <- purrr::reduce(names(ctx[["data"]]), function(out, name) {
    gsub(name, " ", out, fixed = TRUE)
  }, .init = text)
  checked <- gsub("(?<=[0-9]),(?=[0-9]{3})", "", checked, perl = TRUE)
  body <- if (length(unknown_numbers(checked, estrep_evidence(ctx, estimates)))) {
    ESTREP_DROPPED
  } else {
    estrep_free(scan, "interpretation", text)
  }
  list(title = "Interpretation", body = estrep_p(body))
}

# --- the design ---------------------------------------------------------------

estrep_who <- function(decl, name) {
  cited <- decl$evidence[[name]]
  if ("user" %in% cited) return("given by the analyst")
  if (!length(cited)) return("no source recorded")
  paste("proposed by the postdoc, citing report chunk", paste(cited, collapse = ", "))
}

estrep_cleared <- function(scan, decl, checks, waiting) {
  cleared <- unique(checks$check[checks$action == "CLEARED"])
  one <- function(check, name, question) {
    if (!check %in% cleared) return(NULL)
    answer <- decl$answers[[name]]
    if (name != "all_taken") answer <- estrep_model(scan, "recorded reasons", answer, waiting)
    paste0(check, ", ", question, ": ", answer, " (", estrep_who(decl, name), ").")
  }
  c(one("F4", "all_taken", "was everyone in each selected cluster taken"),
    one("A1", "weight_only_reason", "why only a weight is declared"),
    one("C1", "count_difference_reason", "why the counts differ from the document"))
}

estrep_counts <- function(data, decl) {
  have <- design_counts(data, decl)
  words <- c(n_cases = "Cases", n_strata = "Strata", n_clusters = "First-stage clusters")
  purrr::map_chr(DECL_COUNTS, function(name) {
    said <- decl$documented[[name]]
    paste0(words[[name]], ": ", if (name %in% decl$dropped) {
      "a count was proposed but could not be found in the cited text, so it was not compared."
    } else if (is.null(said) || is.na(said)) {
      "not given in the document, so not compared."
    } else {
      sprintf("compared; the document gives %.0f, the declared design %.0f (%s).", said,
              as.numeric(have[[name]]), estrep_who(decl, name))
    })
  })
}

estrep_chunk_lines <- function(ids, chunks) {
  purrr::map_chr(ids, function(id) {
    at <- match(id, chunks$chunk_id)
    if (is.na(at)) return(id)
    page <- chunks$page[at]
    paste0(id, ": ", chunks$heading[at], if (length(page) && !is.na(page)) paste0(", page ", page))
  })
}

# References only: a passage's ref, kind and pages, never its title, heading, text or id.
estrep_references <- function(ids, passages) {
  at <- match(ids, passages$passage_id)
  unique(c(if (any(!is.na(at))) library_line(passages[at[!is.na(at)], ]),
           if (anyNA(at)) "A library passage of an earlier run"))
}

estrep_design <- function(scan, ctx, verdicts, waiting) {
  decl <- ctx[["decl"]]
  checks <- ctx[["checks"]]
  if (is.null(checks)) checks <- design_checks(ctx[["data"]], decl)
  said <- function(x, none) if (length(x)) paste(x, collapse = ", then ") else none
  rows <- list(
    list("Sample", if (decl$sampling == "probability") "Drawn at random" else decl$sampling),
    list("Strata", said(decl$strata, "none declared")),
    list("Clusters, by stage", said(decl$cluster, "none declared")),
    list("Cluster codes restart inside strata", if (decl$nest) "yes" else "no"),
    list("Weight", paste0(said(decl$weight, "none"), " (sums to: ",
                          gsub("_", " ", decl$weight_sums_to), ")")),
    list("Finite population correction", said(decl$fpc, "none")),
    list("Variance method", if (decl$variance_method == "taylor_fpc") {
      "Taylor linearisation with a finite population correction"
    } else {
      "Taylor linearisation, first-stage units treated as drawn with replacement"
    }))
  chunk_ids <- unique(c(decl$report_chunks,
                        setdiff(as.character(unlist(decl$evidence)), "user")))
  chunks <- ctx[["chunks"]]
  if (is.null(chunks)) chunks <- tibble::tibble(chunk_id = character(), heading = character(),
                                                page = integer())
  cited <- unique(unlist(purrr::map(verdicts, "cited")))
  passages <- ctx[["passages"]]
  if (is.null(passages)) passages <- tibble::tibble(passage_id = character())
  passage_ids <- unique(c(decl$passages, intersect(cited, passages$passage_id)))
  reasons <- if (length(decl$reasons)) {
    purrr::map_chr(decl$reasons, function(r) estrep_model(scan, "design reasons", r, waiting))
  }
  warned <- checks$chat[checks$action == "WARN"]
  htmltools::tagList(
    estrep_table(c("Part", "Declared"), rows),
    htmltools::tags$h3("Reasons"),
    if (length(reasons)) estrep_list(reasons) else estrep_p("No reason was recorded."),
    htmltools::tags$h3("Answers that cleared a check"),
    if (length(cleared <- estrep_cleared(scan, decl, checks, waiting))) estrep_list(cleared) else {
      estrep_p("No check needed an answer.")
    },
    htmltools::tags$h3("Counts in the document"),
    estrep_list(estrep_counts(ctx[["data"]], decl)),
    if (length(warned)) htmltools::tagList(htmltools::tags$h3("Warnings from the checks"),
                                           estrep_list(warned)),
    htmltools::tags$h3("Technical report chunks relied on"),
    if (length(chunk_ids)) estrep_list(estrep_chunk_lines(chunk_ids, chunks)) else estrep_p("None."),
    htmltools::tags$h3("Library references used"),
    if (length(passage_ids)) estrep_list(estrep_references(passage_ids, passages)) else {
      estrep_p("None.")
    })
}

estrep_second_line <- function(scan, decl, waiting) {
  if (length(decl$strata) || length(decl$cluster)) return(NULL)
  cited <- setdiff(as.character(decl$evidence$no_design_documented), "user")
  if (identical(decl$answers$no_design_documented, "yes") && length(cited)) {
    return(estrep_p(htmltools::tags$strong(paste0(
      "The document describes a sample with no strata or clusters (report chunk ",
      paste(cited, collapse = ", "), ")."))))
  }
  reason <- decl$answers$weight_only_reason
  estrep_p(
    htmltools::tags$strong(ESTREP_ASSUMED),
    if (length(reason)) {
      paste0(" Recorded reason: ", estrep_model(scan, "recorded reasons", reason, waiting), " (",
             estrep_who(decl, "weight_only_reason"), ")")
    } else {
      " No reason was recorded."
    })
}

# --- published figures --------------------------------------------------------

estrep_ours <- function(value, status, printed) {
  if (!status %in% "shown" || !is.finite(value)) return("not shown")
  estrep_num(value, match_parse(printed)$decimals + 1L)
}

estrep_match_row <- function(scan, row) {
  name <- estrep_free(scan, "figure labels", row$label)
  source <- estrep_free(scan, "figure sources",
                        paste0(row$source, if (nzchar(row$page)) paste0(", page ", row$page)))
  percent <- if (row$unit == "percent") " (percent)" else ""
  published <- estrep_free(scan, "published figures", paste0(
    row$published_estimate,
    if (nzchar(row$published_se)) paste0("; SE ", row$published_se) else "; no SE"))
  compared <- !row$estimate_result %in% "refused"
  ours <- if (!compared) "not compared" else {
    paste0(estrep_ours(row$our_estimate, row$our_status, row$published_estimate),
           if (nzchar(row$published_se) && row$our_status %in% "shown") {
             paste0("; SE ", estrep_ours(row$our_se, row$our_status, row$published_se))
           })
  }
  also <- purrr::imap_chr(MATCH_FEATURES, function(feature, column) {
    if (is.na(row[[column]])) "" else paste0("With ", feature, ", SE also reproduced: ", row[[column]])
  })
  notes <- c(if (nzchar(row$refused)) paste("Not compared:", row$refused),
             if (row$withdrawn) paste("Withdrawn:", row$reason),
             also[nzchar(also)])
  list(name, source, paste0(published, percent),
       paste0("estimate ", row$estimate_result, "; SE ", row$se_result), ours,
       paste(notes, collapse = ". "))
}

estrep_attempt <- function(scan, attempt, i) {
  typed <- attempt$figures
  results <- attempt$results
  rows <- purrr::map(seq_len(NROW(results)), function(j) {
    r <- results[j, ]
    at <- match(r$figure_id, typed$figure_id)
    figure <- typed[at, ]
    list(estrep_free(scan, "figure ids", r$figure_id),
         estrep_free(scan, "figure sources", paste0(figure$source, ", page ", figure$page)),
         estrep_free(scan, "published figures", paste0(
           figure$published_estimate,
           if (nzchar(figure$published_se)) paste0("; SE ", figure$published_se))),
         paste0("estimate ", r$estimate_result, "; SE ", r$se_result,
                if (nzchar(r$refused)) paste0("; ", r$refused)),
         if (is.finite(r$our_estimate)) {
           paste0(estrep_num(r$our_estimate, match_parse(figure$published_estimate)$decimals + 1L),
                  if (is.finite(r$our_se) && nzchar(figure$published_se)) {
                    paste0("; SE ", estrep_num(r$our_se,
                                               match_parse(figure$published_se)$decimals + 1L))
                  })
         } else {
           "not shown"
         })
  })
  htmltools::tagList(
    htmltools::tags$h3(paste0("Failed attempt ", i)),
    estrep_p(paste0("At ", attempt$time, ", with design ", attempt$design_id, ".")),
    estrep_table(c("Figure", "Source", "Published", "Result", "Ours"), rows))
}

estrep_published <- function(scan, ctx) {
  decl <- ctx[["decl"]]
  match <- ctx[["match"]]
  attempts <- purrr::compact(as.list(ctx[["attempts"]]))
  compared_se <- !is.null(match) &&
    any(match$se_result %in% c("reproduced", "not reproduced"))
  reproduced_se <- !is.null(match) &&
    any(match$se_result %in% "reproduced" & !match$withdrawn)
  unfindable <- is.na(decl$documented$n_clusters %||% NA) && !compared_se
  sentence <- if (is.null(match)) {
    "No comparison with published figures was run."
  } else {
    estrep_free(scan, "figure results", match_sentence(match, attempts))
  }
  table <- if (!is.null(match) && nrow(match)) {
    estrep_table(c("Figure", "Source", "Published", "Result", "Ours", "Notes"),
                 purrr::map(seq_len(nrow(match)), function(i) {
                   estrep_match_row(scan, as.list(match[i, ]))
                 }))
  }
  htmltools::tagList(
    estrep_p(sentence),
    if (unfindable) estrep_p(htmltools::tags$strong(ESTREP_NO_DETECTION)),
    table,
    purrr::imap(unname(attempts), function(a, i) estrep_attempt(scan, a, i)),
    if (reproduced_se) estrep_p(ESTREP_MATCH_LIMIT))
}

# --- the faculty --------------------------------------------------------------

# The verdicts as one list, each with its stage.
estrep_verdicts <- function(verdicts) {
  if (!length(verdicts)) return(list())
  if (!is.null(verdicts$decision)) return(list(verdicts))
  stages <- names(verdicts) %||% rep("", length(verdicts))
  out <- purrr::map2(unname(verdicts), stages, function(v, stage) {
    if (!is.null(v) && is.null(v$decision)) return(estrep_verdicts(v))
    if (is.null(v)) return(list())
    v$stage <- v$stage %||% stage
    list(v)
  })
  unlist(out, recursive = FALSE)
}

# The id of the figure set the run holds now, as role_faculty() stamps it.
estrep_match_id <- function(ctx) {
  if (!is.null(ctx[["match"]])) return(attr(ctx[["match"]], "match_id"))
  match_id(ctx[["figures"]], ctx[["figures_choice"]] %||% "did_not_look")
}

# TRUE when both stages have an approval of this design and this file, and the results approval
# is of these requests and figures.
estrep_reviewed <- function(ctx, verdicts) {
  all(purrr::map_lgl(ROLE_STAGES, function(stage) {
    of_stage <- purrr::keep(verdicts, function(v) identical(v$stage, stage))
    if (!length(of_stage)) return(FALSE)
    v <- of_stage[[length(of_stage)]]
    identical(v$decision, "approve") && identical(v$design_id, ctx[["decl"]]$design_id) &&
      identical(v$data_id, data_id(ctx[["data"]])) &&
      (stage != "results" || (identical(v$request_hash, request_hash(ctx[["requests"]])) &&
                                identical(v$match_id, estrep_match_id(ctx))))
  }))
}

estrep_settled <- function(verdicts, i) {
  v <- verdicts[[i]]
  if (identical(v$decision, "approve")) {
    return("noted by the reviewer in approving; no further change was asked")
  }
  later <- purrr::keep(verdicts[-seq_len(i)], function(x) {
    identical(x$stage, v$stage) && identical(x$decision, "approve")
  })
  if (!length(later)) return("not settled")
  if (identical(later[[1]]$design_id, v$design_id)) {
    "a later review approved the same design"
  } else {
    "the design was changed and a later review approved it"
  }
}

estrep_faculty <- function(scan, verdicts, waiting) {
  if (!length(verdicts)) return(estrep_p("No faculty review was run."))
  blocks <- purrr::map(seq_along(verdicts), function(i) {
    v <- verdicts[[i]]
    issues <- if (NROW(v$issues)) tibble::as_tibble(v$issues)
    said <- function(part, x) {
      if (!length(x) || !nzchar(x[1])) return("nothing was said")
      estrep_model(scan, part, x, waiting)
    }
    htmltools::tagList(
      htmltools::tags$h3(paste0("Review of the ", v$stage, ": ", gsub("_", " ", v$decision))),
      estrep_p(paste0("Reviewer model: ", v$reviewer %||% "not recorded", ". At ",
                      v$at %||% "a time not recorded", ". Design ", v$design_id %||% "not recorded", ".")),
      if (length(v$note)) estrep_p(said("faculty review", v$note)),
      estrep_p(htmltools::tags$strong("On bias: "), said("faculty review", v$bias)),
      estrep_p(htmltools::tags$strong("On variance: "), said("faculty review", v$variance)),
      if (NROW(issues)) {
        settled <- if ("settled" %in% names(issues)) {
          purrr::map_chr(issues$settled, function(s) estrep_model(scan, "faculty review", s, waiting))
        } else {
          rep(estrep_settled(verdicts, i), nrow(issues))
        }
        estrep_table(c("Field", "Problem", "Affects", "How it was settled"),
                     purrr::map(seq_len(nrow(issues)), function(j) {
                       list(said("faculty review", issues$field[j]),
                            said("faculty review", issues$problem[j]),
                            issues$consequence[j], settled[j])
                     }))
      } else {
        estrep_p("No issue was raised.")
      })
  })
  htmltools::tagList(blocks)
}

# --- how this was made, the log and the limits ---------------------------------

estrep_made <- function(ctx, estimates) {
  store <- ctx[["store_version"]]
  if (is.null(store) && !is.null(ctx[["store"]])) store <- store_version(ctx[["store"]])
  versions <- purrr::map_chr(ESTREP_PACKAGES, function(p) {
    paste(p, tryCatch(as.character(utils::packageVersion(p)), error = function(e) "not installed"))
  })
  match_made <- attr(ctx[["match"]], "match_id")
  estrep_table(c("Item", "Value"), list(
    list("Design id", ctx[["decl"]]$design_id),
    list("Data id", data_id(ctx[["data"]])),
    list("Request set", request_hash(ctx[["requests"]])),
    list("Figures compared", match_made %||% "none"),
    list("Script", paste(unique(estimates$script), collapse = ", ")),
    list("Version", paste(unique(estimates$version), collapse = ", ")),
    list("Report rules", REPORT_RULES$name),
    list("Package versions", paste(versions, collapse = ", ")),
    list("R version", R.version.string),
    list("Store version", store %||% "no library was used"),
    list("Made", format(Sys.time(), "%Y-%m-%d %H:%M:%S %z"))))
}

# The decision log without refused values, which may be anything the file holds.
estrep_log <- function(scan, log) {
  kept <- purrr::discard(as.list(log), function(e) startsWith(as.character(e$event %||% ""), "refused"))
  purrr::map(kept, function(e) {
    text <- function(name) paste(estrep_free(scan, "decision log", e[[name]] %||% ""), collapse = " ")
    list(time = text("time"), label = text("label"), value = text("value"), by = text("by"),
         gated = isTRUE(e$gated), event = text("event"), after_results = isTRUE(e$after_results))
  })
}

estrep_limits <- function(scan, estimates) {
  asked <- estimates$n + estimates$n_missing
  many <- is.finite(asked) & asked > 0 & estimates$n_missing / asked > 0.05 &
    estimates$status != "held"
  named <- unique(estrep_free(scan, "request labels", estimates$label[many]))
  estrep_list(purrr::compact(list(
    paste("The estimates describe people who answered the item. The weights were not adjusted for",
          "people who skipped it."),
    if (length(named)) paste0("More than 5% of the cases have no answer for: ",
                              paste(named, collapse = "; "), "."),
    paste("A reviewer's approval does not prove the design. Where the document gives no counts and",
          "no figure is published, a variable left out of the design cannot be found."),
    paste("No difference between groups was tested. Two intervals that overlap, or do not, are not",
          "a test."),
    "The tool does not know which values were imputed.",
    paste("Counts below 10 are not printed, but one may be worked out by subtraction from the other",
          "counts. No other disclosure protection was applied."),
    "The library references were found by search; that they support each choice was not checked.")))
}

# --- the report ---------------------------------------------------------------

estrep_check_inputs <- function(ctx) {
  decl <- ctx[["decl"]]
  estimates <- ctx[["estimates"]]
  if (is.null(ctx[["data"]]) || is.null(decl) || !length(ctx[["requests"]])) {
    estrep_stop("The run has no data, design or requests.")
  }
  if (!is.data.frame(estimates) || !nrow(estimates)) estrep_stop("There are no estimates.")
  now <- data_id(ctx[["data"]])
  if (!all(estimates$design_id == decl$design_id) || !all(estimates$data_id == now) ||
      !identical(ctx[["data_id"]] %||% now, now)) {
    estrep_stop("The estimates were not made from this data file and design.")
  }
  if (!all(estimates$status %in% c("shown", "review", "held"))) {
    estrep_stop("The estimates have not been through the report rules.")
  }
  match <- ctx[["match"]]
  if (is.null(match)) return(invisible(TRUE))
  if (!identical(attr(match, "design_id"), decl$design_id) ||
      !identical(attr(match, "data_id"), now)) {
    estrep_stop("The comparison with published figures was not made with this data file and design.")
  }
  if (!is.null(ctx[["figures"]]) &&
      !identical(attr(match, "match_id"),
                 match_id(ctx[["figures"]], ctx[["figures_choice"]] %||% attr(match, "choice")))) {
    estrep_stop("The comparison with published figures was not made with the figures now entered.")
  }
  if (identical(attr(match, "status"), "failed")) {
    estrep_stop("A published figure is not reproduced, so there is nothing to report.")
  }
}

estimator_report <- function(ctx, file) {
  estrep_check_inputs(ctx)
  scan <- new.env(parent = emptyenv())
  scan$texts <- character()
  decl <- ctx[["decl"]]
  estimates <- ctx[["estimates"]]
  verdicts <- estrep_verdicts(ctx[["verdicts"]])
  waiting <- estrep_waiting(estimates, ctx)
  title <- ctx[["survey_title"]] %||% "Survey estimates"
  title <- paste(estrep_free(scan, "survey title", title), collapse = " ")

  sections <- purrr::compact(list(
    list(title = ESTREP_STATUS, body = htmltools::tagList(
      estrep_second_line(scan, decl, waiting),
      if (!estrep_reviewed(ctx, verdicts)) estrep_p(htmltools::tags$strong(ESTREP_NOT_REVIEWED)))),
    list(title = "Results", body = estrep_results(scan, ctx, estimates)),
    estrep_interpretation(scan, ctx, estimates),
    list(title = "How the design was decided",
         body = estrep_design(scan, ctx, verdicts, waiting)),
    list(title = "Published figures", body = estrep_published(scan, ctx)),
    list(title = "Faculty review", body = estrep_faculty(scan, verdicts, waiting)),
    list(title = "How this was made", body = estrep_made(ctx, estimates))))
  log <- estrep_log(scan, ctx[["log"]])
  limits <- estrep_limits(scan, estimates)

  # Nothing is written before every text has been scanned.
  estrep_scan(scan, ctx)
  report_html(file, title, sections, log, limits)
  invisible(file)
}

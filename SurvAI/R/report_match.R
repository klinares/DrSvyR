# report_match.R: whether an uploaded technical report describes the file it was uploaded with,
# found by R alone, with no model: the year in the file's name, a column that holds one answer for
# every case (a country, a wave) and the number of cases, each against how often the report speaks of
# it. The lines go to the chat and to a model. They hold column names, counts, a year from the file's
# name and words of the report; never an answer held by the file.
# Function definitions and constants only.

REPMATCH_RATIO <- 3L        # the report speaks of something else at least this many times as often
REPMATCH_MIN <- 3L          # and at least this many times
REPMATCH_LABEL_CHARS <- 4L  # a shorter answer label (No, Yes, 1) is found in any text
REPMATCH_MAX_LABELS <- 400L
REPMATCH_MAX_LINES <- 3L    # columns named, at most
REPMATCH_DESIGN <- "weight|ponder|sampl|muestr|strat|cluster|conglom|margin of error|margen de error"
REPMATCH_NONPROB <- "non[- ]?probab|opt[- ]in panel|quota sampl"

# How often the text uses a word or phrase, as a whole word.
repmatch_count <- function(text, word) {
  sum(stringr::str_count(text, paste0("(?<![[:alnum:]])", stringr::str_escape(tolower(word)), "(?![[:alnum:]])")))
}

repmatch_times <- function(n) if (n == 1L) "once" else paste(n, "times")

# The years in the file's name, and the year the report speaks of most.
repmatch_year <- function(text, name) {
  year <- "(?<![0-9])(19|20)[0-9]{2}(?![0-9])"
  named <- unique(unlist(stringr::str_extract_all(name, year)))
  said <- sort(table(unlist(stringr::str_extract_all(text, year))), decreasing = TRUE)
  if (!length(named) || !length(said) || names(said)[1] %in% named) return(NULL)
  ours <- max(c(0L, said[named]), na.rm = TRUE)
  if (said[[1]] < REPMATCH_MIN || said[[1]] < REPMATCH_RATIO * max(ours, 1L)) return(NULL)
  paste0("The file's name says ", paste(named, collapse = ", "), ", which the report mentions ",
         if (ours == 0L) "nowhere" else repmatch_times(ours), "; it speaks of ", names(said)[1], " ", repmatch_times(said[[1]]), ".")
}

# A column with one answer for every case says what the file is (one country, one wave). When the
# report speaks far more of another of that column's answers, it is likely about another file.
repmatch_constant <- function(data, text) {
  lines <- purrr::imap(data, function(x, column) {
    labels <- attr(x, "labels", exact = TRUE)
    value <- unique(unclass(x))
    if (length(value) != 1L || is.na(value) || length(labels) < 2L || length(labels) > REPMATCH_MAX_LABELS) return(NULL)
    words <- names(labels)[nchar(names(labels)) >= REPMATCH_LABEL_CHARS]
    ours <- names(labels)[match(value, labels)]
    if (is.na(ours) || !ours %in% words) return(NULL)
    counts <- purrr::map_int(stats::setNames(words, words), function(word) repmatch_count(text, word))
    other <- counts[names(counts) != ours]
    if (!length(other)) return(NULL)
    top <- other[which.max(other)]
    if (top < REPMATCH_MIN || top < REPMATCH_RATIO * max(counts[[ours]], 1L)) return(NULL)
    paste0("The column ", column, " holds one answer for every case, which the report mentions ",
           if (counts[[ours]] == 0L) "nowhere" else repmatch_times(counts[[ours]]), "; it speaks of another of that column's answers, ",
           names(top), ", ", repmatch_times(top[[1]]), ".")
  })
  utils::head(unlist(purrr::compact(lines)), REPMATCH_MAX_LINES)
}

# The number of cases, written with or without a separator of thousands.
repmatch_cases <- function(data, text) {
  digits <- as.character(nrow(data))
  if (nchar(digits) < 3L) return(NULL)
  cut <- nchar(digits) - 3L
  written <- if (cut > 0L) paste0(substr(digits, 1L, cut), "[,. \u00a0]?", substr(digits, cut + 1L, nchar(digits))) else digits
  if (any(stringr::str_detect(text, paste0("(?<![0-9])", written, "(?![0-9])")))) return(NULL)
  paste0("The report nowhere gives ", format(nrow(data), big.mark = ","), ", the number of cases in the file.")
}

repmatch_nonprob <- function(data, chunks, text) {
  hit <- stringr::str_detect(text, REPMATCH_NONPROB)
  if (!any(hit)) return(NULL)
  found <- design_find(data)
  if (!length(found$strata) && !length(found$cluster)) return(NULL)
  pages <- unique(stats::na.omit(chunks$page[hit]))
  paste0("The report speaks of a sample that is not a probability sample",
         if (length(pages)) paste0(" (page ", paste(utils::head(pages, 3L), collapse = ", "), ")"),
         "; the file has stratum or cluster columns.")
}

# The lines, none when nothing is off or there is no report. `chunks` is doc_read()'s table.
report_against_file <- function(data, chunks, name = "") {
  if (is.null(chunks) || !NROW(chunks) || is.null(data)) return(character())
  text <- tolower(as.character(chunks$text))
  # A questionnaire or a codebook uploaded as the report: no word of how the sample was drawn.
  if (sum(stringr::str_count(text, REPMATCH_DESIGN)) < REPMATCH_MIN) {
    return(paste("This document says almost nothing of the sample: no word of weights, strata, clusters or sampling.",
                 "It may be a questionnaire or a codebook and not the technical report; the design cannot be checked against it."))
  }
  # A report of the right survey may still not give the file's number of cases (a file of one group,
  # a later release): that alone is said plainly, and not as a doubt about the survey.
  other <- c(repmatch_year(text, as.character(name %||% "")), repmatch_constant(data, text), repmatch_nonprob(data, chunks, text))
  cases <- repmatch_cases(data, text)
  if (!length(other)) return(as.character(cases))
  c("The report may describe another survey than this file. Check that it is the right one:", paste("-", c(other, cases)))
}

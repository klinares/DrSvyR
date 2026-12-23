# store_read.R: the estimator's one way into the knowledge store. Keyword search over an export of the
# store (R/memory.R and R/retrieve.R, copied from SurvAI_Expert byte for byte): no embedding, no
# re-ranking, no key, no database, no network. Every search can be logged as one JSON line that holds
# ids and scores and never passage text.
# A later export may add files, tables' columns and tags; only what memory.R reads is required.
# THE LIMITS. The logged question has data values removed only as far as gate_text() can without the
# data (runs of 7 or more digits). A store is read once per R process: a rebuilt export is picked up
# after a restart.

STORE_CACHE <- new.env(parent = emptyenv())
STORE_LOG_FILE <- "retrieval.jsonl"
STORE_EXPORT_IN_APP <- "data/store"
STORE_EXPORT_BESIDE <- "../SurvAI_Expert/data/store/mem/full"

# Sources a user is not shown the text of: the textbook and the two books.
STORE_BOOK_PREFIXES <- c("practools/practical_tools_textbook", "sampling/", "tidysurvey/")
STORE_BOOK_TYPES <- c("book", "textbook")

STORE_FACT_VALUES <- list(
  weights = c("yes", "no", "unknown"),
  strata = c("yes", "no", "unknown"),
  cluster = c("yes", "no", "unknown"),
  replicates = c("yes", "no", "unknown"),
  fpc = c("yes", "no", "unknown"),
  mode = c("face_to_face", "telephone", "web", "mail", "mixed", "unknown"),
  sample_type = c("probability", "nonprobability", "unknown"))

# The extra query each known fact adds. A fact with no phrase adds nothing.
STORE_FACT_PHRASES <- list(
  weights = c(yes = "survey sampling weights in estimation"),
  strata = c(yes = "stratified sample design variance estimation"),
  cluster = c(yes = "cluster sample primary sampling units ultimate cluster variance"),
  replicates = c(yes = "replicate weights jackknife bootstrap balanced repeated replication"),
  fpc = c(yes = "finite population correction"),
  mode = c(face_to_face = "area probability sample face-to-face household survey",
           telephone = "telephone survey weighting",
           web = "web survey weighting",
           mail = "mail survey weighting",
           mixed = "mixed mode survey"),
  sample_type = c(nonprobability = "nonprobability sample inference",
                  probability = "probability sample design-based inference"))

store_dir <- function() {
  env <- Sys.getenv("EST_STORE_DIR")
  if (nzchar(env)) return(env)
  if (dir.exists(STORE_EXPORT_IN_APP)) STORE_EXPORT_IN_APP else STORE_EXPORT_BESIDE
}

store_open <- function(dir = store_dir()) {
  key <- normalizePath(dir, winslash = "/", mustWork = FALSE)
  if (is.null(STORE_CACHE[[key]])) assign(key, memory_store(dir), envir = STORE_CACHE)
  STORE_CACHE[[key]]
}

store_version <- function(store) {
  version <- store$meta$version
  if (length(version) == 1 && !is.na(version) && nzchar(as.character(version))) {
    return(as.character(version))
  }
  exported <- store$meta$exported
  paste("unversioned export of",
        if (is.null(exported)) "an unknown date" else format(exported, "%Y-%m-%d"))
}

store_fact_phrases <- function(design_facts) {
  facts <- purrr::compact(as.list(design_facts))
  if (!length(facts)) return(character())
  known <- !is.null(names(facts)) && all(names(facts) %in% names(STORE_FACT_VALUES))
  allowed <- known && all(purrr::imap_lgl(facts, function(value, name) {
    length(value) == 1 && value %in% STORE_FACT_VALUES[[name]]
  }))
  if (!allowed) {
    stop("design_facts holds a name or a value that is not in the fixed list.", call. = FALSE)
  }
  phrases <- purrr::imap(facts, function(value, name) {
    unname(STORE_FACT_PHRASES[[name]][names(STORE_FACT_PHRASES[[name]]) == value])
  })
  as.character(unlist(phrases, use.names = FALSE))
}

# TRUE for a passage from a book, or one that stands for a duplicate (alias) inside a book.
store_is_book <- function(store, passage_ids) {
  passages <- store$t$passages
  aliases <- store$t$passage_aliases
  docs <- store$t$docs
  purrr::map_lgl(passage_ids, function(id) {
    doc_ids <- c(passages$doc_id[passages$passage_id == id],
                 sub("#[^#]*$", "", aliases$alias_id[aliases$passage_id == id]))
    by_name <- any(purrr::map_lgl(STORE_BOOK_PREFIXES, function(p) any(startsWith(doc_ids, p))))
    by_type <- "doc_type" %in% names(docs) &&
      any(tolower(docs$doc_type[docs$id %in% doc_ids]) %in% STORE_BOOK_TYPES)
    by_name || by_type
  })
}

# The idf share of the question's terms found in the single passage that holds most of it, over the
# whole store: 0 to 1. A term no passage holds counts against it.
store_support <- function(store, question) {
  index <- store$index$passage
  terms <- query_terms(question)
  if (!length(terms)) return(0)
  at <- match(terms, index$term)
  unseen <- log(1 + (length(index$ids) + 0.5) / 0.5)
  idf <- dplyr::coalesce(index$idf[at], unseen)
  found <- which(!is.na(at))
  if (!length(found)) return(0)
  rows <- index$row[sequence(index$n[at[found]], from = index$from[at[found]])]
  per_passage <- rowsum(rep(idf[found], index$n[at[found]]), rows)
  min(1, max(per_passage) / sum(idf))
}

store_log <- function(log_dir, entry) {
  dir.create(log_dir, recursive = TRUE, showWarnings = FALSE)
  line <- jsonlite::toJSON(entry, auto_unbox = TRUE, null = "null", digits = 8)
  con <- file(file.path(log_dir, STORE_LOG_FILE), open = "ab")
  on.exit(close(con))
  writeLines(enc2utf8(as.character(line)), con, useBytes = TRUE)
}

store_search <- function(store, question, design_facts = list(), k = 6L, log_dir = NULL) {
  if (!is.character(question) || length(question) != 1 || is.na(question) ||
      !nzchar(trimws(question))) {
    stop("store_search() needs one question in words.", call. = FALSE)
  }
  phrases <- store_fact_phrases(design_facts)
  found <- search_library(store, phrases, k = c(passages = k, formulas = 0L, code = 0L),
                          question = question, tags = list(), profile = NULL, key = "",
                          mode = "keyword", rerank = FALSE)$passages
  support <- store_support(store, question)
  result <- tibble::tibble(
    passage_id = as.character(found$passage_id),
    title = as.character(found$title),
    heading_path = as.character(found$heading_path),
    pages = as.character(found$pages),
    score = as.numeric(found$score),
    support = rep(support, nrow(found)),
    show_text = !store_is_book(store, found$passage_id),
    text = as.character(found$text))
  if (!is.null(log_dir)) {
    facts <- purrr::compact(as.list(design_facts))
    store_log(log_dir, list(
      at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
      store_version = store_version(store),
      question = gate_text(question, origin = "model"),
      facts = stats::setNames(facts, as.character(names(facts))),
      ids = I(result$passage_id),
      scores = I(result$score),
      support = support))
  }
  result
}

# store_read.R: the one way into the knowledge store, for both parts of the tool: store_open() and what
# is read from the store's folder. The estimator's search is a keyword search over an export of the
# store (R/memory.R and R/retrieve.R, copied from store/ byte for byte): no embedding, no
# re-ranking, no key, no database, no network. Titles, headings and text leave through
# neutral_text(); ids are the real ones. Every search can be logged as one JSON line that holds
# ids and scores and never passage text.
# TWO FORMATS. The export that store/ builds (export_e5/full: sections, themes, doc_type) is searched by the
# store's own library_search(), copied byte for byte from ../../store/R with design_facts.R, support.R and
# search_log.R, and its map www/design_facts.csv: Connect uploads this folder only, so nothing is
# sourced from ../../store. The old export is searched as before. The app reads the copy in data/store,
# which build/copy_store.R makes, and no other folder unless EST_STORE_DIR names one; store_check()
# holds either to the same test at start.
# A later export may add files, tables' columns and tags; only what memory.R reads is required.
# THE LIMITS. The logged question has data values removed only as far as gate_text() can without the
# data (runs of 7 or more digits). A store is read once per R process: a rebuilt export is picked up
# after a restart.
# THE VECTORS are most of a store's memory. store_open() drops them when no search can use them.

STORE_CACHE <- new.env(parent = emptyenv())
STORE_LOG_FILE <- "retrieval.jsonl"
STORE_EXPORT_IN_APP <- "data/store"
STORE_FILE_LIST <- "files.csv"
STORE_VOCAB <- "vocabulary.csv"
STORE_DESIGN_MAP <- "www/design_facts.csv"
STORE_SECTION_FILES <- c("sections.rds", "passage_section.rds", "themes.rds")

# Whether the design facts widen the search: character() searches with the question alone;
# c("tags", "phrases") adds the facts' theme tags and search phrases (on the old export, which has no
# themes, only "phrases" does anything). Off, because on the 29 written test questions with a fact
# neither helped beyond chance (hit@6: question alone 0.21, tags 0.24, phrases 0.24, both 0.17; 1
# better and 4 worse with both, p = 0.375). The labels of those questions are unchecked. The facts are
# passed and logged either way.
STORE_FACT_EXPANSION <- character()

# Sources a user is not shown the text of: the textbook and the two books.
STORE_BOOK_PREFIXES <- c("practools/practical_tools_textbook", "sampling/", "tidysurvey/")
# The kind of a document in its file name, for an export without doc_type.
STORE_FILE_RX <- "^(?:private_)?SURV[0-9]+_([a-z]+)_"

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
  if (nzchar(env)) env else STORE_EXPORT_IN_APP
}

# The library's vocabulary (facet, value, definition), which ExpeRt's search plan is told.
read_vocab <- function() {
  utils::read.csv(file.path(store_dir(), STORE_VOCAB), colClasses = "character", encoding = "UTF-8")
}

# NULL when the folder holds the whole library of this version, else the first thing wrong, in a few
# words with no path. Only files.csv and meta.rds are read; the md5s are build/copy_store.R's and
# tests/test_store_copy.R's to check.
store_problem <- function(dir, version) {
  if (!dir.exists(dir)) return("the folder is missing")
  list_file <- file.path(dir, STORE_FILE_LIST)
  if (!file.exists(list_file)) return(paste(STORE_FILE_LIST, "is missing"))
  listed <- tryCatch(utils::read.csv(list_file), error = function(e) NULL)
  if (!all(c("file", "bytes") %in% names(listed))) return(paste(STORE_FILE_LIST, "cannot be read"))
  needed <- c(paste0(MEMORY_TABLES, ".rds"), "meta.rds", STORE_SECTION_FILES, "theme_alias.rds",
              STORE_VOCAB, paste0(MEMORY_VECTORS, ".f32"), paste0(MEMORY_VECTORS, "_ids.rds"))
  unlisted <- setdiff(needed, listed$file)
  if (length(unlisted)) return(paste(unlisted[1], "is not in", STORE_FILE_LIST))
  size <- file.size(file.path(dir, listed$file))
  bad <- which(is.na(size) | size != listed$bytes)
  if (length(bad)) {
    return(paste(listed$file[bad[1]], if (is.na(size[bad[1]])) "is missing" else "has the wrong size"))
  }
  meta <- tryCatch(readRDS(file.path(dir, "meta.rds")), error = function(e) NULL)
  if (!identical(as.character(meta$version), version)) return("it is another version of the library")
  NULL
}

# Stops the app's start in one sentence when the library cannot be used. No full path is printed.
store_check <- function(dir = store_dir(), version = STORE_VERSION) {
  problem <- store_problem(dir, version)
  if (!is.null(problem)) {
    stop("The library in data/store cannot be used (", problem,
         "): run build/copy_store.R from the SurvAI folder and start again.", call. = FALSE)
  }
  invisible(TRUE)
}

# Whether any search of this process can use the vectors: not a keyword search, and not without an
# embed role and the key its calls need (its own where it names one, else the key pasted in the app).
vectors_wanted <- function(profile = MODEL_PROFILE, mode = RETRIEVAL_MODE) {
  if (identical(mode, "keyword")) return(FALSE)
  m <- tryCatch(profile_model(profile, "embed"), error = function(e) NULL)
  if (is.null(m)) return(FALSE)
  is.null(m$key_env) || nzchar(profile_key(var = m$key_env))
}

# TRUE for an export with sections, themes and doc_type, which library_search() needs.
store_has_sections <- function(store) {
  "doc_type" %in% names(store$t$docs) && all(file.exists(file.path(store$dir, STORE_SECTION_FILES)))
}

# Which folder was read, in words for the run log: never a full path, which can name a person.
store_label <- function(store) {
  at <- function(path) normalizePath(path, winslash = "/", mustWork = FALSE)
  env <- Sys.getenv("EST_STORE_DIR")
  hit <- STORE_EXPORT_IN_APP[at(STORE_EXPORT_IN_APP) == at(store$dir)]
  where <- if (nzchar(env) && at(env) == at(store$dir)) {
    "the folder named in EST_STORE_DIR"
  } else if (length(hit)) {
    hit
  } else {
    paste("a folder called", basename(store$dir))
  }
  paste0(where, if (store_has_sections(store)) " (with sections)" else " (old format, no sections)")
}

# What a design declaration says about the survey, as the store's fixed list of facts. NULL, or a
# part the declaration leaves empty, is "unknown": only what is declared is claimed. The estimator
# records no mode of interview.
store_design_facts <- function(decl) {
  if (is.null(decl)) return(list())
  yes <- function(x) if (length(x)) "yes" else "unknown"
  none <- identical(decl$answers$no_design_documented, "yes")
  part <- function(x) if (length(x)) "yes" else if (none) "no" else "unknown"
  list(weights = yes(decl$weight),
       strata = part(decl$strata),
       cluster = part(decl$cluster),
       replicates = if (isTRUE(decl$replicate_weights)) "yes" else "unknown",
       fpc = yes(decl$fpc),
       mode = "unknown",
       sample_type = if (decl$sampling %in% c("probability", "nonprobability")) decl$sampling else "unknown")
}

store_open <- function(dir = store_dir()) {
  key <- normalizePath(dir, winslash = "/", mustWork = FALSE)
  if (is.null(STORE_CACHE[[key]])) {
    store <- memory_store(key)
    # A store's vectors are decided once per process, when its folder is first read. With no
    # dimensions, mem_vectors_meta() is NULL and the search goes by words.
    if (!vectors_wanted()) {
      store$vec <- NULL
      store$meta["dimensions"] <- list(NULL)
    }
    assign(key, store, envir = STORE_CACHE)
  }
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
# A library whose documents are named by short ids (D017) says what is a book in doc_type only. Without
# that column nothing can tell a book, so every passage is treated as one: its text is not shown.
store_is_book <- function(store, passage_ids) {
  passages <- store$t$passages
  aliases <- store$t$passage_aliases
  docs <- store$t$docs
  if (!"doc_type" %in% names(docs) && nrow(docs) && all(grepl("^D[0-9]{3}$", docs$id))) return(rep(TRUE, length(passage_ids)))
  purrr::map_lgl(passage_ids, function(id) {
    doc_ids <- c(passages$doc_id[passages$passage_id == id],
                 sub("[#.][^#.]*$", "", aliases$alias_id[aliases$passage_id == id]))
    by_name <- any(purrr::map_lgl(STORE_BOOK_PREFIXES, function(p) any(startsWith(doc_ids, p))))
    by_type <- "doc_type" %in% names(docs) &&
      any(tolower(docs$doc_type[docs$id %in% doc_ids]) %in% BOOK_TYPES)
    by_name || by_type
  })
}

# What a passage is, in one of the words of LIBRARY_KINDS: by doc_type, and on the old export, which
# has none, by the book test and then the file name.
store_kind <- function(store, passage_ids) {
  docs <- store$t$docs
  at <- match(sub("[#.][^#.]*$", "", passage_ids), docs$id)
  kind <- if ("doc_type" %in% names(docs)) {
    unname(LIBRARY_KINDS[docs$doc_type[at]])
  } else {
    named <- str_match(basename(as.character(docs$markdown[at])), STORE_FILE_RX)[, 2]
    dplyr::if_else(store_is_book(store, passage_ids), "Book", unname(LIBRARY_KINDS[named]))
  }
  dplyr::coalesce(kind, LIBRARY_KIND_OTHER)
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

# One row per section of the store's own search. passage_id is the best passage found in it, which is
# what the roles cite; text is the whole section. Of a book only the reference is for a user.
store_search_sections <- function(store, question, facts, k, log_dir, use, clean, role) {
  found <- library_search(store, question, facts = facts, k = k, unit = "section", use = use,
                          log_dir = log_dir, clean = clean, role = role, tool = "Surv_ExpeRt",
                          session = tools::file_path_sans_ext(STORE_LOG_FILE),
                          design_map = if (length(facts)) read_design_facts(STORE_DESIGN_MAP))
  rows <- seq_len(nrow(found))
  # A passage anywhere in the section that stands for a duplicate in a book hides the section too.
  members <- readRDS(file.path(store$dir, "passage_section.rds"))
  book <- purrr::map_lgl(found$section_id, function(id) {
    any(store_is_book(store, members$passage_id[members$section_id == id]))
  })
  tibble::tibble(
    passage_id = purrr::map_chr(found$passage_ids, function(ids) as.character(ids[1])),
    title = neutral_text(as.character(found$title)),
    heading_path = neutral_text(as.character(found$heading)),
    pages = as.character(found$pages),
    score = as.numeric(found$score),
    support = as.numeric(found$support),
    show_text = found$show_text & !book,
    text = neutral_text(as.character(found$text)),
    section_id = as.character(found$section_id),
    passage_ids = found$passage_ids,
    reference = neutral_text(purrr::map_chr(rows, function(i) citation(found[i, ]))))
}

# On the store's export the rows are sections and three columns follow: section_id, passage_ids and
# reference. use and role: see STORE_FACT_EXPANSION and the log. clean is applied to the logged question.
store_search <- function(store, question, design_facts = list(), k = 6L, log_dir = NULL,
                         use = STORE_FACT_EXPANSION,
                         clean = function(x) gate_text(x, origin = "model"), role = "") {
  if (!is.character(question) || length(question) != 1 || is.na(question) ||
      !nzchar(trimws(question))) {
    stop("store_search() needs one question in words.", call. = FALSE)
  }
  phrases <- store_fact_phrases(design_facts)
  if (store_has_sections(store)) {
    return(store_search_sections(store, question, purrr::compact(as.list(design_facts)), k, log_dir,
                                 use, clean, role))
  }
  if (!"phrases" %in% use) phrases <- character()
  found <- search_library(store, phrases, k = c(passages = k, formulas = 0L, code = 0L),
                          question = question, tags = list(), profile = NULL, key = "",
                          mode = "keyword", rerank = FALSE)$passages
  support <- store_support(store, question)
  result <- tibble::tibble(
    passage_id = as.character(found$passage_id),
    title = neutral_text(as.character(found$title)),
    heading_path = neutral_text(as.character(found$heading_path)),
    pages = as.character(found$pages),
    score = as.numeric(found$score),
    support = rep(support, nrow(found)),
    show_text = !store_is_book(store, found$passage_id),
    text = neutral_text(as.character(found$text)))
  if (!is.null(log_dir)) {
    facts <- purrr::compact(as.list(design_facts))
    store_log(log_dir, list(
      at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
      store_version = store_version(store),
      question = clean(question),
      facts = stats::setNames(facts, as.character(names(facts))),
      ids = I(result$passage_id),
      scores = I(result$score),
      support = support))
  }
  result
}

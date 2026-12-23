# library_search.R: what the tools call. search_library() (retrieve.R, unchanged) with theme tags and
#   extra search phrases from the design facts and themes, its passages grouped into sections, a
#   support score and a line in the retrieval log. No model call: keyword search, no rerank, no key.
# Tags and phrases are offered, not proven: until the evaluation planned for them, neither is claimed
#   to make the search better. `use` switches each off so that the evaluation can compare.
# Function definitions and constants only. Needs dplyr, purrr, stringr and tibble attached, and
#   retrieve.R, memory.R, design_facts.R, support.R and search_log.R sourced. The store must be
#   export/full (sections, themes, doc_type).

SECTION_POOL <- 4L                     # passages searched per section asked for
BOOK_TYPES <- c("book", "textbook")    # their text is for the agent; a user sees the reference only
CITATION_RUN <- 8L                     # a citation shares no run of this many words with the text

# One row per section (unit = "section": the text of the whole section, passage_ids the passages that
#   were found in it, score that of the best one) or per passage, best first. k: how many rows.
#   support is support_score() of the question, the same on every row (also in attr "support", which is
#   there when nothing is found). clean, session, tool, role and note go to log_search().
#   Attributes: mode, calls (model calls), queries (the extra ones), tags, support.
library_search <- function(store, question, facts = list(), themes = character(), k = 6L, unit = c("section", "passage"),
                           use = c("tags", "phrases"), log_dir = NULL, mode = "keyword", clean = identity,
                           session = NULL, tool = "library_search", role = "", note = "",
                           design_map = read_design_facts()) {
  started = proc.time()[["elapsed"]]
  unit = match.arg(unit)
  if (!inherits(store, "memory_store") || !"doc_type" %in% names(store$t$docs) ||
      !file.exists(file.path(store$dir, "passage_section.rds")))
    stop("library_search() needs memory_store() of export/full.", call. = FALSE)
  if (!is.character(question) || length(question) != 1L || is.na(question) || !nzchar(str_squish(question)))
    stop("The question must be one non-empty string.", call. = FALSE)
  if (length(setdiff(use, c("tags", "phrases")))) stop("use takes \"tags\" and \"phrases\" only.", call. = FALSE)
  k = as.integer(k)
  if (length(k) != 1L || is.na(k) || k < 1L) stop("k must be a whole number of 1 or more.", call. = FALSE)
  read = function(name) readRDS(file.path(store$dir, paste0(name, ".rds")))

  terms = design_fact_terms(facts, design_map)
  theme_ids = unique(c(as.character(themes), terms$tags$theme))
  if (length(theme_ids)) {
    unknown = setdiff(theme_ids, read("themes")$theme_id)
    if (length(unknown)) stop("Unknown theme id: ", unknown[1], ".", call. = FALSE)
  }
  tags = if ("tags" %in% use && length(theme_ids)) list(theme = theme_ids) else list()
  extra = if ("phrases" %in% use) terms$phrases else character()

  found = search_library(store, if (length(extra)) extra else question, question = question, tags = tags,
                         k = c(passages = if (unit == "section") k * SECTION_POOL else k, formulas = 0L, code = 0L),
                         mode = mode, rerank = FALSE, key = "", profile = "test")
  hits = tibble(id = found$passages$passage_id, score = found$passages$score) |> mutate(rank = row_number())
  map = read("passage_section")
  hits$section_id = map$section_id[match(hits$id, map$passage_id)]
  support = support_score(store, question)

  rows = if (unit == "section") section_rows(store, hits, map, read("sections"), k) else passage_rows(store, hits)
  d = store$t$docs
  j = match(rows$doc_id, d$id)
  out = rows |>
    mutate(title = d$title[j], doc_type = d$doc_type[j], support = rep(support, n()), show_text = !doc_type %in% BOOK_TYPES) |>
    select(section_id, passage_ids, doc_id, title, doc_type, heading, pages, score, support, show_text, text)

  used = hits |> filter(id %in% unlist(out$passage_ids))
  log_search(log_dir, list(
    session = session %||% paste0(format(Sys.Date()), "-", Sys.getpid()), tool = tool, role = role,
    question = question, facts = as.list(facts), themes = theme_ids, queries = extra, mode = found$mode, use = use,
    passages = used, section_ids = unique(used$section_id), support = support, store_version = store$meta$version,
    seconds = round(proc.time()[["elapsed"]] - started, 3), note = paste(c(note, found$note), collapse = " ")), clean)
  structure(out, mode = found$mode, calls = found$calls, queries = extra, tags = tags, support = support)
}

# The first k sections met going down the hits. The text is the section's passages in document order
#   (the order of passage_section), a blank line between them.
section_rows <- function(store, hits, map, sections, k) {
  ids = head(unique(hits$section_id), k)
  s = sections[match(ids, sections$section_id), ]
  inside = map |> filter(section_id %in% ids)
  texts = split(store$t$passages$text[match(inside$passage_id, store$t$passages$passage_id)], inside$section_id)
  best = hits |> filter(section_id %in% ids)
  tibble(section_id = ids, passage_ids = map(ids, function(i) best$id[best$section_id == i]), doc_id = s$doc_id,
         heading = s$heading, pages = s$pages, score = best$score[match(ids, best$section_id)],
         text = map_chr(ids, function(i) str_flatten(texts[[i]], "\n\n")))
}

passage_rows <- function(store, hits) {
  p = store$t$passages[match(hits$id, store$t$passages$passage_id), ]
  tibble(section_id = hits$section_id, passage_ids = as.list(hits$id), doc_id = p$doc_id,
         heading = coalesce(p$heading_path, ""), pages = coalesce(p$pages, ""), score = hits$score,
         text = coalesce(p$text, ""))
}

# Every run of n words of x (letters and digits; case and punctuation do not count).
word_runs <- function(x, n = CITATION_RUN) {
  w = str_extract_all(str_to_lower(x), "[[:alnum:]]+")[[1]]
  if (length(w) < n) return(character())
  map_chr(seq_len(length(w) - n + 1L), function(i) paste(w[i:(i + n - 1L)], collapse = " "))
}

# x cut after its nth word.
first_words <- function(x, n) {
  at = str_locate_all(x, "[[:alnum:]]+")[[1]]
  if (nrow(at) <= n) x else paste0(str_sub(x, 1L, at[n, 2]), " ...")
}

# The reference for one result row: title, heading and pages, no passage text. A heading is often
#   written out in the text too; where the full reference would repeat CITATION_RUN words in a row of
#   row$text, only the last heading level is kept and title and heading are cut shorter until it does not.
citation <- function(row) {
  stopifnot("citation() takes one row" = nrow(row) == 1L)
  title = coalesce(row$title, "")
  levels = str_split(coalesce(row$heading, ""), fixed(" > "))[[1]]
  levels = levels[nzchar(levels) & levels != title]
  join = function(...) { x = c(...); paste(x[!is.na(x) & nzchar(x)], collapse = ", ") }
  full = join(title, paste(levels, collapse = " > "), row$pages)
  in_text = word_runs(coalesce(row$text %||% "", ""))
  clear = function(x) !any(word_runs(x) %in% in_text)
  if (clear(full)) return(full)
  last = if (length(levels)) levels[length(levels)] else ""
  shorter = map_chr((CITATION_RUN - 1L):2L, function(n) join(first_words(title, n), first_words(last, n), row$pages))
  detect(shorter, clear) %||% join(row$pages)
}

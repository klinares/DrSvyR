# library_store.R: the library as ragnar stores, from markdown/, catalog/ and export/full. A trial of the
#   plan in planning/checks_2026-12-29/markers_plan.md on a set of documents: nothing in markdown/,
#   catalog/ or export/ is changed. No model, no key, no embedding (embed = NULL: keyword search).
# Run from inside store/:  Rscript --no-init-file build/library_store.R [slice|all]
# Writes library/<set>/:
#   markdown/<doc>.md     each document with a short header and a marker line before every passage
#   ids.csv               legacy id -> short id, for documents (the registry: a number is never reused)
#   provenance.csv        where each document came from; only the Methodology tab reads it
#   passages.csv          short passage id, document, hash of its text
#   marker_check.csv      per document: passages, and how many read back by marker equal the text cut by line number
#   passages.duckdb       ragnar store, version 2: one clean document each, one chunk per passage; the
#                         catalog's tables (lib_*) beside it in the same file
#   pieces.duckdb         ragnar store, version 2: the same documents cut by markdown_chunk() (1,600 characters)
#   flat.duckdb           ragnar store, version 1: passages, formulas and code as flat rows (column what)
# ragnar installs and loads DuckDB's fts extension when the index is built and when a store is searched.

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb); library(ragnar) })
source("build/build.R")   # read_cat(), read_md(), slice_text(), header_field(), MARKER_RX; runs nothing when sourced

FULL <- "export/full"
P_MARK <- "<!-- p %s -->"
P_MARK_RX <- "^<!-- p (D\\d{3}\\.p\\d{4}) -->$"
SLICE_N <- 20L
TOPIC_TIMES <- 1L          # how often topics are written into a chunk's context (the trial also tries more)
PIECE_CHARS <- 1600L
BOOK_TYPES <- c("book", "textbook")
SCHOOL_RX <- regex("\\b(SURV(METH)?[ _-]?\\d{3}[A-Z]?|JPSM|IPSDS|UMD|University of (Maryland|Michigan))\\b[\\s:,–—-]*", ignore_case = TRUE)

# ---- ids ---------------------------------------------------------------------------------------------------

# Documents numbered in binary order of the legacy id. An ids.csv already there is kept as it is and
#   new documents take the next numbers.
short_ids <- function(legacy, path) {
  old = if (file.exists(path)) read_csv(path, col_types = "cc", progress = FALSE) else tibble(doc_id = character(), doc = character())
  new = setdiff(legacy[order(legacy, method = "radix")], old$doc_id)
  from = if (nrow(old)) max(as.integer(str_remove(old$doc, "^D"))) else 0L
  bind_rows(old, tibble(doc_id = new, doc = sprintf("D%03d", from + seq_along(new))))
}

part_id <- function(doc, legacy_id, letter, width) sprintf(paste0("%s.%s%0", width, "d"), doc, letter, as.integer(str_extract(legacy_id, "\\d+$")))

neutral_title <- function(title, doc_type, doc) {
  t = str_squish(str_remove_all(coalesce(title, ""), SCHOOL_RX)) |> str_remove("^[\\s:,–—-]+")
  if_else(nzchar(t), t, paste(str_to_title(doc_type), doc))
}

# ---- marked documents ----------------------------------------------------------------------------------------

# l: the lines of a document of markdown/. p: its passages (pid, line_from). fur: line numbers of page furniture.
marked_lines <- function(l, p, fur, header) {
  h = which(l == "---")[2]
  tag = rep(NA_character_, length(l))
  tag[p$line_from] = sprintf(P_MARK, p$pid)
  body = seq_along(l)[-seq_len(h)]
  c(header, unlist(map(body, function(i) c(if (!is.na(tag[i])) tag[i], if (!i %in% fur) l[i]))))
}

doc_header <- function(doc, title, doc_type, checked) c("---", sprintf('id: "%s"', doc), sprintf('title: "%s"', str_replace_all(title, fixed('"'), '\\"')),
                                                         sprintf('doc_type: "%s"', doc_type), sprintf('checked: "%s"', checked), "---")

# The passages of a marked document, by marker: tibble(pid, text). The text is cleaned as slice_text() cleans it.
marked_passages <- function(l) {
  at = which(str_detect(l, P_MARK_RX))
  to = c(at[-1] - 1L, length(l))
  tibble(pid = str_match(l[at], P_MARK_RX)[, 2],
         text = map2_chr(at, to, function(a, b) {
           x = if (b > a) l[(a + 1L):b] else character()
           str_trim(str_replace_all(paste(x[!str_detect(x, MARKER_RX)], collapse = "\n"), "\n{3,}", "\n\n"))
         }))
}

text_hash <- function(x) map_chr(x, function(t) digest::digest(enc2utf8(t), algo = "sha256", serialize = FALSE)) |> str_sub(1L, 16L)

# ---- which documents ----------------------------------------------------------------------------------------

# The slice: the documents with the most gold questions, then one more of each type and source not yet in.
slice_docs <- function(docs, gold_path = "tests/gold.csv", n = SLICE_N) {
  g = read_csv(gold_path, col_types = cols(.default = col_character()), progress = FALSE) |> filter(doc_id %in% docs$id) |> count(doc_id) |>
    arrange(desc(n), doc_id)
  top = head(g$doc_id, n - 6L)
  rest = docs |> filter(!id %in% top) |> arrange(id)
  more = c(map_chr(c("lab", "reading", "book", "slides"), function(t) rest$id[rest$doc_type == t][1]),
           map_chr(c("tidysurvey", "training"), function(s) rest$id[rest$source == s][1]))
  x = unique(c(top, more[!is.na(more)]))
  head(c(x, setdiff(g$doc_id, x)), n)
}

# ---- the tables --------------------------------------------------------------------------------------------

read_full <- function(name) as_tibble(readRDS(file.path(FULL, paste0(name, ".rds"))))

# Everything the stores and the tools need, for the documents `pick` (legacy ids), under short ids.
library_tables <- function(pick, ids) {
  doc_of = function(legacy) ids$doc[match(legacy, ids$doc_id)]
  docs = read_full("docs") |> filter(id %in% pick)
  P = read_full("passages") |> filter(doc_id %in% pick)
  ps = read_full("passage_section")
  S = read_full("sections") |> filter(doc_id %in% pick)
  tags = read_full("passage_tags") |> filter(passage_id %in% P$passage_id)
  themes = read_full("themes")
  one = function(f) tags |> filter(facet == f) |> summarise(v = paste(value, collapse = "; "), .by = passage_id)
  topic = one("topic"); kind = one("kind"); theme = one("theme")
  theme_label = tags |> filter(facet == "theme") |> mutate(label = themes$label[match(value, themes$theme_id)]) |>
    summarise(v = paste(label, collapse = "; "), .by = passage_id)
  cat_p = read_cat("passages.csv") |> select(passage_id, topic_free)
  Fm = read_full("formulas") |> filter(doc_id %in% pick)
  K = read_full("code") |> filter(doc_id %in% pick, usable)
  al = read_full("passage_aliases")
  canon = function(pid) coalesce(al$passage_id[match(pid, al$alias_id)], pid)
  pid_of = function(legacy) part_id(doc_of(str_remove(legacy, "#[^#]*$")), legacy, "p", 4L)

  d = docs |> transmute(doc = doc_of(id), title = neutral_title(title, doc_type, doc), doc_type, show_text = !doc_type %in% BOOK_TYPES) |> arrange(doc)
  p = P |> transmute(pid = pid_of(passage_id), doc = doc_of(doc_id), n = as.integer(str_extract(passage_id, "\\d+$")),
                     section = { s = ps$section_id[match(passage_id, ps$passage_id)]; part_id(doc, s, "s", 4L) },
                     heading = coalesce(heading_path, ""), pages = coalesce(pages, ""), description = coalesce(description, ""),
                     kind = coalesce(kind$v[match(passage_id, kind$passage_id)], ""),
                     topic = coalesce(topic$v[match(passage_id, topic$passage_id)], ""),
                     topic_free = coalesce(str_replace_all(cat_p$topic_free[match(passage_id, cat_p$passage_id)], ";", "; "), ""),
                     themes = coalesce(theme_label$v[match(passage_id, theme_label$passage_id)], ""),
                     theme_ids = coalesce(theme$v[match(passage_id, theme$passage_id)], ""),
                     text = coalesce(text, ""), hash = text_hash(text)) |> arrange(doc, n)
  s = S |> transmute(section = part_id(doc_of(doc_id), section_id, "s", 4L), doc = doc_of(doc_id), heading = coalesce(heading, ""), pages = coalesce(pages, ""),
                     first = pid_of(first_passage), last = pid_of(last_passage), n_passages, chars) |> arrange(section)
  f = Fm |> transmute(fid = part_id(doc_of(doc_id), formula_id, "f", 3L), doc = doc_of(doc_id), pid = pid_of(canon(passage_id)), group_id,
                      name = coalesce(name, ""), role = coalesce(role, ""), design = coalesce(f_design, ""), general = general %in% TRUE,
                      latex = coalesce(latex, ""), symbols = coalesce(symbols, ""), condition = coalesce(condition, ""), page) |>
    filter(pid %in% p$pid) |> arrange(fid)
  k = K |> transmute(cid = part_id(doc_of(doc_id), code_id, "c", 3L), doc = doc_of(doc_id), pid = pid_of(canon(passage_id)), task = coalesce(task, ""),
                     packages = coalesce(packages, ""), functions = coalesce(functions, ""), code) |> arrange(cid)
  al_in = read_full("theme_alias")
  topics = bind_rows(themes |> transmute(theme_id, parent_id = coalesce(parent_id, ""), name = label, is_alias = FALSE, definition = coalesce(definition, "")),
                     al_in |> transmute(theme_id, parent_id = "", name = alias, is_alias = TRUE, definition = ""))
  list(docs = d, passages = p, sections = s, formulas = f, code = k, topics = topics)
}

# What is searched beside a passage's own text: heading, description, topics, the names of its formulas and functions.
passage_context <- function(t, topic_times = TOPIC_TIMES) {
  fn = t$formulas |> filter(nzchar(name)) |> summarise(x = paste(unique(name), collapse = "; "), .by = pid)
  kf = t$code |> summarise(x = str_replace_all(paste(functions, collapse = ";"), ";", " "), .by = pid)
  p = t$passages
  topics = str_squish(paste(p$topic, p$topic_free, p$themes, sep = "; "))
  pmap_chr(list(p$heading, p$description, topics, coalesce(fn$x[match(p$pid, fn$pid)], ""), coalesce(kf$x[match(p$pid, kf$pid)], "")),
           function(h, d, tp, f, k) { x = c(h, d, rep(tp, topic_times), f, k); paste(x[nzchar(x)], collapse = "\n") })
}

# ---- the stores --------------------------------------------------------------------------------------------

EXTRA <- tibble(pid = character(), doc = character(), doc_type = character(), section = character(), kind = character(), checked = character())

# One clean document per document: its passages in order, a blank line between them. Returns the text and
#   each passage's first and last character.
#   ragnar keeps a document with the trailing blanks of every line removed (MarkdownDocument), so the
#   same is done here first: the ranges are then exact.
ragnar_text <- function(x) map_chr(x, function(t) stringi::stri_flatten(stringi::stri_trim_right(unlist(stringi::stri_split_lines(enc2utf8(t)))), "\n"))

clean_doc <- function(text) {
  text = ragnar_text(text)
  n = nchar(text)
  start = cumsum(c(1L, head(n, -1L) + 2L))
  list(text = paste(text, collapse = "\n\n"), start = start, end = start + n - 1L)
}

store_passages <- function(path, t, context, checked) {
  st = ragnar_store_create(path, embed = NULL, overwrite = TRUE, extra_cols = EXTRA, name = "survey_library", title = "Survey methods library", version = 2)
  p = t$passages |> mutate(context = context, doc_type = t$docs$doc_type[match(doc, t$docs$doc)], checked = checked[doc]) |> filter(nzchar(text))
  walk(split(p, p$doc), function(x) {
    cd = clean_doc(x$text)
    ch = tibble(start = cd$start, end = cd$end, context = x$context, pid = x$pid, doc = x$doc, doc_type = x$doc_type, section = x$section, kind = x$kind, checked = x$checked)
    ragnar_store_insert(st, MarkdownDocumentChunks(ch, MarkdownDocument(cd$text, origin = x$doc[1])))
  })
  ragnar_store_build_index(st)
  st
}

# The same documents cut by markdown_chunk(): each piece carries the passage that holds its middle.
store_pieces <- function(path, t, checked) {
  st = ragnar_store_create(path, embed = NULL, overwrite = TRUE, extra_cols = EXTRA, name = "survey_library_pieces", version = 2)
  p = t$passages |> mutate(doc_type = t$docs$doc_type[match(doc, t$docs$doc)]) |> filter(nzchar(text))
  walk(split(p, p$doc), function(x) {
    cd = clean_doc(x$text)
    ch = markdown_chunk(MarkdownDocument(cd$text, origin = x$doc[1]), target_size = PIECE_CHARS)
    i = findInterval((ch$start + ch$end) %/% 2L, cd$start)
    ch$pid = x$pid[i]; ch$doc = x$doc[1]; ch$doc_type = x$doc_type[1]; ch$section = x$section[i]; ch$kind = x$kind[i]; ch$checked = checked[[x$doc[1]]]
    ragnar_store_insert(st, ch)
  })
  ragnar_store_build_index(st)
  st
}

# Version 1: flat rows. what: passage, formula (one row per group, its first member) or code. id: the short id.
store_flat <- function(path, t, context) {
  st = ragnar_store_create(path, embed = NULL, overwrite = TRUE, version = 1, name = "survey_library_flat",
                           extra_cols = tibble(what = character(), id = character(), doc = character()))
  desc = t$passages$description[match(t$formulas$pid, t$passages$pid)]
  g = t$formulas |> mutate(description = desc) |> filter(nzchar(name), general) |> distinct(group_id, .keep_all = TRUE)
  rows = bind_rows(
    t$passages |> filter(nzchar(text)) |> mutate(text = paste(context[nzchar(t$passages$text)], text, sep = "\n")) |> transmute(what = "passage", id = pid, doc, text),
    g |> transmute(what = "formula", id = fid, doc, text = join_text(name, symbols, condition, description)),
    t$code |> transmute(what = "code", id = cid, doc, text = join_text(task, str_replace_all(functions, ";", " "), str_replace_all(packages, ";", " "), code))) |>
    mutate(origin = doc, hash = text_hash(text))
  ragnar_store_insert(st, as.data.frame(rows))
  ragnar_store_build_index(st)
  st
}

# The catalog's tables, into the passages store's own file. meta: how the store was made.
write_lib <- function(con, t, meta) {
  iwalk(t, function(x, name) dbWriteTable(con, paste0("lib_", name), as.data.frame(x), overwrite = TRUE))
  dbWriteTable(con, "lib_meta", as.data.frame(meta), overwrite = TRUE)
}

# ---- main ----------------------------------------------------------------------------------------------------

library_main <- function(set = "slice") {
  t0 = Sys.time()
  out = file.path("library", set)
  dir.create(file.path(out, "markdown"), recursive = TRUE, showWarnings = FALSE)
  man = read_cat("manifest.csv")
  ids = short_ids(man$id, file.path("library", "ids.csv"))
  write_csv(ids, file.path("library", "ids.csv"), eol = "\n")
  full_docs = read_full("docs")
  pick = if (set == "all") man$id else slice_docs(full_docs)
  man = man |> filter(id %in% pick)
  lines = read_docs(man)
  doc = set_names(ids$doc[match(man$id, ids$doc_id)], man$id)
  conv = map_chr(lines, header_field, "converted_by")
  checked = set_names(if_else(str_detect(conv, "no model"), "made from the source text by rule", "read from PDF pages by a model; second reading compared, corrections pending"), doc)

  t = library_tables(pick, ids)
  cp = read_cat("passages.csv") |> filter(doc_id %in% pick) |> mutate(across(c(line_from, line_to), as.integer), pid = part_id(doc[doc_id], passage_id, "p", 4L))
  fur = read_cat("furniture.csv") |> filter(doc_id %in% pick) |> transmute(doc_id, n = split_semi(lines)) |> unnest(n) |> mutate(n = as.integer(n))
  fur = split(fur$n, fur$doc_id)

  # the marked documents, and the proof that reading by marker gives the text that reading by line number gives
  check = imap(lines, function(l, d) {
    p = cp[cp$doc_id == d, ]
    title = t$docs$title[match(doc[[d]], t$docs$doc)]
    m = marked_lines(l, p, fur[[d]], doc_header(doc[[d]], title, t$docs$doc_type[match(doc[[d]], t$docs$doc)], checked[[doc[[d]]]]))
    writeLines(enc2utf8(m), file.path(out, "markdown", paste0(doc[[d]], ".md")), useBytes = TRUE)
    back = marked_passages(read_md(file.path(out, "markdown", paste0(doc[[d]], ".md"))))
    by_line = map2_chr(p$line_from, p$line_to, function(a, b) slice_text(l, a, b, fur[[d]]))
    j = match(p$pid, back$pid)
    tibble(doc = doc[[d]], passages = nrow(p), found = sum(!is.na(j)), same = sum(back$text[j] == by_line, na.rm = TRUE),
           lines_before = length(l), lines_after = length(m))
  }) |> list_rbind()
  write_csv(check, file.path(out, "marker_check.csv"), eol = "\n")
  message(sprintf("Markers: %d documents, %d passages, %d found by marker, %d with the same text as by line number.",
                  nrow(check), sum(check$passages), sum(check$found), sum(check$same)))
  if (sum(check$same) != sum(check$passages)) warning("Some passages read by marker differ from the text cut by line number: see marker_check.csv.", call. = FALSE)

  write_csv(t$passages |> select(pid, doc, section, hash), file.path(out, "passages.csv"), eol = "\n")
  hdr = function(f) map_chr(lines, header_field, f)
  write_csv(tibble(doc = unname(doc), legacy_id = man$id, source = man$source, course = man$course, course_title = hdr("course_title"),
                   original = man$original, sha256 = man$sha256, converted_by = conv, converted_at = hdr("converted_at"), checked = unname(checked[doc])),
            file.path(out, "provenance.csv"), eol = "\n")

  ctx = passage_context(t)
  files = file.path(out, c("passages.duckdb", "pieces.duckdb", "flat.duckdb"))
  unlink(c(files, paste0(files, ".wal")))
  st = store_passages(files[1], t, ctx, checked)
  write_lib(st@con, t, tibble(made_by = "build/library_store.R", set = set, documents = nrow(t$docs), passages = nrow(t$passages),
                              embed_model = NA_character_, embed_dimensions = NA_integer_, query_prefix = NA_character_, passage_prefix = NA_character_,
                              store_version = readRDS(file.path(FULL, "meta.rds"))$version, built = format(Sys.time(), "%Y-%m-%dT%H:%M:%S")))
  dbDisconnect(st@con, shutdown = TRUE)
  s2 = store_pieces(files[2], t, checked); dbDisconnect(s2@con, shutdown = TRUE)
  s3 = store_flat(files[3], t, ctx); dbDisconnect(s3@con, shutdown = TRUE)
  message(sprintf("Library %s: %d documents, %d passages, %d sections, %d formulas, %d code blocks; %.1f MB; %.0f s.", set, nrow(t$docs), nrow(t$passages),
                  nrow(t$sections), nrow(t$formulas), nrow(t$code), sum(file.size(files)) / 2^20, as.numeric(difftime(Sys.time(), t0, units = "secs"))))
}

if (sys.nframe() == 0L) {
  a = commandArgs(trailingOnly = TRUE)
  library_main(if (length(a)) a[1] else "slice")
}

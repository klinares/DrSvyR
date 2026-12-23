# The base store: markdown/ and catalog/ (two flat folders) to export/base/, the export the in-memory
#   search (R/memory.R) reads. An adapted copy of SurvAI_Expert/build/store.R without the private_ split
#   and without embedding: no model is called and no key is read. The working DuckDB file is a
#   tempfile(), opened through store_connect() only, so no extension is installed or loaded.
# Run from inside store/:  Rscript --no-init-file build/build.R
# Writes catalog/receipt.csv (rows and an md5 checksum per source and table) and compares it with the
#   receipt already there. The export (.rds tables, raw 4-byte float vector files, meta.rds) is written
#   beside the old one and swapped in whole.
# Vectors are not made here: they are copied from the old export, and only when every id and every
#   embedded text of the new export is the same as in the old one (see vector_differences()).

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb) })
source("R/retrieve.R")

CAT_DIR <- "catalog"
RECEIPT_CSV <- file.path(CAT_DIR, "receipt.csv")
EXPORT_DIR <- "export/base"
OLD_EXPORT <- "../SurvAI_Expert/data/store/mem/full"   # read only: where the vectors come from
MARKER_RX <- "^<!-- page \\d+ -->$"
FENCE_RX <- "^\\s*(?:[-*+]\\s+|\\d+[.)]\\s+)?`{3,}"
CODE_WEIGHTS <- c(task = 2, functions = 2, packages = 1, code = 1)
FORMULA_WEIGHTS <- c(name = 2, symbols = 1)

# ---- reading: UTF-8, every \r stripped, so a CRLF checkout builds the same store ----------------------------

read_cat <- function(name) read_csv(file.path(CAT_DIR, name), col_types = cols(.default = col_character()), na = character(),
                                    locale = locale(encoding = "UTF-8"), progress = FALSE) |>
  mutate(across(everything(), function(v) str_remove_all(v, "\r")))

# Inside code fences, two LaTeX escapes a page conversion left behind are never valid code and are
#   put right as the file is read (the line count is unchanged, so the catalog's line numbers hold):
#   $<$ and $>$, and \$ between two names (data\$column).
fix_fences <- function(l) {
  inside = cumsum(str_detect(l, FENCE_RX)) %% 2L == 1L & !str_detect(l, FENCE_RX)
  l[inside] = l[inside] |> str_replace_all(fixed("$<$"), "<") |> str_replace_all(fixed("$>$"), ">") |>
    str_replace_all("(?<=[A-Za-z0-9_.\\])\\]])\\\\\\$(?=[A-Za-z_.])", "$")
  l
}

read_md <- function(path) fix_fences(str_remove(readLines(path, warn = FALSE, encoding = "UTF-8"), "\r$"))

header_field <- function(l, field) {
  end = which(l == "---")[2]
  v = str_match(l[seq_len(coalesce(end, 1L))], sprintf("^%s:\\s?\"?(.*?)\"?$", field))[, 2]
  str_replace_all(coalesce(v[!is.na(v)][1], ""), fixed('\\"'), '"')
}

split_semi <- function(x) map(x, function(v) if (nzchar(v)) str_trim(str_split_1(v, ";")) else character())

# ---- R code repair: by rule, no model -----------------------------------------------------------------------
# A fence whose language is none of these holds printed output whose first word was read as a language.
CODE_LANGS <- c("r", "sas", "stata", "sql", "python", "bash", "sh", "yaml", "json", "xml", "html", "latex", "tex",
                "markdown", "mermaid", "text", "stan", "css", "js", "none")
OUTPUT_LINE_RX <- paste0("^\\s*(\\[\\d+\\]|#>|##)|",                                  # [1] 0.5, #> ..., ## ...
                         "^\\s*[A-Za-z_.][\\w.]*(\\s+-?\\d[\\d.,e%-]*)+\\s*$|",   # a name then numbers only
                         "^\\s*(-?\\d[\\d.,e%-]*\\s+)*-?\\d[\\d.,e%-]*\\s*$")   # numbers only
PROMPT_RX <- "^(>|\\+)( |$)"

parses_r <- function(x) nzchar(str_squish(x)) && !is.null(tryCatch(parse(text = x, keep.source = FALSE), error = function(e) NULL))

# LaTeX escapes a page conversion left inside code.
unescape_code <- function(x) reduce2(c("\\$", "$<$", "$>$", "\\_", "\\%", "\\#", "\\&"), c("$", "<", ">", "_", "%", "#", "&"),
                                     function(s, a, b) str_replace_all(s, fixed(a), b), .init = x)

# A console transcript: prompt lines keep their code, the other lines are what R printed.
strip_prompts <- function(x) {
  l = str_split_1(x, "\n")
  p = str_detect(l, PROMPT_RX)
  if (!any(p)) return(x)
  paste(str_remove(l[p], PROMPT_RX), collapse = "\n")
}

drop_output <- function(x) {
  l = str_split_1(x, "\n")
  paste(l[!str_detect(l, OUTPUT_LINE_RX)], collapse = "\n")
}

# The first of these that parses, tried in order on a block that does not: the rule's name and the text.
REPAIRS <- list(unescaped = unescape_code,
                prompts = function(x) strip_prompts(unescape_code(x)),
                output = function(x) drop_output(strip_prompts(unescape_code(x))))
repair_block <- function(x) {
  good = function(y) parses_r(y) && str_detect(y, "<-|\\(")   # code, not leftover output that happens to parse
  hit = detect(names(REPAIRS), function(r) good(REPAIRS[[r]](x)))
  if (is.null(hit)) list(repair = "", code = x, ok = FALSE) else list(repair = hit, code = REPAIRS[[hit]](x), ok = TRUE)
}

# Function and package names of code that parses (as build/inbox.R reads them).
parsed_names <- function(x) {
  pd = utils::getParseData(parse(text = x, keep.source = TRUE))
  lib = str_match_all(x, "(?:library|require)\\(\\s*['\"]?([A-Za-z][A-Za-z0-9.]*)")[[1]][, 2]
  list(functions = paste(unique(pd$text[pd$token == "SYMBOL_FUNCTION_CALL"]), collapse = ";"),
       packages = paste(unique(c(pd$text[pd$token == "SYMBOL_PACKAGE"], lib)), collapse = ";"))
}

# K: the code table with its text. Adds code_raw (as written), repair (the rule used, or ""), runnable
#   (R that parses, after repair; NA for other languages and output) and usable (what the searches
#   return: not output, and not R that does not run). A block cut in two by a page break is joined
#   to the next block of its document when the two parse together; the second half is then not usable.
repair_code <- function(K) {
  K = K |> mutate(is_output = is_output | !(tolower(language) %in% CODE_LANGS),
                  language = if_else(tolower(language) %in% CODE_LANGS, tolower(language), "none"),
                  is_r = language == "r" & !is_output, code_raw = code, repair = "",
                  runnable = if_else(is_r, coalesce(parses, FALSE), NA))
  bad = which(K$is_r & !K$runnable)
  fix = map(K$code[bad], repair_block)
  ok = map_lgl(fix, "ok")
  K$code[bad[ok]] = map_chr(fix[ok], "code")
  K$repair[bad[ok]] = map_chr(fix[ok], "repair")
  K$runnable[bad[ok]] = TRUE
  # page breaks: the next R block of the same document, on the following page
  K = K |> arrange(doc_id, line_from)
  nxt = which(K$is_r & !K$runnable & lead(K$is_r, default = FALSE) & lead(K$doc_id, default = "") == K$doc_id &
                coalesce(lead(K$page) == K$page + 1L, FALSE))
  clean = function(x) drop_output(strip_prompts(unescape_code(x)))
  joined = map_chr(nxt, function(i) paste(clean(K$code_raw[i]), clean(K$code_raw[i + 1L]), sep = "\n"))
  jo = map_lgl(joined, parses_r)
  K$code[nxt[jo]] = joined[jo]
  K$repair[nxt[jo]] = "joined"
  K$runnable[nxt[jo]] = TRUE
  second = nxt[jo] + 1L
  K$repair[second] = "joined into the block before"
  K$runnable[second] = FALSE
  redo = which(nzchar(K$repair) & coalesce(K$runnable, FALSE))
  nm = map(K$code[redo], parsed_names)
  K$functions[redo] = map_chr(nm, "functions")
  K$packages[redo] = map_chr(nm, "packages")
  K |> mutate(usable = !is_output & (!is_r | runnable)) |> select(-is_r) |> arrange(code_id)
}

# ---- tables ------------------------------------------------------------------------------------------------

slice_text <- function(l, a, b, drop) {
  n = seq.int(a, b)
  keep = !(n %in% drop) & !str_detect(l[n], MARKER_RX)
  str_trim(str_replace_all(paste(l[n][keep], collapse = "\n"), "\n{3,}", "\n\n"))
}

code_text <- function(l, a, b) {
  x = l[seq.int(a, b)]
  paste(x[!str_detect(x, FENCE_RX)], collapse = "\n")
}

pages_label <- function(a, b) case_when(is.na(a) ~ "", a == b ~ paste0("p. ", a), .default = paste0("pp. ", a, "-", b))

# Long term table (id, field, term) to (term, id, field, tf).
field_terms <- function(id, text, field) tibble(id = id, field = field, term = tokenize(text)) |> unnest(term) |> count(term, id, field, name = "tf")

weighted_terms <- function(ft, w, key) ft |> mutate(weight = tf * unname(w[field])) |> group_by(term, id) |>
  summarise(weight = sum(weight), .groups = "drop") |> arrange(term, id) |> rename(!!key := id)

read_docs <- function(man) map(set_names(man$markdown, man$id), read_md)

# The docs table: the manifest and the two titles from each markdown header.
docs_table <- function(man, lines) man |>
  mutate(title = map_chr(lines, header_field, "title"), course_title = map_chr(lines, header_field, "course_title"),
         across(c(pages, characters, equations, code_blocks, problems), as.integer), usd = as.numeric(usd))

build <- function(con) {
  man = read_cat("manifest.csv")
  gone = man$markdown[!file.exists(man$markdown)]
  if (length(gone)) stop("Missing on disk: ", paste(gone, collapse = ", "), call. = FALSE)
  lines = read_docs(man)
  docs = docs_table(man, lines)
  fur = read_cat("furniture.csv") |> filter(doc_id %in% docs$id)
  drop = fur |> transmute(doc_id, n = split_semi(lines)) |> unnest(n) |> mutate(n = as.integer(n))
  drop = split(drop$n, drop$doc_id)

  P = read_cat("passages.csv") |> filter(doc_id %in% docs$id) |>
    mutate(across(c(page_from, page_to, line_from, line_to, chars), as.integer), pages = pages_label(page_from, page_to))
  P$text = pmap_chr(list(P$doc_id, P$line_from, P$line_to), function(d, a, b) slice_text(lines[[d]], a, b, drop[[d]]))
  # duplicates: one row per text (spacing ignored, case kept: R is case-sensitive), the first in id order kept
  P = P |> arrange(passage_id) |> mutate(key = str_squish(text), dup = duplicated(key) & nzchar(key))
  kept = P |> filter(!dup) |> select(-dup, -key)
  aliases = P |> filter(dup) |> select(alias_id = passage_id, alias_doc_id = doc_id, key) |>
    left_join(P |> filter(!dup) |> select(passage_id, key), by = "key") |> select(alias_id, passage_id, alias_doc_id) |> arrange(alias_id)
  kept = kept |> arrange(passage_id)

  Fm = read_cat("formulas.csv") |> filter(doc_id %in% docs$id) |>
    mutate(across(c(page, line_from, line_to), as.integer), general = as.logical(na_if(general, ""))) |> arrange(formula_id)
  K = read_cat("code.csv") |> filter(doc_id %in% docs$id) |>
    mutate(across(c(line_from, line_to, page), as.integer), across(c(is_output, parses), as.logical)) |> arrange(code_id)
  K$code = pmap_chr(list(K$doc_id, K$line_from, K$line_to), function(d, a, b) code_text(lines[[d]], a, b))
  K = repair_code(K)
  # duplicates: one row per code text, the first in id order kept. Output blocks
  #   (is_output) stay as they are: short outputs repeat by chance and the code index never looks at them.
  #   Kall keeps every block for the passage-level function terms below.
  Kall = K
  K = K |> arrange(code_id) |>
    mutate(key = if_else(is_output, NA_character_, code), dup = !is.na(key) & nzchar(key) & duplicated(key))
  code_aliases = K |> filter(dup) |> select(alias_id = code_id, alias_doc_id = doc_id, key) |>
    left_join(K |> filter(!dup) |> select(code_id, key), by = "key") |> select(alias_id, code_id, alias_doc_id) |> arrange(alias_id)
  K = K |> filter(!dup) |> select(-dup, -key) |> arrange(code_id)
  # labels and functions of an alias's passage count for the passage it duplicates
  canon = function(pid) coalesce(aliases$passage_id[match(pid, aliases$alias_id)], pid)

  sym = Fm |> transmute(formula_id, s = split_semi(symbols)) |> unnest(s) |>
    transmute(formula_id, symbol = str_trim(str_extract(s, "^[^=]+")), meaning = str_trim(str_remove(s, "^[^=]+=\\s*"))) |>
    filter(nzchar(symbol))
  fns = K |> transmute(code_id, fn = split_semi(functions)) |> unnest(fn) |>
    transmute(code_id, package = str_match(fn, "^([A-Za-z0-9.]+):::?")[, 2], fn = str_remove(fn, "^[A-Za-z0-9.]+:::?"))
  tags = kept |> select(passage_id, tse, stage, design, kind, topic) |> pivot_longer(-passage_id, names_to = "facet") |>
    mutate(value = split_semi(value)) |> unnest(value) |> arrange(passage_id, facet, value)

  # keyword index: passages by field (weights applied in SQL, so tests can retune them), formula groups, code
  fname = Fm |> mutate(pid = canon(passage_id)) |> group_by(pid) |> summarise(x = paste(unique(name), collapse = " "))
  fnk = Kall |> mutate(pid = canon(passage_id)) |> group_by(pid) |> summarise(x = str_replace_all(paste(functions, collapse = " "), ";", " "))
  tf = list(field_terms(kept$passage_id, kept$heading_path, "heading"), field_terms(kept$passage_id, kept$description, "description"),
            field_terms(kept$passage_id, str_replace_all(paste(kept$topic, kept$topic_free), ";", " "), "topic"),
            field_terms(fname$pid, fname$x, "formula"), field_terms(fnk$pid, fnk$x, "fn"),
            field_terms(kept$passage_id, kept$text, "text")) |>
    list_rbind() |> filter(id %in% kept$passage_id) |> rename(passage_id = id) |> arrange(term, passage_id, field)
  G = Fm |> filter(nzchar(name)) |> distinct(group_id, .keep_all = TRUE)
  fterms = bind_rows(field_terms(G$group_id, G$name, "name"),
                     field_terms(sym$formula_id, sym$meaning, "symbols") |> mutate(id = Fm$group_id[match(id, Fm$formula_id)])) |>
    weighted_terms(FORMULA_WEIGHTS, "group_id")
  Kc = K |> filter(usable)
  cterms = bind_rows(field_terms(Kc$code_id, Kc$task, "task"), field_terms(Kc$code_id, str_replace_all(Kc$functions, ";", " "), "functions"),
                     field_terms(Kc$code_id, str_replace_all(Kc$packages, ";", " "), "packages"), field_terms(Kc$code_id, Kc$code, "code")) |>
    weighted_terms(CODE_WEIGHTS, "code_id")

  out = list(docs = docs, passages = kept |> mutate(text_hash = NA_character_), passage_aliases = aliases, code_aliases = code_aliases, passage_tags = tags,
             formulas = Fm, formula_symbols = sym, code = K, code_functions = fns, term_fields = tf,
             formula_terms = fterms, code_terms = cterms, vocabulary = read_cat("vocabulary.csv"), furniture = fur)
  iwalk(out, function(x, nm) dbWriteTable(con, nm, as.data.frame(x), overwrite = TRUE))
  dbExecute(con, "UPDATE passages SET text_hash = md5(text)")
  weigh_terms(con, FIELD_WEIGHTS)
  walk(INDEX[c("formula", "code")], function(ix) index_stats(con, ix))
  invisible(out)
}

# ---- receipt ------------------------------------------------------------------------------------------------

SOURCE_OF <- c(docs = "source", passages = "source", formulas = "source", code = "source", furniture = "source",
               passage_aliases = "split_part(alias_id, '/', 1)", code_aliases = "split_part(alias_id, '/', 1)", passage_tags = "split_part(passage_id, '/', 1)",
               formula_symbols = "split_part(formula_id, '/', 1)", code_functions = "split_part(code_id, '/', 1)",
               term_fields = "split_part(passage_id, '/', 1)", terms = "split_part(passage_id, '/', 1)",
               passage_len = "split_part(passage_id, '/', 1)", code_terms = "split_part(code_id, '/', 1)",
               code_len = "split_part(code_id, '/', 1)", term_stats = "'all'", formula_terms = "'all'", formula_len = "'all'",
               formula_term_stats = "'all'", code_term_stats = "'all'", field_weights = "'all'", vocabulary = "'all'")

receipt <- function(con, tables = SOURCE_OF) imap(tables, function(src, tbl) dbGetQuery(con, sprintf(paste(
  "SELECT '%s' AS tbl, src AS source, count(*) AS rows, md5(string_agg(h, '' ORDER BY h)) AS checksum",
  "FROM (SELECT %s AS src, md5(CAST(x AS VARCHAR)) AS h FROM %s x) GROUP BY src"), tbl, src, tbl))) |>
  list_rbind() |> mutate(rows = as.integer(rows)) |> arrange(source, tbl)

compare_receipt <- function(new) {
  if (!file.exists(RECEIPT_CSV)) return(message("No earlier receipt to compare with."))
  old = read_csv(RECEIPT_CSV, col_types = "ccic", locale = locale(encoding = "UTF-8"), progress = FALSE) |>
    mutate(across(where(is.character), function(v) str_remove_all(v, "\r")))
  d = full_join(old, new, by = c("tbl", "source"), suffix = c("_old", "_new")) |>
    filter(is.na(checksum_old) | is.na(checksum_new) | checksum_old != checksum_new | rows_old != rows_new)
  if (!nrow(d)) return(message("Receipt: identical"))
  message("Receipt: ", nrow(d), " table(s) differ:")
  walk(seq_len(nrow(d)), function(i) message(sprintf("  %s / %s: rows %s -> %s", d$source[i], d$tbl[i], d$rows_old[i], d$rows_new[i])))
}

# ---- export: what the in-memory search reads, as .rds and raw float files -----------------------------------

MEM_FORMAT <- 1L
# table -> the columns the functions of R/retrieve.R read at run time (code_functions: only fn, see mem_sql)
MEM_COLUMNS <- list(
  docs = c("id", "source", "course", "title", "markdown"),
  passages = c("passage_id", "doc_id", "source", "heading_path", "pages", "description", "text"),
  passage_aliases = c("alias_id", "passage_id"),
  passage_tags = c("passage_id", "facet", "value"),
  formulas = c("formula_id", "group_id", "passage_id", "doc_id", "source", "page", "line_from", "name", "role", "f_design", "general",
               "latex", "symbols", "condition"),
  code = c("code_id", "passage_id", "doc_id", "source", "task", "packages", "functions", "code", "usable"),
  code_functions = "fn",
  terms = c("term", "passage_id", "weight"), term_stats = c("term", "df", "idf"), passage_len = c("passage_id", "len"),
  formula_terms = c("term", "group_id", "weight"), formula_term_stats = c("term", "df", "idf"), formula_len = c("group_id", "len"),
  code_terms = c("term", "code_id", "weight"), code_term_stats = c("term", "df", "idf"), code_len = c("code_id", "len"))
# The sort of each table (DuckDB sorts text in binary order): by key, term tables by term then id.
MEM_ORDER <- c(docs = "id", passages = "passage_id", passage_aliases = "alias_id", passage_tags = "passage_id, facet, value",
               formulas = "formula_id", code = "code_id", code_functions = "fn", terms = "term, passage_id", term_stats = "term",
               passage_len = "passage_id", formula_terms = "term, group_id", formula_term_stats = "term", formula_len = "group_id",
               code_terms = "term, code_id", code_term_stats = "term", code_len = "code_id")
# The vector tables and their id columns.
MEM_VECTORS <- c(passage_vec = "passage_id", formula_vec = "group_id", code_vec = "code_id")

mem_sql <- function(table) if (table == "code_functions") "SELECT DISTINCT fn FROM code_functions WHERE fn IS NOT NULL ORDER BY fn" else
  sprintf("SELECT %s FROM %s ORDER BY %s", paste(MEM_COLUMNS[[table]], collapse = ", "), table, MEM_ORDER[[table]])

# Deletes the export's own folder (base, with .tmp or .old) and nothing else.
mem_unlink <- function(path) {
  stopifnot(basename(sub("[.](tmp|old)$", "", path)) == "base")
  unlink(path, recursive = TRUE)
}

# ---- vectors: copied from the old export, never made here ---------------------------------------------------

join_text <- function(...) pmap_chr(list(...), function(...) { x = c(...); paste(x[!is.na(x) & nzchar(x)], collapse = "\n") })

# The texts that were embedded, from the tables of an export folder, exactly as SurvAI_Expert/build/store.R
#   embeds them (its embed_sources()): for each vector table, tibble(id, text) in binary id order.
vector_texts <- function(dir) {
  read = function(t) as_tibble(readRDS(file.path(dir, paste0(t, ".rds"))))
  P = read("passages")
  A = read("passage_aliases")
  G = read("formulas")
  G = G[order(G$formula_id, method = "radix"), ] |> distinct(group_id, .keep_all = TRUE) |>
    mutate(at = coalesce(A$passage_id[match(passage_id, A$alias_id)], passage_id),
           description = P$description[match(at, P$passage_id)])
  K = read("code") |> filter(usable)
  by_id = function(id, text) { o = order(id, method = "radix"); tibble(id = id[o], text = text[o]) }
  list(passage_vec = by_id(P$passage_id, join_text(P$heading_path, P$description, P$text)),
       formula_vec = by_id(G$group_id, join_text(G$name, G$symbols, G$description)),
       code_vec = by_id(K$code_id, join_text(K$task, str_replace_all(coalesce(K$functions, ""), ";", " "), K$code)))
}

# The ids, per vector table, that keep the old vectors from being used: only in one export, or with
#   another embedded text, or (new export against the old ids file) out of place. Empty when the old
#   files fit the new export row for row.
vector_differences <- function(new_dir, old_dir) {
  new = vector_texts(new_dir)
  old = vector_texts(old_dir)
  imap(new, function(n, table) {
    o = old[[table]]
    ids = readRDS(file.path(old_dir, paste0(table, "_ids.rds")))
    both = inner_join(n, o, by = "id", suffix = c("_new", "_old"))
    d = c(setdiff(n$id, ids), setdiff(ids, n$id), setdiff(n$id, o$id), setdiff(o$id, n$id),
          both$id[both$text_new != both$text_old])
    if (!length(d) && !identical(n$id, ids)) d = ids[n$id != ids]
    unique(d)
  }) |> keep(function(d) length(d) > 0)
}

# Copies the old vector files into dir: list(rows, dimensions, model) for meta.rds, or NULL (with the
#   reason as a message, ids only) when they cannot be used.
copy_vectors <- function(dir, old_dir = OLD_EXPORT) {
  none = function(...) { message("Export without vectors: ", ...); NULL }
  files = c(paste0(names(MEM_VECTORS), ".f32"), paste0(names(MEM_VECTORS), "_ids.rds"))
  need = file.path(old_dir, c("meta.rds", files, "passages.rds", "passage_aliases.rds", "formulas.rds", "code.rds"))
  if (!all(file.exists(need))) return(none("the old export ", old_dir, " lacks ", paste(basename(need[!file.exists(need)]), collapse = ", ")))
  meta = readRDS(file.path(old_dir, "meta.rds"))
  if (is.null(meta$dimensions)) return(none("the old export has no vectors."))
  diffs = vector_differences(dir, old_dir)
  if (length(diffs)) {
    iwalk(diffs, function(d, table) message(table, ": ", length(d), " id(s) differ: ", paste(d, collapse = ", ")))
    return(none("ids or embedded texts differ from the old export."))
  }
  rows = map_int(set_names(names(MEM_VECTORS)), function(t) length(readRDS(file.path(old_dir, paste0(t, "_ids.rds")))))
  size = file.size(file.path(old_dir, paste0(names(rows), ".f32")))
  if (any(size != rows * meta$dimensions * 4)) return(none("an old vector file has the wrong size."))
  if (!all(file.copy(file.path(old_dir, files), file.path(dir, files)))) stop("A vector file was not copied.", call. = FALSE)
  list(rows = rows, dimensions = meta$dimensions, model = meta$model)
}

# The store's version: md5 over the sorted receipt checksums.
store_version <- function(r) digest::digest(paste(sort(r$checksum, method = "radix"), collapse = ""), algo = "md5", serialize = FALSE)

# Writes the export of an open store to `dir` (export/base). It is made in dir.tmp and swapped in only
#   when complete, so a failure leaves the old export as it was. r: the receipt of this store.
export_memory <- function(con, dir, r, old_dir = OLD_EXPORT) {
  t0 = Sys.time()
  stopifnot(basename(dir) == "base")
  tmp = paste0(dir, ".tmp")
  mem_unlink(tmp)
  dir.create(tmp, recursive = TRUE)
  rows = tryCatch({
    n = imap_int(MEM_COLUMNS, function(cols, table) {
      x = dbGetQuery(con, mem_sql(table))
      saveRDS(x, file.path(tmp, paste0(table, ".rds")))
      nrow(x)
    })
    vec = copy_vectors(tmp, old_dir)
    saveRDS(list(format = MEM_FORMAT, store = basename(dir), source = "build/build.R", rows = as.list(c(n, vec$rows)),
                 dimensions = vec$dimensions, model = vec$model, exported = Sys.time(), version = store_version(r)),
            file.path(tmp, "meta.rds"))
    mem_unlink(paste0(dir, ".old"))
    if (dir.exists(dir) && !file.rename(dir, paste0(dir, ".old"))) stop("Could not move the old export ", dir, " aside.", call. = FALSE)
    if (!file.rename(tmp, dir)) {
      if (dir.exists(paste0(dir, ".old"))) file.rename(paste0(dir, ".old"), dir)
      stop("Could not move the new export into ", dir, ".", call. = FALSE)
    }
    mem_unlink(paste0(dir, ".old"))
    c(n, vec$rows)
  }, error = function(e) { mem_unlink(tmp); stop(e) })
  f = list.files(dir, full.names = TRUE)
  message(sprintf("Export %s: %d files, %d tables, %s, %.1f MB, %.1f s.", dir, length(f), length(rows),
                  if (all(names(MEM_VECTORS) %in% names(rows))) "with vectors" else "no vectors", sum(file.size(f)) / 2^20,
                  as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  invisible(rows)
}

store_main <- function() {
  t0 = Sys.time()
  db = tempfile(fileext = ".duckdb")
  con = store_connect(db, read_only = FALSE)
  on.exit({ dbDisconnect(con, shutdown = TRUE); unlink(c(db, paste0(db, ".wal"))) }, add = TRUE)
  build(con)
  r = receipt(con)
  compare_receipt(r)
  write_csv(r, RECEIPT_CSV, eol = "\n")
  counts = r |> filter(tbl %in% c("docs", "passages", "passage_aliases", "formulas", "code", "code_aliases", "terms")) |>
    select(tbl, source, rows) |> pivot_wider(names_from = tbl, values_from = rows, values_fill = 0L)
  print(as.data.frame(counts))
  message(sprintf("Built in %.1f s.", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  export_memory(con, EXPORT_DIR, r)
}

if (sys.nframe() == 0L) store_main()

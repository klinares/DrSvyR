# data/store/survai.duckdb from data/markdown/ and data/catalog/, two flat folders (with the private
#   side, data/catalog/private_*.csv and data/markdown/private_*.md, when present). No DuckDB
#   extension. The keyword store needs no model and no network; the vectors need the embedding model
#   of the profile (SURVAI_PROFILE, work when unset) and its key, and are added when both are there.
# Run from SurvAI_Expert/:  Rscript --no-init-file build/store.R
# Writes data/catalog/receipt.csv (rows and an md5 checksum per source and table) and compares it
#   with the receipt already there. At its end it also writes the export the in-memory search reads
#   (data/store/mem/full/, or mem/public/ with `public`): .rds files for the tables the searches read,
#   raw 4-byte float vector files and meta.rds. It is written beside the old one and swapped in whole.
# `Rscript --no-init-file build/store.R export` (or `... build/store.R public export`) only exports the
#   store that is already there, opened read only: no build, no receipt, no model call.

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb) })
source("R/retrieve.R")
source("R/embed.R")

CAT_DIR <- "data/catalog"
PRIVATE_PREFIX <- "private_"   # the private side: file names starting with this 
# `Rscript --no-init-file build/store.R public` builds the public store instead: no private_ document,
#   catalog file or alias, written to data/store/survai_public.duckdb for the public profile (app.R).
#   Its vectors come from the same cache, so it costs no embedding call when the full store was built
#   first with the same embed model. Its receipt goes to data/build/ (not in git).
PUBLIC_ONLY <- "public" %in% commandArgs(trailingOnly = TRUE)
EXPORT_ONLY <- "export" %in% commandArgs(trailingOnly = TRUE)
STORE <- if (PUBLIC_ONLY) "data/store/survai_public.duckdb" else "data/store/survai.duckdb"
RECEIPT_CSV <- if (PUBLIC_ONLY) "data/build/receipt_public.csv" else file.path(CAT_DIR, "receipt.csv")
MEM_DIR <- "data/store/mem"   # the export folders full/ and public/ live here, and only the export touches them
EXPORT_DIR <- file.path(MEM_DIR, if (PUBLIC_ONLY) "public" else "full")
MARKER_RX <- "^<!-- page \\d+ -->$"
FENCE_RX <- "^\\s*(?:[-*+]\\s+|\\d+[.)]\\s+)?`{3,}"
CODE_WEIGHTS <- c(task = 2, functions = 2, packages = 1, code = 1)
FORMULA_WEIGHTS <- c(name = 2, symbols = 1)
# Vectors paid for, one file per text, keyed by sha256 of the model id, dimensions and text: a rebuild
#   embeds only what changed. data/build/ is not in git, so vectors are made on each machine.
EMBED_CACHE <- "data/build/embed_cache"

# ---- reading: UTF-8, every \r stripped, so a CRLF checkout builds the same store ----------------------------

read_cat <- function(name) {
  f = c(file.path(CAT_DIR, name), if (!PUBLIC_ONLY) file.path(CAT_DIR, paste0(PRIVATE_PREFIX, name)))
  map(f[file.exists(f)], function(x) read_csv(x, col_types = cols(.default = col_character()), na = character(),
                                              locale = locale(encoding = "UTF-8"), progress = FALSE)) |>
    list_rbind() |> mutate(across(everything(), function(v) str_remove_all(v, "\r")))
}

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

build <- function(con) {
  man = read_cat("manifest.csv")
  present = file.exists(man$markdown)
  if (any(!present)) {
    message("Missing on disk, skipped: ", nrow(man) - sum(present), " documents")
    walk(sort(unique(man$source[!present])), function(s) message("  ", s, ": ", sum(man$source[!present] == s)))
  }
  man = man[present, ]
  if (PUBLIC_ONLY) {
    man = man[!str_starts(basename(man$markdown), fixed(PRIVATE_PREFIX)), ]
    message("Public store: private documents left out; ", nrow(man), " documents.")
  }
  private = man$id[str_starts(basename(man$markdown), fixed(PRIVATE_PREFIX))]
  lines =map(set_names(man$markdown, man$id), read_md)
  docs = man |> mutate(title = map_chr(lines, header_field, "title"), course_title = map_chr(lines, header_field, "course_title"),
                       across(c(pages, characters, equations, code_blocks, problems), as.integer), usd = as.numeric(usd))
  fur = read_cat("furniture.csv") |> filter(doc_id %in% docs$id)
  drop = fur |> transmute(doc_id, n = split_semi(lines)) |> unnest(n) |> mutate(n = as.integer(n))
  drop = split(drop$n, drop$doc_id)

  P = read_cat("passages.csv") |> filter(doc_id %in% docs$id) |>
    mutate(across(c(page_from, page_to, line_from, line_to, chars), as.integer), pages = pages_label(page_from, page_to))
  P$text = pmap_chr(list(P$doc_id, P$line_from, P$line_to), function(d, a, b) slice_text(lines[[d]], a, b, drop[[d]]))
  # duplicates: one row per text (spacing ignored, case kept: R is case-sensitive), a public document's passage kept before a private one's
  P = P |> arrange(doc_id %in% private, passage_id) |> mutate(key = str_squish(text), dup = duplicated(key) & nzchar(key))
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
  # duplicates: one row per code text, a public document's block kept before a private one's. Output blocks
  #   (is_output) stay as they are: short outputs repeat by chance and the code index never looks at them.
  #   Kall keeps every block for the passage-level function terms below.
  Kall = K
  K = K |> arrange(doc_id %in% private, code_id) |>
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

receipt <- function(con) imap(SOURCE_OF, function(src, tbl) dbGetQuery(con, sprintf(paste(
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

# ---- vectors: every passage, formula group and usable code block, from the profile's embed model ------------

# A setting of app.R, read without running app.R: the value of its top-level `name <- ...`.
store_setting <- function(name) {
  hit = Find(function(e) is.call(e) && identical(e[[1]], as.name("<-")) && identical(e[[2]], as.name(name)),
             as.list(parse("app.R", keep.source = FALSE)))
  if (is.null(hit)) stop("app.R has no setting ", name, call. = FALSE)
  eval(hit[[3]], new.env(parent = baseenv()))
}

# list(embed, key, per_minute), or list(why = ...) when there can be no vectors here.
embed_setup <- function() {
  profile = tolower(trimws(Sys.getenv("SURVAI_PROFILE")))
  if (!nzchar(profile)) profile = "work"
  p = store_setting("MODEL_PROFILES")[[profile]]
  if (is.null(p$embed)) return(list(why = paste0("the ", profile, " profile has no embed role")))
  e = c(p$embed[names(p$embed) != "base_url"], list(base_url = p$embed$base_url %||% p$base_url))
  ph = c(placeholders(p[c("base_url", "key_env")]), placeholders(p$embed))
  if (length(ph)) return(list(why = paste0("the ", profile, " profile's ", paste(ph, collapse = ", "), " is not filled in (app.R)")))
  var = p$embed$key_env %||% p$key_env
  if (!nzchar(Sys.getenv(var))) return(list(why = paste0("the environment variable ", var, " is not set")))
  list(embed = e, key = Sys.getenv(var), per_minute = store_setting("EMBED_PER_MINUTE"), profile = profile)
}

join_text <- function(...) pmap_chr(list(...), function(...) { x = c(...); paste(x[!is.na(x) & nzchar(x)], collapse = "\n") })

# The texts to embed: for each vector table, its id column, ids and texts.
embed_sources <- function(con) {
  P = dbGetQuery(con, "SELECT passage_id AS id, heading_path, description, text FROM passages ORDER BY passage_id")
  G = dbGetQuery(con, paste(
    "WITH g AS (SELECT group_id, first(name ORDER BY formula_id) AS name, first(symbols ORDER BY formula_id) AS symbols,",
    "first(passage_id ORDER BY formula_id) AS pid FROM formulas GROUP BY group_id)",
    "SELECT g.group_id AS id, g.name, g.symbols, p.description FROM g LEFT JOIN passage_aliases a ON a.alias_id = g.pid",
    "LEFT JOIN passages p ON p.passage_id = coalesce(a.passage_id, g.pid) ORDER BY g.group_id"))
  K = dbGetQuery(con, "SELECT code_id AS id, task, functions, code FROM code WHERE usable ORDER BY code_id")
  list(passage_vec = list(key = "passage_id", id = P$id, text = join_text(P$heading_path, P$description, P$text)),
       formula_vec = list(key = "group_id", id = G$id, text = join_text(G$name, G$symbols, G$description)),
       code_vec = list(key = "code_id", id = K$id, text = join_text(K$task, str_replace_all(coalesce(K$functions, ""), ";", " "), K$code)))
}

vector_hash <- function(text, e) map_chr(paste(e$id, e$dimensions, text, sep = "\n\u0001\n"), digest::digest, algo = "sha256", serialize = FALSE)
cache_file <- function(hash) file.path(EMBED_CACHE, paste0(hash, ".f32"))
write_vector <- function(v, f) { tmp = paste0(f, ".part"); writeBin(as.numeric(v), tmp, size = 4L); file.rename(tmp, f) }
read_vector <- function(f) readBin(f, "numeric", n = file.size(f) / 4, size = 4L)

# Adds passage_vec, formula_vec, code_vec (FLOAT arrays) and embed_meta to the store. Vectors not in
#   the cache are asked for in batches and cached as each batch arrives, so a stopped run loses nothing.
add_vectors <- function(con, setup) {
  t0 = Sys.time()
  e = setup$embed
  dir.create(EMBED_CACHE, showWarnings = FALSE, recursive = TRUE)
  src = embed_sources(con)
  src = map(src, function(s) { s$hash = vector_hash(embed_input(s$text, e), e); s })
  hash = unlist(map(src, "hash"), use.names = FALSE)
  text = unlist(map(src, "text"), use.names = FALSE)
  need = !duplicated(hash) & !file.exists(cache_file(hash))
  message(sprintf("Vectors (%s): %d texts (%d passages, %d formulas, %d code blocks), %d not in the cache.", e$id, length(hash),
                  length(src$passage_vec$id), length(src$formula_vec$id), length(src$code_vec$id), sum(need)))
  new = hash[need]
  r = if (!any(need)) list(calls = 0L, tokens = 0, usd = 0) else
    embed_texts(text[need], e, setup$key, setup$per_minute, on_batch = function(i, b) {
      walk(seq_along(b$index), function(j) write_vector(b$vectors[j, ], cache_file(new[b$index[j]])))
      if (i %% 25 == 0 || i == b$of) message(sprintf("  call %d of %d, %.0f s", i, b$of, as.numeric(difftime(Sys.time(), t0, units = "secs"))))
    })
  d = length(read_vector(cache_file(hash[1])))
  iwalk(src, function(s, table) {
    x = data.frame(id = s$id)
    x$vec = map(cache_file(s$hash), read_vector)
    dbWriteTable(con, "vec_load", x, overwrite = TRUE, temporary = TRUE)   # not in the file: its space would never be freed
    dbExecute(con, sprintf("CREATE OR REPLACE TABLE %s AS SELECT id AS %s, CAST(vec AS FLOAT[%d]) AS vec FROM vec_load ORDER BY id", table, s$key, d))
    dbExecute(con, "DROP TABLE vec_load")
  })
  dbWriteTable(con, "embed_meta", data.frame(model = e$id, dimensions = d, texts = length(hash), built = format(Sys.Date())), overwrite = TRUE)
  dbExecute(con, "CHECKPOINT")
  sec = as.numeric(difftime(Sys.time(), t0, units = "secs"))
  message(sprintf("Vectors done: %d texts of %d dimensions; %d calls, %.0f tokens, %.0f s, %s.", length(hash), d, r$calls, r$tokens, sec,
                  if (is.na(r$usd)) "cost unknown (no price in app.R)" else sprintf("%.4f USD", r$usd)))
  invisible(list(texts = length(hash), new = sum(need), calls = r$calls, tokens = r$tokens, usd = r$usd, sec = sec, dimensions = d))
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
MEM_CHUNK <- 2000L   # vectors read from the store at a time

mem_sql <- function(table) if (table == "code_functions") "SELECT DISTINCT fn FROM code_functions WHERE fn IS NOT NULL ORDER BY fn" else
  sprintf("SELECT %s FROM %s ORDER BY %s", paste(MEM_COLUMNS[[table]], collapse = ", "), table, MEM_ORDER[[table]])

# Deletes one of the export's own folders (full or public, with .tmp or .old) and nothing else.
mem_unlink <- function(path) {
  stopifnot(basename(sub("[.](tmp|old)$", "", path)) %in% c("full", "public"))
  unlink(path, recursive = TRUE)
}

# One vector table as raw little-endian 4-byte floats, vector after vector, and its ids (by id).
write_vectors <- function(con, table, key, dir, dimensions) {
  ids = dbGetQuery(con, sprintf("SELECT %s AS id FROM %s ORDER BY %s", key, table, key))$id
  out = file(file.path(dir, paste0(table, ".f32")), "wb")
  tryCatch(walk((seq_len(ceiling(length(ids) / MEM_CHUNK)) - 1L) * MEM_CHUNK, function(o) {
    v = dbGetQuery(con, sprintf("SELECT CAST(vec AS DOUBLE[]) AS vec FROM %s ORDER BY %s LIMIT %d OFFSET %d", table, key, MEM_CHUNK, o))$vec
    if (any(lengths(v) != dimensions) || anyNA(unlist(v))) stop(table, ": a vector is not ", dimensions, " numbers", call. = FALSE)
    writeBin(as.numeric(unlist(v)), out, size = 4L, endian = "little")
  }), finally = close(out))
  saveRDS(ids, file.path(dir, paste0(table, "_ids.rds")))
  length(ids)
}

# Writes the export of an open store to `dir` (full or public, the last part of the path). It is made in
#   dir.tmp and swapped in only when complete, so a failure leaves the old export as it was. The public
#   export stops, writing nothing, when the store holds a private document.
export_memory <- function(con, dir, name = basename(dir), source = basename(STORE)) {
  t0 = Sys.time()
  stopifnot(name %in% c("full", "public"), basename(dir) %in% c("full", "public"))
  if (name == "public" && length(store_private_docs(con)))
    stop("The public export stops: the store holds ", length(store_private_docs(con)), " private document(s). Build it with `public`.", call. = FALSE)
  tmp = paste0(dir, ".tmp")
  mem_unlink(tmp)
  dir.create(tmp, recursive = TRUE)
  rows = tryCatch({
    n = imap_int(MEM_COLUMNS, function(cols, table) {
      x = dbGetQuery(con, mem_sql(table))
      saveRDS(x, file.path(tmp, paste0(table, ".rds")))
      nrow(x)
    })
    vec = store_vectors(con)
    nv = if (!is.null(vec)) imap_int(MEM_VECTORS, function(key, table) write_vectors(con, table, key, tmp, vec$dimensions))
    saveRDS(list(format = MEM_FORMAT, store = name, source = source, rows = as.list(c(n, nv)), dimensions = vec$dimensions,
                 model = vec$model, exported = Sys.time()), file.path(tmp, "meta.rds"))
    mem_unlink(paste0(dir, ".old"))
    if (dir.exists(dir) && !file.rename(dir, paste0(dir, ".old"))) stop("Could not move the old export ", dir, " aside.", call. = FALSE)
    if (!file.rename(tmp, dir)) {
      if (dir.exists(paste0(dir, ".old"))) file.rename(paste0(dir, ".old"), dir)
      stop("Could not move the new export into ", dir, ".", call. = FALSE)
    }
    mem_unlink(paste0(dir, ".old"))
    c(n, nv)
  }, error = function(e) { mem_unlink(tmp); stop(e) })
  f = list.files(dir, full.names = TRUE)
  message(sprintf("Export %s: %d files, %d tables, %s, %.1f MB, %.1f s.", dir, length(f), length(rows),
                  if (is.null(store_vectors(con))) "no vectors" else "with vectors", sum(file.size(f)) / 2^20,
                  as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  invisible(rows)
}

store_main <- function() {
  t0 = Sys.time()
  if (EXPORT_ONLY) {
    if (!file.exists(STORE)) stop("The store ", STORE, " is missing: build it first (without `export`).", call. = FALSE)
    con = store_connect(STORE, read_only = TRUE)
    on.exit(dbDisconnect(con, shutdown = TRUE), add = TRUE)
    return(invisible(export_memory(con, EXPORT_DIR)))
  }
  dir.create(dirname(STORE), showWarnings = FALSE, recursive = TRUE)
  unlink(c(STORE, paste0(STORE, ".wal")))
  con = store_connect(STORE, read_only = FALSE)
  on.exit(dbDisconnect(con, shutdown = TRUE), add = TRUE)
  build(con)
  r = receipt(con)
  dbExecute(con, "CHECKPOINT")
  compare_receipt(r)
  write_csv(r, RECEIPT_CSV, eol = "\n")
  counts = r |> filter(tbl %in% c("docs", "passages", "passage_aliases", "formulas", "code", "code_aliases", "terms")) |>
    select(tbl, source, rows) |> pivot_wider(names_from = tbl, values_from = rows, values_fill = 0L)
  print(as.data.frame(counts))
  message(sprintf("Built in %.1f s.", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  setup = embed_setup()
  keyword_only = function(why) message("Keyword-only store (no vectors): ", why, ". To add them, set the key and run build/store.R again.")
  if (!is.null(setup$why)) keyword_only(setup$why) else
    tryCatch(add_vectors(con, setup), error = function(e) keyword_only(conditionMessage(e)))
  message(sprintf("%s is %.1f MB.", STORE, file.size(STORE) / 2^20))
  export_memory(con, EXPORT_DIR)
}

if (sys.nframe() == 0L) store_main()

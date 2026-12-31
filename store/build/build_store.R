# build_store.R: the store built from markdown/ and catalog/. Text is found by marker, never by a
#   stored line number, and the build stops when a passage, a formula or a code block no longer has
#   the hash the catalog records. No model, no key, no embedding.
# Run from inside store/:  Rscript --no-init-file build/build_store.R
# Writes export/base and export/full (the same files as export/base and export/full, which are not
#   touched) and catalog/build_receipt.csv. build/build.R and build/extend.R are used as they are:
#   this file only replaces what they read, so every rule of the build (duplicates, code repair, the
#   keyword index, sections, themes) is the same code.
# What differs in the export: ids are short (D017, D017.p0042, D017.f003, D017.c005, D017.s0004); source
#   is "library" and course is empty on every row (where a document came from is in catalog/provenance.csv
#   only); there are no vectors, because the old ones belong to the old ids and texts.
# After a deliberate edit of a document, run with the argument "rehash" to record the new hashes in
#   catalog/ (the old files are kept beside them with the date); without it a changed text stops the build.

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/library_store.R")   # sources build/build.R; marked_passages(), P_MARK_RX, text_hash()
source("build/extend.R")          # extend_export(); sources build/themes.R and build/sections.R

MD_SRC <- "markdown"
CAT_SRC <- "catalog"
OUT_DIR <- "export"
STORE_SOURCE <- "library"
SHOWN <- 10L   # ids named in a mismatch message

src_csv <- function(name) read_csv(file.path(CAT_SRC, name), col_types = cols(.default = col_character()), na = character(), trim_ws = FALSE,
                                  locale = locale(encoding = "UTF-8"), progress = FALSE) |> mutate(across(everything(), function(v) str_remove_all(v, "\r")))

mismatch <- function(what, ids) if (length(ids)) stop(sprintf("%d %s no longer match the catalog's hash: %s%s. Nothing was built. If the edit is meant, run build/build_store.R rehash.",
                                                              length(ids), what, paste(head(ids, SHOWN), collapse = ", "), if (length(ids) > SHOWN) ", ..." else ""), call. = FALSE)

# Everything the build reads, found by marker and checked against the hashes. rehash = TRUE returns the
#   tables with the hashes of the text as it now is, and checks nothing.
read_sources <- function(rehash = FALSE) {
  pv = src_csv("provenance.csv")
  files = set_names(file.path(MD_SRC, paste0(pv$doc, ".md")), pv$doc)
  gone = files[!file.exists(files)]
  if (length(gone)) stop("Missing on disk: ", paste(gone, collapse = ", "), call. = FALSE)
  raw = map(files, function(f) str_remove(readLines(f, warn = FALSE, encoding = "UTF-8"), "\r$"))   # hashes of formulas and code are of the lines as written
  lines = map(raw, fix_fences)                                                                     # what the build reads (read_md)
  head_of = function(field) map_chr(raw, header_field, field)
  if (!identical(unname(head_of("id")), pv$doc)) stop("A document's header id is not its file name.", call. = FALSE)

  marks = imap(raw, function(l, d) { at = which(str_detect(l, P_MARK_RX)); tibble(doc_id = d, pid = str_match(l[at], P_MARK_RX)[, 2], line_from = at + 1L, line_to = c(at[-1] - 1L, length(l))) }) |> list_rbind()
  P = src_csv("passages.csv")
  if (anyDuplicated(marks$pid)) stop("A passage marker is there twice: ", paste(head(marks$pid[duplicated(marks$pid)], SHOWN), collapse = ", "), call. = FALSE)
  lost = setdiff(P$pid, marks$pid); extra = setdiff(marks$pid, P$pid)
  if (length(lost) || length(extra)) stop(sprintf("Markers and catalog do not agree: %d passages of the catalog have no marker (%s), %d markers name no passage (%s).",
                                                  length(lost), paste(head(lost, SHOWN), collapse = ", "), length(extra), paste(head(extra, SHOWN), collapse = ", ")), call. = FALSE)
  P = P |> left_join(marks |> select(pid, line_from, line_to), by = "pid")
  if (any(P$doc != str_sub(P$pid, 1L, 4L)) || any(P$doc != marks$doc_id[match(P$pid, marks$pid)])) stop("A passage's marker is in another document than the catalog says.", call. = FALSE)
  P$text_now = pmap_chr(list(P$doc, P$line_from, P$line_to), function(d, a, b) if (b >= a) slice_text(lines[[d]], a, b, integer()) else "")
  now_p = unname(text_hash(P$text_now))

  place = function(X) {
    start = coalesce(marks$line_from[match(X$pid, marks$pid)] - 1L, 0L) + as.integer(X$offset)   # no passage: counted from the top of the file
    X |> mutate(line_from = start, line_to = start + as.integer(lines) - 1L,
                hash_now = unname(text_hash(pmap_chr(list(doc, line_from, line_to), function(d, a, b) paste(raw[[d]][a:b], collapse = "\n")))))
  }
  Fm = place(src_csv("formulas.csv")); K = place(src_csv("code.csv"))
  if (!rehash) {
    mismatch("passages", P$pid[now_p != P$hash])
    mismatch("formulas", Fm$fid[is.na(Fm$hash_now) | Fm$hash_now != Fm$hash])
    mismatch("code blocks", K$cid[is.na(K$hash_now) | K$hash_now != K$hash])
  }
  chr = function(x) mutate(x, across(everything(), as.character))
  list(
    hashes = list(passages = now_p, formulas = Fm$hash_now, code = K$hash_now),
    lines = lines,
    manifest = tibble(id = pv$doc, source = STORE_SOURCE, course = "", doc_type = unname(head_of("doc_type")), pages = pv$pages, characters = as.character(map_int(raw, function(l) sum(nchar(l)))),
                      equations = as.character(tabulate(match(Fm$doc, pv$doc), nrow(pv))), code_blocks = as.character(tabulate(match(K$doc, pv$doc), nrow(pv))),
                      problems = "0", usd = "0", sha256 = pv$sha256, original = "", markdown = unname(files), title = unname(head_of("title"))),
    passages = P |> transmute(passage_id = pid, doc_id = doc, source = STORE_SOURCE, course = "", doc_type = "", heading_path, page_from, page_to, line_from, line_to, chars, description,
                              tse, stage, design, kind, topic, topic_free) |> chr(),
    formulas = Fm |> transmute(formula_id = fid, passage_id = pid, doc_id = doc, source = STORE_SOURCE, page, line_from, line_to, latex, eq_number, latex_norm, group_id, f_model,
                               name, role, f_design, f_tse, general, symbols, condition) |> chr(),
    code = K |> transmute(code_id = cid, passage_id = pid, doc_id = doc, source = STORE_SOURCE, language, line_from, line_to, page, is_output, parses, packages, functions, task) |> chr(),
    furniture = tibble(doc_id = character(), source = character(), kind = character(), text = character(), norm = character(), pages_with = character(),
                       pages_total = character(), share = character(), lines = character()),
    vocabulary = src_csv("vocabulary.csv"))
}

# build() of build/build.R reads through these four; here they hand it the tables of read_sources().
install_sources <- function(v) {
  tables = list("manifest.csv" = v$manifest, "passages.csv" = v$passages, "formulas.csv" = v$formulas, "code.csv" = v$code,
                "furniture.csv" = v$furniture, "vocabulary.csv" = v$vocabulary)
  assign("read_cat", function(name) tables[[name]] %||% stop("build_store has no table ", name, call. = FALSE), envir = globalenv())
  assign("read_docs", function(man) v$lines[man$id], envir = globalenv())
  assign("docs_table", function(man, lines) man |> mutate(course_title = "", across(c(pages, characters, equations, code_blocks, problems), as.integer), usd = as.numeric(usd)),
         envir = globalenv())
}

rehash_sources <- function() {
  v = read_sources(rehash = TRUE)
  stamp = format(Sys.time(), "%Y%m%d_%H%M%S")
  walk2(c("passages.csv", "formulas.csv", "code.csv"), v$hashes, function(f, h) {
    x = src_csv(f)
    changed = sum(x$hash != h)
    if (!changed) return(message(f, ": no hash changed."))
    file.copy(file.path(CAT_SRC, f), file.path(CAT_SRC, sub("[.]csv$", paste0("_before_", stamp, ".csv"), f)))
    write_csv(mutate(x, hash = h), file.path(CAT_SRC, f), eol = "\n", na = "")
    message(f, ": ", changed, " hash(es) recorded anew; the file as it was is kept beside it.")
  })
}

build_main <- function() {
  t0 = Sys.time()
  v = read_sources()
  message(sprintf("Read by marker: %d documents, %d passages, %d formulas, %d code blocks; every hash holds.",
                  nrow(v$manifest), nrow(v$passages), nrow(v$formulas), nrow(v$code)))
  install_sources(v)
  db = tempfile(fileext = ".duckdb")
  con = store_connect(db, read_only = FALSE)
  on.exit({ dbDisconnect(con, shutdown = TRUE); unlink(c(db, paste0(db, ".wal"))) }, add = TRUE)
  build(con)
  r = receipt(con, map(SOURCE_OF, function(x) "'all'"))
  write_csv(r, file.path(CAT_SRC, "build_receipt.csv"), eol = "\n")
  dir.create(OUT_DIR, showWarnings = FALSE)
  export_memory(con, file.path(OUT_DIR, "base"), r, old_dir = file.path(OUT_DIR, "none"))   # no old export to take vectors from
  man = tempfile(fileext = ".csv")
  write_csv(v$manifest |> select(id, doc_type), man)
  assign("MANIFEST_CSV", man, envir = globalenv())
  extend_export(file.path(OUT_DIR, "base"), file.path(OUT_DIR, "full"))
  message(sprintf("Built in %.0f s.", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
}

if (sys.nframe() == 0L) {
  if (identical(commandArgs(trailingOnly = TRUE), "rehash")) rehash_sources() else build_main()
}

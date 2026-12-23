# Run from inside store/, after build/build.R:  Rscript --no-init-file tests/test_base.R
# export/base/ against the old store (../SurvAI_Expert, only read): the receipt, the ids, the vector
#   files and the keyword baseline. No model, no embedding. Prints counts and ids, never passage text.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/build.R")   # definitions only here: it attaches DBI and duckdb and sources R/retrieve.R
walk(c("R/memory.R", "R/embed.R", "tests/score.R"), source)

# Two differences from the old docs table are expected, and no other:
#   1. the markdown path (markdown/<name without private_> instead of the old data/ path);
#   2. `original` of these six documents. Commit 8837806 (22 December 2026) took private_ off their PDF names
#      in the manifest after the old store and its receipt were built, so the old receipt still has the prefix.
RENAMED <- str_c("added/", c("2605.19229v1", "AI_for_Survey_Design_Fuchs_Haensch_Weber", "BuskirkFedCASIC2025Public",
                             "Do_LLMs_Ask_the_Right_Questions_Evaluating_GPT-Generated",
                             "Evaluating_Unedited_AI-Generated_Psychometric_Scales", "llms_for_pretesting"))

OLD <- "../SurvAI_Expert"
OLD_STORE <- file.path(OLD, "data/store")
# A one-time migration guard: the two old DuckDB files as they were on 22 December 2026, before the first run of
#   build/build.R (bytes, and the modification time in seconds since 1970). It shows that the migration left
#   them alone. It fails on a copy, a fresh checkout or a rebuild of the old store; remove it, with its check
#   at the end of this file, once the old store is retired.
OLD_DB <- tibble(file = c("survai.duckdb", "survai_public.duckdb"), size = c(163852288, 141570048),
                 mtime = c(1796690148, 1796958432))

ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)
chr_csv <- function(path, types = cols(.default = col_character()))
  read_csv(path, col_types = types, na = character(), locale = locale(encoding = "UTF-8"), progress = FALSE) |>
    mutate(across(where(is.character), function(v) str_remove_all(v, "\r"))) |> select(everything())

# ---- receipt ------------------------------------------------------------------------------------------------

new <- chr_csv(RECEIPT_CSV, "ccic")
old <- chr_csv(file.path(OLD, "data/catalog/receipt.csv"), "ccic")
both <- full_join(old, new, by = c("tbl", "source"), suffix = c("_old", "_new"), relationship = "one-to-one")
differs <- both |> filter(is.na(rows_old) | is.na(rows_new) | rows_old != rows_new |
                            (tbl != "docs" & checksum_old != checksum_new))
if (nrow(differs)) print(as.data.frame(differs), row.names = FALSE)
check(nrow(differs) == 0, "receipt: ", nrow(both), " table and source rows, same rows everywhere and same checksum outside docs")

# docs: rebuild the table as build.R does, then undo the two expected differences. The first checksum must be
#   the new receipt's (so this is the table that was built), the second the old receipt's, for every source.
docs_receipt <- function(docs) {
  db = tempfile(fileext = ".duckdb")
  con = store_connect(db, read_only = FALSE)
  on.exit({ dbDisconnect(con, shutdown = TRUE); unlink(c(db, paste0(db, ".wal"))) })
  dbWriteTable(con, "docs", as.data.frame(docs))
  receipt(con, SOURCE_OF["docs"]) |> arrange(source) |> as.data.frame()
}
of_docs <- function(r) r |> filter(tbl == "docs") |> arrange(source) |> as.data.frame()

man <- read_cat("manifest.csv")
docs <- docs_table(man, read_docs(man))
old_man <- chr_csv(file.path(OLD, "data/catalog/manifest.csv"))
old_path <- old_man$markdown[match(docs$id, old_man$id)]
check(!anyNA(old_path) && nrow(docs) == nrow(old_man), "docs: the ", nrow(docs), " ids of the old manifest")
check(identical(docs$markdown, str_c("markdown/", str_remove(basename(old_path), "^private_"))),
      "docs: each markdown path is markdown/<old file name without private_>")
check(isTRUE(all.equal(docs_receipt(docs), of_docs(new))), "docs: the rebuilt table has the new receipt's checksums")
added_private <- docs$id[docs$source == "added" & str_starts(basename(old_path), "private_")]
check(setequal(added_private, RENAMED) && !any(str_starts(docs$original[docs$id %in% RENAMED], "private_")),
      "docs: the added documents that had private_ are exactly the ", length(RENAMED), " renamed in commit 8837806")
restored <- docs_receipt(mutate(docs, markdown = old_path,
                                original = if_else(id %in% RENAMED, str_c("private_", original), original)))
unexplained <- full_join(of_docs(old), restored, by = c("tbl", "source"), suffix = c("_old", "_restored")) |>
  filter(is.na(rows_old) | is.na(rows_restored) | rows_old != rows_restored | checksum_old != checksum_restored)
if (nrow(unexplained)) print(as.data.frame(unexplained), row.names = FALSE)
check(nrow(unexplained) == 0, "docs: with the old markdown path and, for those six only, private_ on `original`, ",
      "it has the old receipt's checksums in every source")

# ---- the export ---------------------------------------------------------------------------------------------

store <- memory_store("export/base")
old_dir <- file.path(OLD_STORE, "mem/full")
old_store <- memory_store(old_dir)
check(nrow(store$t$passages) == 10214L, "memory_store('export/base') loads with 10,214 passages")
check(!is.null(store$vec) && all(MEMORY_VECTORS %in% names(store$vec)), "it has passage, formula and code vectors")
check(identical(store$meta$format, 1L) && identical(store$meta$model, old_store$meta$model) &&
        identical(store$meta$dimensions, old_store$meta$dimensions), "format 1, model and dimensions of the old export")
check(identical(store$meta$version, store_version(new)) && str_detect(store$meta$version, "^[0-9a-f]{32}$"),
      "meta.rds version is the md5 over the sorted receipt checksums")

ids <- list(passages = "passage_id", passage_aliases = "alias_id", formulas = c("formula_id", "group_id"), code = "code_id")
iwalk(ids, function(cols, t) walk(cols, function(col)
  check(identical(store$t[[t]][[col]], old_store$t[[t]][[col]]),
        t, "$", col, ": ", length(unique(store$t[[t]][[col]])), " ids, equal to the old export's")))
check(identical(names(store$t), names(old_store$t)) && identical(map(store$t, names), map(old_store$t, names)),
      "the same tables and columns as the old export")

# Every exported table (and the vector id lists) as R objects; of docs, all but the markdown path.
rds_files <- function(dir) setdiff(sort(list.files(dir, pattern = "[.]rds$"), method = "radix"), "meta.rds")
check(identical(rds_files("export/base"), rds_files(old_dir)), "the same .rds files as the old export")
unequal <- discard(rds_files("export/base"), function(f) {
  x = map(c("export/base", old_dir), function(d) readRDS(file.path(d, f)))
  if (f == "docs.rds") x = map(x, function(t) select(t, -markdown))
  identical(x[[1]], x[[2]])
})
check(length(unequal) == 0, "all ", length(rds_files("export/base")), " are identical() to the old export's, docs without markdown",
      if (length(unequal)) paste0("; not equal: ", paste(unequal, collapse = ", ")))

vec_files <- c(paste0(MEMORY_VECTORS, ".f32"), paste0(MEMORY_VECTORS, "_ids.rds"))
check(identical(unname(tools::md5sum(file.path("export/base", vec_files))), unname(tools::md5sum(file.path(old_dir, vec_files)))),
      "the ", length(vec_files), " vector files are byte copies of the old ones")
check(length(vector_differences("export/base", old_dir)) == 0, "every embedded text is the same as in the old export")

# ---- keyword baseline ---------------------------------------------------------------------------------------

MODEL_PROFILE <- "test"
RETRIEVAL_MODE <- "keyword"
RERANK <- FALSE
g <- gold_questions("tests/gold.csv", store$t$docs$id)
of <- docs_of(store)
res <- g |> mutate(rank = map2_int(question, doc_id, function(q, doc) {
  r = search_library(store, q, k = DEPTH, mode = "keyword", rerank = FALSE, key = "", profile = "test")
  first_rank(r$passages$passage_id, doc, of)
}))
out <- bind_rows(metrics(res) |> mutate(set = "all", .before = 1),
                 split(res, res$kind) |> map(metrics) |> list_rbind(names_to = "set"))
tmp <- tempfile(fileext = ".csv")
write_csv(out, tmp)
print(as.data.frame(mutate(out, across(c(hit1, hit5, hit10, mrr), function(x) round(x, 3)))), row.names = FALSE)
check(identical(readLines(tmp), readLines("tests/baseline_keyword.csv")), "metrics on export/base equal baseline_keyword.csv exactly")

# ---- the old stores -----------------------------------------------------------------------------------------

info <- file.info(file.path(OLD_STORE, OLD_DB$file))
check(identical(as.numeric(info$size), OLD_DB$size) && identical(floor(as.numeric(info$mtime)), OLD_DB$mtime),
      "the two old .duckdb files keep their size and timestamp")
message("All checks passed.")

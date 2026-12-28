# Run from inside store/, after build/build.R:  Rscript --no-init-file tests/test_base.R
# export/base/: the receipt, the ids, the vectors and the keyword baseline. No model, no embedding. Prints counts and ids, never passage text.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/build.R")   # definitions only here: it attaches DBI and duckdb and sources R/retrieve.R
walk(c("R/memory.R", "R/embed.R", "tests/score.R"), source)

ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)
chr_csv <- function(path, types = cols(.default = col_character()))
  read_csv(path, col_types = types, na = character(), locale = locale(encoding = "UTF-8"), progress = FALSE) |>
    mutate(across(where(is.character), function(v) str_remove_all(v, "\r"))) |> select(everything())

# ---- receipt ------------------------------------------------------------------------------------------------

new <- chr_csv(RECEIPT_CSV, "ccic")

# docs: rebuild the table as build.R does; its checksums must be the receipt's, for every source.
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
check(nrow(docs) == 473L && !anyDuplicated(docs$id), "docs: 473 documents, ids distinct")
check(all(file.exists(docs$markdown)) && all(str_starts(docs$markdown, "markdown/")),
      "docs: every markdown path is a file in markdown/")
check(isTRUE(all.equal(docs_receipt(docs), of_docs(new))), "docs: the rebuilt table has the receipt's checksums")

# ---- the export ---------------------------------------------------------------------------------------------

store <- memory_store("export/base")
check(nrow(store$t$passages) == 10214L, "memory_store('export/base') loads with 10,214 passages")
check(!is.null(store$vec) && all(MEMORY_VECTORS %in% names(store$vec)), "it has passage, formula and code vectors")
check(identical(store$meta$format, 1L) && is.character(store$meta$model) && nzchar(store$meta$model) &&
        store$meta$dimensions > 0, "format 1, with the model and dimensions of its vectors")
check(identical(store$meta$version, store_version(new)) && str_detect(store$meta$version, "^[0-9a-f]{32}$"),
      "meta.rds version is the md5 over the sorted receipt checksums")
ids <- list(passages = "passage_id", passage_aliases = "alias_id", formulas = "formula_id", code = "code_id")
iwalk(ids, function(col, t) check(!anyNA(store$t[[t]][[col]]) && !anyDuplicated(store$t[[t]][[col]]),
                                  t, "$", col, ": ", length(store$t[[t]][[col]]), " ids, none missing, none twice"))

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

message("All checks passed.")

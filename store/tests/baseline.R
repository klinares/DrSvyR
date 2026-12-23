# Run from inside store/: Rscript --no-init-file tests/baseline.R [export folder]
# The keyword-only baseline of the copied search code, before any change to retrieval: no model, no
#   embedding, no DuckDB. Writes tests/baseline_keyword.csv, one row per set of questions.
# Limits: the questions were written from the documents, the field weights were tuned on half of them,
#   and labels are at document level only.

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(stringr)
  library(tibble)
  library(readr)
})

OLD <- "../SurvAI_Expert"
COPIED <- c("R/retrieve.R", "R/memory.R", "R/embed.R", "tests/gold.csv")

# The copies must be the originals, byte for byte.
same = unname(tools::md5sum(COPIED)) == unname(tools::md5sum(file.path(OLD, COPIED)))
if (!all(same %in% TRUE)) stop("Not the same file as in ", OLD, ": ", paste(COPIED[!(same %in% TRUE)], collapse = ", "))
message("ok  ", length(COPIED), " copied files have the md5 of their originals")

walk(c("R/retrieve.R", "R/memory.R", "R/embed.R", "tests/score.R"), source)
MODEL_PROFILE <- "test"
RETRIEVAL_MODE <- "keyword"
RERANK <- FALSE

args = commandArgs(trailingOnly = TRUE)
export = if (length(args)) args[1] else file.path(OLD, "data/store/mem/full")
store = memory_store(export)
g = gold_questions("tests/gold.csv", store$t$docs$id)
of = docs_of(store)

res = g |> mutate(rank = map2_int(question, doc_id, function(q, doc) {
  r = search_library(store, q, k = DEPTH, mode = "keyword", rerank = FALSE, key = "", profile = "test")
  first_rank(r$passages$passage_id, doc, of)
}))

out = bind_rows(
  metrics(res) |> mutate(set = "all", .before = 1),
  split(res, res$kind) |> map(metrics) |> list_rbind(names_to = "set")
)
write_csv(out, "tests/baseline_keyword.csv")
print(as.data.frame(mutate(out, across(c(hit1, hit5, hit10, mrr), function(x) round(x, 3)))), row.names = FALSE)

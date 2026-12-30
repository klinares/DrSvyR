# Run from inside store/, after build/export_e5.R:  Rscript --no-init-file tests/score_export_e5.R
# The e5 export (export_v2_e5/full) under the current search, on the gold questions: by keyword, by the
#   app's own hybrid (keyword runs weigh KEYWORD_WEIGHT against 1 for a vector run), and by vectors alone.
# The questions' vectors are read from cache/build/e5_large_v2/questions.f32 (made on this machine with
#   the "query: " prefix): no model is called, no key is read. search_vectors() is replaced here, and
#   only here, by a lookup in that file.
# Limits: those of tests/score.R (a hit is the right document; 103 questions written from the documents).
#   The rows with another keyword weight are a look at the range, on the same questions: not a tuning.

suppressPackageStartupMessages(library(tidyverse))
stopifnot("run from inside store/" = basename(getwd()) == "store")
walk(c("R/retrieve.R", "R/memory.R", "R/embed.R", "tests/score.R"), source)
MODEL_PROFILE <- "test"; RETRIEVAL_MODE <- "keyword"; RERANK <- FALSE
STEM <- "cache/build/e5_large_v2/questions"

store <- memory_store("export_v2_e5/full")
pv <- read_csv("catalog_v2/provenance.csv", show_col_types = FALSE)
g <- gold_questions("tests/gold.csv", pv$legacy_id)
qs <- read_csv(paste0(STEM, ".csv"), col_types = "ic", progress = FALSE, trim_ws = FALSE, na = character())
qm <- jsonlite::fromJSON(paste0(STEM, ".json"))
stopifnot(qm$model == store$meta$model, qm$dimensions == store$meta$dimensions, qm$prefix == store$meta$embedding$query_prefix)
qv <- matrix(readBin(paste0(STEM, ".f32"), "numeric", n = qm$rows * qm$dimensions, size = 4L, endian = "little"), ncol = qm$dimensions, byrow = TRUE)
search_vectors <- function(con, texts, mode, profile, key) {
  if (identical(mode, "keyword")) return(list(v = NULL, mode = "keyword", note = NULL, usd = 0))
  i = match(texts, qs$text)
  stopifnot(!anyNA(i))
  list(v = set_names(map(i, function(j) qv[j, ]), texts), mode = mode, note = NULL, usd = 0)
}

x <- bind_rows(tibble(passage_id = store$t$passages$passage_id, doc_id = store$t$passages$doc_id),
               tibble(passage_id = store$t$passage_aliases$passage_id, doc_id = str_sub(store$t$passage_aliases$alias_id, 1L, 4L))) |> distinct()
of <- split(x$doc_id, x$passage_id)
run <- function(name, mode, weight = KEYWORD_WEIGHT) {
  old = KEYWORD_WEIGHT
  KEYWORD_WEIGHT <<- weight
  on.exit(KEYWORD_WEIGHT <<- old)
  metrics(g |> mutate(rank = map2_int(question, doc_id, function(q, d)
    first_rank(search_library(store, q, k = DEPTH, mode = mode, rerank = FALSE, key = "", profile = "test")$passages$passage_id, pv$doc[match(d, pv$legacy_id)], of)))) |>
    mutate(search = name, keyword_weight = if (mode == "hybrid") weight else NA_real_, .before = 1)
}
out <- bind_rows(run("keyword (the app today)", "keyword"),
                 run("hybrid, the app's weights", "hybrid"),
                 run("hybrid, keyword weight 2", "hybrid", 2),
                 run("hybrid, keyword weight 1", "hybrid", 1),
                 run("e5 vectors alone", "vector")) |>
  mutate(model = store$meta$model, vectors = length(store$vec$passage_vec$ids), cut_at_limit = store$meta$embedding$cut_at_limit)
write_csv(out, "tests/score_export_e5.csv", eol = "\n")
print(as.data.frame(mutate(out, across(c(hit1, hit5, hit10, mrr), function(v) round(v, 3)))), row.names = FALSE)

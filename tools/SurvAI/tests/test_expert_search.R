# test_expert_search.R: the gold set. KEYWORD search over data/store, with no re-ranking, no key and no
# model: what search_library() does when ExpeRt has neither. The measuring is store/tests/score.R's,
# read where it lies; tests/gold.csv is a copy of store/tests/gold.csv. Limits: the questions were
# written from the documents, the field weights were tuned on half of them, and labels are at document
# level only. The store's ids and titles are not printed.
# Run from inside SurvAI/:  Rscript --no-init-file tests/test_expert_search.R

Sys.unsetenv(c("SURVAI_PROFILE", "ANTHROPIC_API_KEY", "OPENROUTER_API_KEY", "SURVAI_EMBED_API_KEY", "SURVAI_WORK_API_KEY"))
source("tests/load.R")
suppressPackageStartupMessages(library(readr))
sys.source("../../store/tests/score.R", envir = globalenv())

store <- store_open("data/store")
# gold.csv names a document as it was named before the library's ids became short; the store's own
# list (../../store/catalog/provenance.csv, never copied into the app) says which document that is now.
named <- read_csv("../../store/catalog/provenance.csv", col_types = cols(.default = col_character()), progress = FALSE)
g <- suppressMessages(gold_questions("tests/gold.csv", named$legacy_id)) |>
  mutate(doc_id = named$doc[match(doc_id, named$legacy_id)])
ok("every gold document is in the store", all(g$doc_id %in% store$t$docs$id))
of <- docs_of(store) |> map(function(d) str_remove(d, "[.][^.]*$"))   # an alias id is <document>.<part>
ranks <- map2_int(g$question, g$doc_id, function(q, doc) {
  r <- search_library(store, q, k = DEPTH, mode = "keyword", rerank = FALSE, key = "", profile = "home")
  first_rank(r$passages$passage_id, doc, of)
})
m <- metrics(tibble(rank = ranks))
cat(sprintf("KEYWORD search, no re-ranking: n %d  hit@1 %.3f  hit@5 %.3f  hit@10 %.3f  MRR %.3f\n",
            m$n, m$hit1, m$hit5, m$hit10, m$mrr))

same <- function(x, expected) identical(sprintf("%.3f", x), expected)
ok("tests/gold.csv is store/tests/gold.csv", tools::md5sum("tests/gold.csv")[[1]] == tools::md5sum("../../store/tests/gold.csv")[[1]])
ok("103 questions", m$n == 103L)
ok("hit@1 0.602", same(m$hit1, "0.602"))
ok("hit@5 0.816", same(m$hit5, "0.816"))
ok("hit@10 0.932", same(m$hit10, "0.932"))
ok("MRR 0.710", same(m$mrr, "0.710"))

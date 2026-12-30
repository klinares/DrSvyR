# Run from inside store/, after build/library_store.R:  Rscript --no-init-file tests/score_library.R [slice|all]
# The ragnar stores (keyword search, no model) against the current keyword search, on the gold questions
#   whose document is in the set, at document level as tests/score.R scores. Both sides keep at most
#   PER_DOC passages of a document, as search_library() does. Writes tests/score_library_<set>.csv.
# Limits, beyond those of tests/score.R: with 20 documents in the slice a document is easy to find,
#   so the slice's numbers say little; the "all" set is the test of the gate.

suppressPackageStartupMessages({ library(tidyverse); library(DBI) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/library_store.R")   # definitions; sources build/build.R and R/retrieve.R
walk(c("R/memory.R", "R/embed.R", "tests/score.R"), source)
MODEL_PROFILE <- "test"; RETRIEVAL_MODE <- "keyword"; RERANK <- FALSE

args <- commandArgs(trailingOnly = TRUE)
SET <- if (length(args)) args[1] else "slice"
DIR <- file.path("library", SET)
ids <- read_csv("library/ids.csv", col_types = "cc", progress = FALSE)
prov <- read_csv(file.path(DIR, "provenance.csv"), show_col_types = FALSE)
legacy_pid <- function(pid) sprintf("%s#p%s", ids$doc_id[match(str_sub(pid, 1L, 4L), ids$doc)], str_sub(pid, 7L))

# The current search over the set's documents only: the passage index cut to them, its statistics made again.
full <- memory_store("export/full")
subset_store <- function(store, docs) {
  keep = store$t$passages$passage_id[store$t$passages$doc_id %in% docs]
  terms = store$t$terms |> filter(passage_id %in% keep)
  len = store$t$passage_len |> filter(passage_id %in% keep)
  stats = terms |> count(term, name = "df") |> mutate(idf = log(1 + (nrow(len) - df + 0.5) / (df + 0.5))) |> arrange_binary("term")
  store$index$passage = mem_index(terms, stats, len, "passage_id")
  store
}
current <- if (SET == "all") full else subset_store(full, prov$legacy_id)
g <- gold_questions("tests/gold.csv", prov$legacy_id)
of <- docs_of(full)

cap_docs <- function(pids) { d = str_remove(pids, "#[^#]*$"); pids[ave(seq_along(d), d, FUN = seq_along) <= PER_DOC] }
rank_current <- function(q, doc) first_rank(search_library(current, q, k = DEPTH, mode = "keyword", rerank = FALSE, key = "", profile = "test")$passages$passage_id, doc, of)
rank_ragnar <- function(st, q, doc, b, filter_passages = FALSE) {
  hit = if (filter_passages) ragnar::ragnar_retrieve_bm25(st, q, top_k = DEPTH * 4L, b = b, filter = what == "passage") else
    ragnar::ragnar_retrieve_bm25(st, q, top_k = DEPTH * 4L, b = b)
  pid = if (filter_passages) hit$id else hit$pid
  first_rank(head(cap_docs(legacy_pid(unique(pid))), DEPTH), doc, of)
}
score <- function(name, f) { message(name); metrics(g |> mutate(rank = map2_int(question, doc_id, f))) |> mutate(search = name, .before = 1) }

open <- function(file) ragnar::ragnar_store_connect(file.path(DIR, file), read_only = TRUE)
st <- open("passages.duckdb"); pieces <- open("pieces.duckdb"); flat <- open("flat.duckdb")

# The passages store made again with the topics written five times into each chunk's context.
t <- library_tables(prov$doc, read_csv("catalog_v2/passages.csv", col_types = cols(.default = col_character()), na = character(), progress = FALSE))
checked <- set_names(prov$checked, prov$doc)
tmp <- tempfile(fileext = ".duckdb")
st5 <- store_passages(tmp, t, passage_context(t, topic_times = 5L), checked)

out <- bind_rows(
  score("current keyword search", rank_current),
  score("ragnar v2, one chunk per passage, b 0.75 (its default)", function(q, d) rank_ragnar(st, q, d, 0.75)),
  score("ragnar v2, one chunk per passage, b 0.3", function(q, d) rank_ragnar(st, q, d, 0.3)),
  score("ragnar v2, passages, topics written 5 times, b 0.3", function(q, d) rank_ragnar(st5, q, d, 0.3)),
  score("ragnar v2, pieces of 1,600 characters, b 0.3", function(q, d) rank_ragnar(pieces, q, d, 0.3)),
  score("ragnar v1, flat rows (passages only), b 0.3", function(q, d) rank_ragnar(flat, q, d, 0.3, TRUE))) |>
  mutate(set = SET, documents = nrow(prov), .before = 1)
walk(list(st, pieces, flat, st5), function(s) dbDisconnect(s@con, shutdown = TRUE))
unlink(tmp)
write_csv(out, sprintf("tests/score_library_%s.csv", SET), eol = "\n")
print(as.data.frame(mutate(out, across(c(hit1, hit5, hit10, mrr), function(x) round(x, 3)))), row.names = FALSE)

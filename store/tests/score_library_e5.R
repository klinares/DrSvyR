# Run from inside store/, after build/library_store.R all:
#   Rscript --no-init-file tests/score_library_e5.R export     writes the texts to embed (pieces and gold questions)
#   python build/embed_e5_local.py cache/build/e5_large_v2/pieces.csv cache/build/e5_large_v2/pieces passage
#   python build/embed_e5_local.py cache/build/e5_large_v2/questions.csv cache/build/e5_large_v2/questions query
#   Rscript --no-init-file tests/score_library_e5.R            scores, writes tests/score_library_e5.csv
# The gate: ragnar replaces the current search only when it scores no lower on tests/gold.csv. Here ragnar's
#   keyword search is joined with e5 vectors (intfloat/e5-large-v2, made on this machine, no paid call).
# A piece is a cut of about 1,600 characters of a document (markdown_chunk), embedded with the headings
#   above it; it counts for the passage that holds its middle. Lists are joined by reciprocal rank
#   (1 / (60 + rank)), then at most two passages per document are kept, as the current search does.
# Limits: those of tests/score.R (a hit is the right document, not the right passage; 103 questions).

suppressPackageStartupMessages({ library(tidyverse); library(DBI) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/library_store.R")
walk(c("R/memory.R", "R/embed.R", "tests/score.R"), source)
MODEL_PROFILE <- "test"; RETRIEVAL_MODE <- "keyword"; RERANK <- FALSE
DIR <- "library/all"; OUT <- "cache/build/e5_large_v2"; DIM <- 1024L; JOIN_K <- 60
prov <- read_csv(file.path(DIR, "provenance.csv"), show_col_types = FALSE)
g <- gold_questions("tests/gold.csv", prov$legacy_id)

if (identical(commandArgs(trailingOnly = TRUE), "export")) {
  dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
  con <- dbConnect(duckdb::duckdb(), file.path(DIR, "pieces.duckdb"), read_only = TRUE)
  ch <- dbGetQuery(con, "select chunk_id, pid, context, text from chunks order by chunk_id") |> as_tibble()
  dbDisconnect(con, shutdown = TRUE)
  write_csv(ch |> transmute(id = chunk_id, pid, text = if_else(is.na(context) | !nzchar(context), text, paste(context, text, sep = "\n"))), file.path(OUT, "pieces.csv"), eol = "\n")
  write_csv(tibble(id = seq_len(n_distinct(g$question)), text = unique(g$question)), file.path(OUT, "questions.csv"), eol = "\n")
  message(nrow(ch), " pieces and ", n_distinct(g$question), " questions written to ", OUT)
  quit(save = "no")
}

vectors <- function(stem) {
  meta = jsonlite::fromJSON(paste0(stem, ".json"))
  stopifnot(meta$dimensions == DIM)
  list(v = matrix(readBin(paste0(stem, ".f32"), "numeric", n = meta$rows * DIM, size = 4L), ncol = DIM, byrow = TRUE), meta = meta)
}
pv <- vectors(file.path(OUT, "pieces")); qv <- vectors(file.path(OUT, "questions"))
pieces <- read_csv(file.path(OUT, "pieces.csv"), col_types = "icc", progress = FALSE)
questions <- read_csv(file.path(OUT, "questions.csv"), col_types = "ic", progress = FALSE)
stopifnot(nrow(pieces) == nrow(pv$v), nrow(questions) == nrow(qv$v), all(abs(rowSums(pv$v^2) - 1) < 1e-3))

ids <- read_csv("library/ids.csv", col_types = "cc", progress = FALSE)
legacy_pid <- function(pid) sprintf("%s#p%s", ids$doc_id[match(str_sub(pid, 1L, 4L), ids$doc)], str_sub(pid, 7L))
full <- memory_store("export/full"); of <- docs_of(full)
cap_docs <- function(pids) { d = str_remove(pids, "#[^#]*$"); pids[ave(seq_along(d), d, FUN = seq_along) <= PER_DOC] }
st <- ragnar::ragnar_store_connect(file.path(DIR, "passages.duckdb"), read_only = TRUE)

DEEP <- DEPTH * 4L
by_vector <- function(q) { s = as.vector(pv$v %*% qv$v[match(q, questions$text), ]); unique(legacy_pid(pieces$pid[head(order(-s), DEEP)])) }
by_ragnar <- function(q) unique(legacy_pid(ragnar::ragnar_retrieve_bm25(st, q, top_k = DEEP, b = 0.3)$pid))
by_current <- function(q) search_library(full, q, k = DEPTH, mode = "keyword", rerank = FALSE, key = "", profile = "test")$passages$passage_id
joined <- function(...) { l = list(...); x = imap(l, function(p, i) tibble(pid = p, s = 1 / (JOIN_K + seq_along(p)))) |> list_rbind() |> summarise(s = sum(s), .by = pid); x$pid[order(-x$s)] }
lists <- map(set_names(unique(g$question)), function(q) list(v = by_vector(q), r = by_ragnar(q), c = by_current(q)))
DBI::dbDisconnect(st@con, shutdown = TRUE)
score <- function(name, f, capped = TRUE) metrics(g |> mutate(rank = map2_int(question, doc_id, function(q, d) { p = f(lists[[q]]); first_rank(head(if (capped) cap_docs(p) else p, DEPTH), d, of) }))) |>
  mutate(search = name, .before = 1)
out <- bind_rows(
  score("current keyword search", function(l) l$c, capped = FALSE),
  score("ragnar keyword (one chunk per passage, b 0.3)", function(l) l$r),
  score("e5-large-v2 vectors alone (pieces of 1,600 characters)", function(l) l$v),
  score("ragnar keyword + e5 vectors", function(l) joined(l$r, l$v)),
  score("current keyword search + e5 vectors", function(l) joined(l$c, l$v))) |>
  mutate(model = pv$meta$model, pieces = nrow(pieces), cut_at_limit = pv$meta$cut_at_limit)
write_csv(out, "tests/score_library_e5.csv", eol = "\n")
print(as.data.frame(mutate(out, across(c(hit1, hit5, hit10, mrr), function(x) round(x, 3)))), row.names = FALSE)

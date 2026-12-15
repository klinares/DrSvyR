# Phase A0: save what the DuckDB search returns, so that a later in-memory search can be compared with it.
# Run from SurvAI_Expert/ (no model call except `vectors`, which makes 2 embedding calls, once):
#   $env:SURVAI_PROFILE='test'; $env:R_ENVIRON_USER=<the OneDrive .Renviron>
#   Rscript --no-init-file tests/parity.R vectors   embeds the usable gold questions once: parity_vectors.f32 / .csv
#   Rscript --no-init-file tests/parity.R save      searches both stores, both modes; writes the reference files
#   Rscript --no-init-file tests/parity.R check     searches again and compares with both files; exit 1 on a difference
# Files:
#   tests/parity_vectors.f32      the question embeddings: raw 4-byte floats, question after question (1536 each)
#   tests/parity_vectors.csv      id and sha256 of each question's text
#   tests/parity_reference.csv    (committed, public) store, mode, case, table, n, sha256 of the ordered ids; no ids
#   tests/parity_metrics.csv      n, hit1, hit5, hit10, mrr per store and mode over the gold questions
#   data/build/parity/reference.csv   (git-ignored) the readable lists: store, mode, case, table, rank, id, score
# Cases: "gold:<id>" is a gold question (no tags). "plan" and "plan_advice" are tests/reference.R's ref_plan() and
#   ref_plan_advice(), searched with their own queries, question and tags (advice adds kind = ADVICE_KINDS, as gather()
#   does). Their strings are not embedded: the i-th distinct search string of such a case (queries in order, then the
#   question) gets the saved vector of the i-th usable gold question. "nearest:<id>" cases (mode "vector") are the
#   direct nearest() lists of a gold question over passage_vec, formula_vec (general groups only) and code_vec.
# PARITY_DIR, PARITY_BUILD and PARITY_FAKE=1 (made-up vectors, no call) exist for a dry run in a temporary folder.

suppressPackageStartupMessages(library(tidyverse))

PARITY_K <- c(passages = 50L, formulas = 6L, code = 4L)
PARITY_MODES <- c("keyword", "hybrid")
PARITY_STORES <- c(full = "data/store/survai.duckdb", public = "data/store/survai_public.duckdb")
PARITY_DIMS <- 1536L
PARITY_NEAREST <- tribble(~table, ~id, ~where,
                          "passage_vec", "passage_id", "TRUE",
                          "formula_vec", "group_id", "group_id IN (SELECT group_id FROM formulas WHERE general)",
                          "code_vec", "code_id", "TRUE")

parity_file <- function(f) file.path(Sys.getenv("PARITY_DIR", "tests"), f)
parity_readable <- function() file.path(Sys.getenv("PARITY_BUILD", "data/build/parity"), "reference.csv")
sha256 <- function(x) map_chr(x, function(s) as.character(openssl::sha256(charToRaw(enc2utf8(s)))))
num17 <- function(x) if_else(is.na(x), NA_character_, sprintf("%.17g", x))

# ---- loading ------------------------------------------------------------------------------------------------------

parity_load <- function() {
  assign("app", suppressPackageStartupMessages(shiny::shinyAppDir(".")), envir = globalenv())
  if (!identical(MODEL_PROFILE, "test")) stop("Set SURVAI_PROFILE to test.", call. = FALSE)
  source("tests/eval.R")        # functions only: its main runs when sys.nframe() == 0, and a sourced file is not
  source("tests/reference.R")   # the same for this one
  if (!all(c("gold_halves", "gold_rank", "passage_docs", "metrics", "ref_plan") %in% ls(globalenv()))) stop("eval.R/reference.R did not load.")
  gold_halves() |> mutate(question = as.character(question))
}

# ---- vectors ------------------------------------------------------------------------------------------------------

parity_vectors_made <- function(g) {
  f = parity_file("parity_vectors.f32")
  x = read_csv(parity_file("parity_vectors.csv"), col_types = cols(.default = col_character()), progress = FALSE)
  if (!identical(x$id, g$id) || !identical(x$sha256, sha256(g$question)))
    stop("tests/parity_vectors.csv does not match the gold questions (ids or question text changed).", call. = FALSE)
  if (file.size(f) != nrow(g) * PARITY_DIMS * 4) stop(f, " has the wrong size.", call. = FALSE)
  v = readBin(f, "numeric", n = nrow(g) * PARITY_DIMS, size = 4L)
  matrix(v, nrow = nrow(g), byrow = TRUE)
}

main_vectors <- function() {
  g = parity_load()
  f = parity_file("parity_vectors.f32")
  if (file.exists(f)) stop(f, " exists: the vectors are made once.", call. = FALSE)
  if (nrow(g) != 103L) stop("Expected 103 usable gold questions, found ", nrow(g), ".", call. = FALSE)
  r = if (identical(Sys.getenv("PARITY_FAKE"), "1")) {
    set.seed(1)
    list(vectors = matrix(rnorm(nrow(g) * PARITY_DIMS), nrow = nrow(g)), calls = 0L, tokens = 0, usd = 0)
  } else {
    e = profile_model("test", "embed")
    if (!identical(e$id, "openai/text-embedding-3-large") || !identical(e$dimensions, PARITY_DIMS)) stop("Unexpected embed role.", call. = FALSE)
    embed_texts(g$question, e, profile_key("test"), EMBED_PER_MINUTE)
  }
  if (!identical(dim(r$vectors), c(nrow(g), PARITY_DIMS))) stop("Unexpected vector matrix size.", call. = FALSE)
  dir.create(dirname(f), showWarnings = FALSE, recursive = TRUE)
  writeBin(as.vector(t(r$vectors)), f, size = 4L)
  write_csv(tibble(id = g$id, sha256 = sha256(g$question)), parity_file("parity_vectors.csv"))
  cat(sprintf("vectors: %d questions, %d calls, %.0f tokens, $%.5f, %d bytes\n", nrow(g), r$calls, r$tokens, r$usd, file.size(f)))
}

# ---- the searches (one function: it takes an opened store handle) -----------------------------------------------

parity_stub <- function(name, value, code) {
  real = get(name, envir = globalenv())
  on.exit(assign(name, real, envir = globalenv()))
  assign(name, value, envir = globalenv())
  code
}

# The cases: gold questions (one vector each) and the two tagged plans (vectors by position, see the header).
parity_cases <- function(g, V) {
  plan_case = function(name, p, tags) {
    qs = plan_queries(p)
    texts = unique(c(qs, p$question))
    texts = texts[nzchar(str_squish(texts))]
    list(case = name, queries = qs, question = p$question, tags = tags, vmap = set_names(map(seq_along(texts), function(i) V[i, ]), texts))
  }
  pa = ref_plan_advice()
  c(map(seq_len(nrow(g)), function(i) list(case = paste0("gold:", g$id[i]), queries = g$question[i], question = g$question[i],
                                          tags = list(), vmap = set_names(list(V[i, ]), g$question[i]))),
    list(plan_case("plan", ref_plan(), ref_plan()$tags),
         plan_case("plan_advice", pa, c(pa$tags, list(kind = ADVICE_KINDS)))))
}

# All lists of one store: tibble(store, mode, case, table, ids, scores) and the metrics over the gold questions.
parity_run <- function(con, store, g, V) {
  cases = parity_cases(g, V)
  meta = store_vectors(con)
  one = function(mode, cs) {
    emb = function(profile, key) list(model = meta$model, dimensions = meta$dimensions, run = function(texts) {
      miss = setdiff(texts, names(cs$vmap))
      if (length(miss)) stop("no saved vector for: ", miss[1])
      list(vectors = do.call(rbind, unname(cs$vmap[texts])), usd = 0)
    })
    r = parity_stub("query_embedder", emb, search_library(con, cs$queries, k = PARITY_K, question = cs$question, tags = cs$tags,
                                                          profile = "test", key = "k", mode = mode, rerank = FALSE))
    if (!identical(r$mode, mode)) stop(sprintf("%s, %s, %s: the search ran in mode '%s' (%s)", store, mode, cs$case, r$mode, r$note %||% ""), call. = FALSE)
    tibble(store = store, mode = mode, case = cs$case, table = c("passages", "formulas", "code"),
           ids = list(as.character(r$passages$passage_id), as.character(r$formulas$group_id), as.character(r$code$code_id)),
           scores = list(as.numeric(r$passages$score), as.numeric(r$formulas$score), as.numeric(r$code$score)))
  }
  searched = map(PARITY_MODES, function(mode) map(cases, function(cs) one(mode, cs)) |> list_rbind()) |> list_rbind()
  near = map(seq_len(nrow(g)), function(i) {
    pmap(PARITY_NEAREST, function(table, id, where) {
      ids = as.character(nearest(con, table, id, V[i, ], where = where))
      tibble(store = store, mode = "vector", case = paste0("nearest:", g$id[i]), table = table, ids = list(ids), scores = list(rep(NA_real_, length(ids))))
    }) |> list_rbind()
  }) |> list_rbind()
  lists = bind_rows(searched, near)
  docs_of = passage_docs(con)
  m = PARITY_MODES |> map(function(mode) {
    p = lists |> filter(mode == !!mode, table == "passages", str_starts(case, "gold:"))
    res = tibble(rank = map2_int(p$ids, str_remove(p$case, "^gold:"), function(ids, id) gold_rank(ids, g$doc_id[g$id == id], docs_of)))
    bind_cols(tibble(store = store, mode = mode), metrics(res))
  }) |> list_rbind()
  list(lists = lists, metrics = m)
}

parity_all <- function(g, V) {
  runs = imap(PARITY_STORES, function(path, store) {
    con = store_connect(path)
    on.exit(dbDisconnect(con, shutdown = TRUE))
    t0 = Sys.time()
    r = parity_run(con, store, g, V)
    message(sprintf("%s store searched in %.0f s", store, as.numeric(difftime(Sys.time(), t0, units = "secs"))))
    r
  })
  list(lists = list_rbind(map(runs, "lists")), metrics = list_rbind(map(runs, "metrics")))
}

# ---- the files ------------------------------------------------------------------------------------------------------

parity_summary <- function(lists) lists |> transmute(store, mode, case, table, n = lengths(ids), sha256 = sha256(map_chr(ids, paste, collapse = "\n")))
parity_long <- function(lists) lists |> mutate(rank = map(ids, seq_along), score = map(scores, num17)) |>
  select(store, mode, case, table, rank, id = ids, score) |> unnest(c(rank, id, score))

main_save <- function() {
  g = parity_load()
  V = parity_vectors_made(g)
  r = parity_all(g, V)
  dir.create(dirname(parity_readable()), showWarnings = FALSE, recursive = TRUE)
  write_csv(parity_long(r$lists), parity_readable())
  write_csv(parity_summary(r$lists), parity_file("parity_reference.csv"))
  write_csv(r$metrics, parity_file("parity_metrics.csv"))
  cat(sprintf("saved %d lists (%d with ids)\n", nrow(r$lists), sum(lengths(r$lists$ids) > 0)))
  print(as.data.frame(r$metrics |> mutate(across(n:mrr, function(v) round(v, 4)))))
}

main_check <- function() {
  g = parity_load()
  V = parity_vectors_made(g)
  r = parity_all(g, V)
  key = function(d) paste(d$store, d$mode, d$case, d$table, sep = " | ")
  chr = function(f) read_csv(f, col_types = cols(.default = col_character()), progress = FALSE)
  # committed summary
  now = parity_summary(r$lists) |> mutate(key = key(pick(everything())), n = as.character(n))
  saved = chr(parity_file("parity_reference.csv")) |> mutate(key = key(pick(everything())))
  a = full_join(now, saved, by = "key", suffix = c("", ".file")) |>
    mutate(same = coalesce(n == n.file & sha256 == sha256.file, FALSE))
  # readable file: id@score per rank
  sig = function(d) d |> arrange(as.integer(rank)) |> group_by(store, mode, case, table) |> summarise(sig = paste(id, score, sep = "@", collapse = "\n"), .groups = "drop") |>
    mutate(key = key(pick(everything())))
  b = full_join(sig(parity_long(r$lists) |> mutate(rank = as.character(rank))), sig(chr(parity_readable())), by = "key", suffix = c("", ".file")) |>
    mutate(same = coalesce(sig == sig.file, FALSE))
  # metrics
  mf = read_csv(parity_file("parity_metrics.csv"), col_types = cols(store = "c", mode = "c", .default = "d"), progress = FALSE)
  mm = full_join(r$metrics, mf, by = c("store", "mode"), suffix = c("", ".file")) |>
    mutate(same = coalesce(abs(n - n.file) < 1e-9 & abs(hit1 - hit1.file) < 1e-9 & abs(hit5 - hit5.file) < 1e-9 &
                             abs(hit10 - hit10.file) < 1e-9 & abs(mrr - mrr.file) < 1e-9, FALSE))
  cat(sprintf("committed summary: %d of %d lists identical\n", sum(a$same), nrow(a)))
  cat(sprintf("readable ids and scores (non-empty lists): %d of %d lists identical\n", sum(b$same), nrow(b)))
  cat(sprintf("metrics: %d of %d rows identical\n", sum(mm$same), nrow(mm)))
  walk(c(a$key[!a$same], b$key[!b$same]) |> unique(), function(k) cat("DIFFERS: ", k, "\n"))
  walk(mm$store[!mm$same], function(s) cat("DIFFERS: metrics of ", s, "\n"))
  if (!all(a$same) || !all(b$same) || !all(mm$same)) quit(status = 1)
  cat("every list is identical\n")
}

if (sys.nframe() == 0L) {
  mode = match.arg(head(commandArgs(trailingOnly = TRUE), 1), c("vectors", "save", "check"))
  switch(mode, vectors = main_vectors(), save = main_save(), check = main_check())
}

# Phase A0: save what the DuckDB search returns, so that a later in-memory search can be compared with it.
# Run from SurvAI_Expert/ (no model call except `vectors`, which makes 2 embedding calls, once):
#   $env:SURVAI_PROFILE='test'; $env:R_ENVIRON_USER=<the OneDrive .Renviron>
#   Rscript --no-init-file tests/parity.R vectors   embeds the usable gold questions once: parity_vectors.f32 / .csv
#   Rscript --no-init-file tests/parity.R save      searches both stores, both modes; writes the reference files
#   Rscript --no-init-file tests/parity.R check     searches again and compares with both files; exit 1 on a difference
#   Rscript --no-init-file tests/parity.R memory    the in-memory search (R/memory.R, data/store/mem/) against the same files, see below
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
# `memory` rules (the owner's): the same ids in the same order as the saved reference, for every case, both modes, both stores.
#   One exception: items may trade places where their DuckDB scores differ by less than PARITY_TOL, and every such list is
#   named. Each final list that differs is proved to come from such a swap in a component list (BM25 or vector), by running the
#   case again on the memory store with the component functions returning DuckDB's lists: the result must then be identical.
#   Output: counts and case names only (no id); the detail, with ids, goes to data/build/parity/memory_swaps.csv (git-ignored).
# PARITY_DIR, PARITY_BUILD and PARITY_FAKE=1 (made-up vectors, no call) exist for a dry run in a temporary folder.

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb) })   # app.R no longer attaches DBI and duckdb

PARITY_K <- c(passages = 50L, formulas = 6L, code = 4L)
PARITY_MODES <- c("keyword", "hybrid")
PARITY_STORES <- c(full = "data/store/survai.duckdb", public = "data/store/survai_public.duckdb")
PARITY_DIMS <- 1536L
PARITY_NEAREST <- tribble(~table, ~id, ~general,
                          "passage_vec", "passage_id", FALSE,
                          "formula_vec", "group_id", TRUE,
                          "code_vec", "code_id", FALSE)
PARITY_MEM <- c(full = "data/store/mem/full", public = "data/store/mem/public")
PARITY_TOL <- 1e-6      # DuckDB scores closer than this may trade places
PARITY_SCORE_TOL <- 1e-9   # final scores of a list in the same order
PARITY_WIDE <- 100L     # DuckDB lists are taken this much longer than the memory ones, to score an id that enters at the cut-off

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
    embed_texts(g$question, e, role_key(e, profile_key("test")), EMBED_PER_MINUTE)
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

# One search_library() of a case on a store handle (DuckDB or memory), the saved vectors standing in for the embedding call.
parity_search <- function(con, store, cs, mode, meta = store_vectors(con)) {
  emb = function(profile, key) list(model = meta$model, dimensions = meta$dimensions, run = function(texts) {
    miss = setdiff(texts, names(cs$vmap))
    if (length(miss)) stop("no saved vector for: ", miss[1])
    list(vectors = do.call(rbind, unname(cs$vmap[texts])), usd = 0)
  })
  r = parity_stub("query_embedder", emb, search_library(con, cs$queries, k = PARITY_K, question = cs$question, tags = cs$tags,
                                                        profile = "test", key = "k", mode = mode, rerank = FALSE))
  if (!identical(r$mode, mode)) stop(sprintf("%s, %s, %s: the search ran in mode '%s' (%s)", store, mode, cs$case, r$mode, r$note %||% ""), call. = FALSE)
  r
}

parity_lists <- function(r, store, mode, case) tibble(store = store, mode = mode, case = case, table = c("passages", "formulas", "code"),
  ids = list(as.character(r$passages$passage_id), as.character(r$formulas$group_id), as.character(r$code$code_id)),
  scores = list(as.numeric(r$passages$score), as.numeric(r$formulas$score), as.numeric(r$code$score)))

# The direct nearest() lists of every gold question.
parity_nearest <- function(con, store, g, V) map(seq_len(nrow(g)), function(i) {
  pmap(PARITY_NEAREST, function(table, id, general) {
    found = as.character(nearest(con, table, id, V[i, ], general = general))
    tibble(store = store, mode = "vector", case = paste0("nearest:", g$id[i]), table = table, ids = list(found), scores = list(rep(NA_real_, length(found))))
  }) |> list_rbind()
}) |> list_rbind()

parity_metrics <- function(lists, g, docs_of, store) PARITY_MODES |> map(function(mode) {
  p = lists |> filter(mode == !!mode, table == "passages", str_starts(case, "gold:"))
  res = tibble(rank = map2_int(p$ids, str_remove(p$case, "^gold:"), function(ids, id) gold_rank(ids, g$doc_id[g$id == id], docs_of)))
  bind_cols(tibble(store = store, mode = mode), metrics(res))
}) |> list_rbind()

# All lists of one store: tibble(store, mode, case, table, ids, scores) and the metrics over the gold questions; with keep, also
#   every search_library() return (tibble(mode, case, r)).
parity_run <- function(con, store, g, V, docs_of = passage_docs(con), keep = FALSE) {
  cases = parity_cases(g, V)
  meta = store_vectors(con)
  searched = map(PARITY_MODES, function(mode) map(cases, function(cs) {
    r = parity_search(con, store, cs, mode, meta)
    list(lists = parity_lists(r, store, mode, cs$case), back = if (keep) tibble(mode = mode, case = cs$case, r = list(r)))
  })) |> list_flatten()
  lists = bind_rows(map(searched, "lists") |> list_rbind(), parity_nearest(con, store, g, V))
  list(lists = lists, metrics = parity_metrics(lists, g, docs_of, store), returns = if (keep) map(searched, "back") |> list_rbind())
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

# ---- memory: the in-memory search against DuckDB and the saved reference ---------------------------------------------

# The saved lists, one row per list of the committed summary (a list without ids has none in reference.csv).
parity_saved <- function() {
  chr = function(f) read_csv(f, col_types = cols(.default = col_character()), progress = FALSE)
  keys = c("store", "mode", "case", "table")
  long = chr(parity_readable()) |> mutate(rank = as.integer(rank), score = as.numeric(score)) |> arrange(rank) |>
    summarise(ids = list(id), scores = list(score), .by = all_of(keys))
  chr(parity_file("parity_reference.csv")) |> select(all_of(keys)) |> left_join(long, by = keys) |>
    mutate(ids = map(ids, function(x) x %||% character()), scores = map(scores, function(x) x %||% numeric()))
}

# What the case-level searches need from the components: the texts (with the tags they are searched with) and the vectors,
#   and a few strings that stress the keyword functions.
parity_inputs <- function(cases, g, V) {
  edge = tibble(case = c("edge:empty", "edge:stop_words", "edge:unknown_term", "edge:repeated_word", "edge:quote_characters", "edge:tagged", "edge:tag_unknown"),
                text = c("", "the of and to", "zzqxvkj", "variance variance variance variance", "it's \"quoted\" 'variance'; DROP TABLE docs; --",
                         "variance estimation", "ratio estimator"),
                tags = list(list(), list(), list(), list(), list(), list(tse = "sampling", stage = character()),
                            list(tse = "no such tag", kind = c("advice", "no such kind"))))
  kw = bind_rows(map(cases, function(cs) tibble(case = cs$case, text = names(cs$vmap), tags = list(cs$tags))), edge) |>
    mutate(key = map2_chr(tags, text, function(t, x) rlang::hash(list(t, x)))) |>
    mutate(n_cases = n(), .by = key) |> distinct(key, .keep_all = TRUE)
  vec = bind_rows(tibble(case = paste0("nearest:", g$id), v = map(seq_len(nrow(g)), function(i) V[i, ])),
                  map(cases, function(cs) tibble(case = cs$case, v = unname(cs$vmap)))) |>
    mutate(key = map_chr(v, function(x) rlang::hash(as.numeric(x)))) |> mutate(n_cases = n(), .by = key) |> distinct(key, .keep_all = TRUE)
  list(keyword = kw, vector = vec)
}

# Where a memory list differs from DuckDB's, in groups of positions that trade places (an id entering or leaving at the
#   cut-off pairs with the id it replaces): tibble(ranks, diff, d_ids, m_ids), no rows when the lists are identical. diff is the
#   largest DuckDB score difference in the group (Inf when a score is unknown). d_ids, d_score: DuckDB's list, longer than k.
parity_swaps <- function(d_ids, d_score, m_ids, k) {
  d = head(d_ids, k)
  n = max(length(d), length(m_ids))
  D = d[seq_len(n)]
  M = m_ids[seq_len(n)]
  P = which(is.na(D) | is.na(M) | D != M)
  if (!length(P)) return(tibble(ranks = character(), diff = double(), d_ids = character(), m_ids = character()))
  s = function(x) d_score[match(x, d_ids)]
  gap = abs(s(D[P]) - s(M[P]))
  to = coalesce(match(M[P], D[P]), seq_along(P))
  from = coalesce(match(D[P], M[P]), seq_along(P))
  group = reduce(seq_along(P), function(l, i) pmin(l, l[to], l[from]), .init = seq_along(P))
  tibble(rank = P, gap = coalesce(gap, Inf), group = group, d = D[P], m = M[P]) |>
    summarise(ranks = paste(rank, collapse = ","), diff = max(gap), d_ids = paste(d, collapse = " | "), m_ids = paste(m, collapse = " | "), .by = group) |>
    select(-group)
}

# Both backends on every distinct keyword text and vector: tibble(store, kind, fn, key, case, n_cases, d_ids, d_score, m_ids) with
#   DuckDB's list WIDE longer (ids and scores), the memory list at the normal length, and the swaps of each as a list column.
parity_components <- function(ddb, mem, store, inputs) {
  pair = function(fn, kind, key, case, n_cases, d, m, k) tibble(store = store, kind = kind, fn = fn, key = key, case = case, n_cases = n_cases,
    k = k, d_ids = list(as.character(d[[1]])), d_score = list(as.numeric(d[[2]])), m_ids = list(as.character(m[[1]]))) |>
    mutate(swaps = list(parity_swaps(d_ids[[1]], d_score[[1]], m_ids[[1]], k)))
  w = BM25_N + PARITY_WIDE
  kw = pmap(inputs$keyword, function(case, text, tags, key, n_cases) {
    bind_rows(
      pair("passages", "keyword", key, case, n_cases, scored_passages(ddb, text, tags, w), scored_passages(mem, text, tags, BM25_N), BM25_N),
      pair("formulas", "keyword", rlang::hash(text), case, n_cases, scored_formulas(ddb, text, w, "sc.group_id, sc.score"), scored_formulas(mem, text, BM25_N), BM25_N),
      pair("code", "keyword", rlang::hash(text), case, n_cases, scored_code(ddb, text, w), scored_code(mem, text, BM25_N), BM25_N))
  }) |> list_rbind()
  vec = pmap(inputs$vector, function(case, v, key, n_cases) {
    pmap(PARITY_NEAREST, function(table, id, general) pair(table, "vector", key, case, n_cases,
      scored_nearest(ddb, table, id, v, VEC_N + PARITY_WIDE, general), scored_nearest(mem, table, id, v, VEC_N, general), VEC_N)) |> list_rbind()
  }) |> list_rbind()
  bind_rows(kw, vec) |> distinct(fn, key, .keep_all = TRUE)
}

# DuckDB's lists as the component functions of the memory store return them (to prove a final list differs only by a swap).
parity_stubbed <- function(comp, code) {
  look = function(fns) {
    x = comp[comp$fn %in% fns, ]
    set_names(map2(x$d_ids, x$k, head), paste(x$fn, x$key))
  }
  L = list(passages = look("passages"), formulas = look("formulas"), code = look("code"), nearest = look(PARITY_NEAREST$table))
  pick = function(x, what) if (is.null(x)) stop("no DuckDB list saved for ", what, call. = FALSE) else x
  sp = function(con, query, tags = list(), k = BM25_N) pick(L$passages[[paste("passages", rlang::hash(list(tags, query)))]], "a passages search")
  sf = function(con, query, k = BM25_N) pick(L$formulas[[paste("formulas", rlang::hash(query))]], "a formulas search")
  sc = function(con, query, k = BM25_N) pick(L$code[[paste("code", rlang::hash(query))]], "a code search")
  sn = function(con, table, id, qvec, k = VEC_N, general = FALSE) pick(L$nearest[[paste(table, rlang::hash(as.numeric(qvec)))]], "a nearest search")
  parity_stub("search_passages", sp, parity_stub("find_formulas", sf, parity_stub("find_code", sc, parity_stub("nearest", sn, code))))
}

# The keys of the components a case (searched in this mode) is made of.
parity_case_keys <- function(cs, mode) {
  kw = if (mode != "vector") unlist(map(names(cs$vmap), function(x) c(paste("passages", rlang::hash(list(cs$tags, x))),
                                                                     paste("formulas", rlang::hash(x)), paste("code", rlang::hash(x)))))
  vec = if (mode != "keyword") unlist(map(names(cs$vmap), function(x) paste(PARITY_NEAREST$table, rlang::hash(as.numeric(cs$vmap[[x]])))))
  c(kw, vec)
}

# Everything that is not a search: the functions of R/retrieve.R over every id of the store, on both handles.
parity_functions <- function(ddb, mem) {
  t = mem$t
  pids = t$passages$passage_id
  gids = unique(t$formulas$group_id)
  cids = t$code$code_id
  set.seed(7)
  subsets = map(1:60, function(i) sample(pids, 5))
  same = function(what, a, b) if (identical(a, b)) character() else paste("functions:", what, "differs")
  c(same("library_counts", library_counts(ddb), library_counts(mem)),
    same("store_vectors", store_vectors(ddb), store_vectors(mem)),
    same("store_private_docs", store_private_docs(ddb), store_private_docs(mem)),
    same("store_private_docs, prefix 'a'", store_private_docs(ddb, "a"), store_private_docs(mem, "a")),
    same("library_functions (as a set)", sort(library_functions(ddb), method = "radix"), sort(library_functions(mem), method = "radix")),
    same("passage_cards, passages and aliases", passage_cards(ddb, c(pids, t$passage_aliases$alias_id, "none#p0")), passage_cards(mem, c(pids, t$passage_aliases$alias_id, "none#p0"))),
    same("passage_cards, no ids", passage_cards(ddb, character()), passage_cards(mem, character())),
    same("formula_rows, every group", formula_rows(ddb, c(gids, "none"), seq_len(length(gids) + 1) * 0.5), formula_rows(mem, c(gids, "none"), seq_len(length(gids) + 1) * 0.5)),
    same("code_rows, every block", code_rows(ddb, c(cids, "none"), seq_len(length(cids) + 1) * 0.5), code_rows(mem, c(cids, "none"), seq_len(length(cids) + 1) * 0.5)),
    same("formulas_in_passages, every passage, general", formulas_in_passages(ddb, pids, TRUE), formulas_in_passages(mem, pids, TRUE)),
    same("formulas_in_passages, every passage, all", formulas_in_passages(ddb, pids, FALSE), formulas_in_passages(mem, pids, FALSE)),
    same("formulas_in_passages, no match", formulas_in_passages(ddb, "none"), formulas_in_passages(mem, "none")),
    same("find_formulas, empty query, every group", as_tibble(scored_formulas(ddb, "", 1e5, "sc.group_id, sc.score")), as_tibble(scored_formulas(mem, "", 1e5))),
    unlist(map(subsets, function(s) c(same("formulas_in_passages, a subset, general", formulas_in_passages(ddb, s), formulas_in_passages(mem, s)),
                                      same("formulas_in_passages, a subset, all", formulas_in_passages(ddb, s, FALSE), formulas_in_passages(mem, s, FALSE))))) |> unique())
}

# What a whole search returns, apart from the order of `functions` (DuckDB's DISTINCT has none).
parity_same_return <- function(a, b) {
  a$functions = sort(a$functions, method = "radix")
  b$functions = sort(b$functions, method = "radix")
  if (!identical(names(a), names(b))) return("names")
  names(a)[!map_lgl(names(a), function(n) identical(a[[n]], b[[n]]))]
}

# One store: both backends on every case, then the proofs. Returns the failures, the swaps and the counts to print.
parity_memory_store <- function(store, g, V, ref, inputs) {
  cases = parity_cases(g, V)
  ddb = store_connect(PARITY_STORES[[store]])
  on.exit(dbDisconnect(ddb, shutdown = TRUE))
  t0 = Sys.time()
  mem = memory_store(PARITY_MEM[[store]])
  load_s = as.numeric(difftime(Sys.time(), t0, units = "secs"))
  docs_of = passage_docs(ddb)
  step = function(what, x) {
    force(x)
    message(sprintf("%s: %s done (%.0f s)", store, what, as.numeric(difftime(Sys.time(), t0, units = "secs"))))
    x
  }
  d = step("DuckDB searches", parity_run(ddb, store, g, V, docs_of, keep = TRUE))
  m = step("memory searches", parity_run(mem, store, g, V, docs_of, keep = TRUE))
  comp = step("component lists", parity_components(ddb, mem, store, inputs))
  fn_fails = step("store functions", parity_functions(ddb, mem))
  # a: the memory lists against the saved ones
  a = m$lists |> left_join(ref, by = c("store", "mode", "case", "table"), suffix = c("", ".ref")) |>
    mutate(same = map2_lgl(ids, ids.ref, identical),
           score_gap = pmap_dbl(list(scores, scores.ref, same), function(x, y, s) if (!s) NA_real_ else if (!identical(is.na(x), is.na(y))) Inf else
             max(0, abs(x - y), na.rm = TRUE)),
           ok = same & coalesce(score_gap <= PARITY_SCORE_TOL, FALSE))
  d_same = d$lists |> left_join(ref, by = c("store", "mode", "case", "table"), suffix = c("", ".ref")) |>
    mutate(same = map2_lgl(ids, ids.ref, identical) & map2_lgl(scores, scores.ref, identical))
  swaps = comp |> select(store, kind, fn, key, case, n_cases, swaps) |> unnest(swaps)
  bad_swaps = swaps |> filter(!(diff < PARITY_TOL))
  # c: each final list that differs, proved by the swaps of its case and by the stubbed rerun
  differ = a |> filter(!ok)
  stub_ref = function(r, store, mode, case) parity_lists(r, store, mode, case) |>
    left_join(ref, by = c("store", "mode", "case", "table"), suffix = c("", ".ref")) |> summarise(ok = all(map2_lgl(ids, ids.ref, identical) & map2_lgl(scores, scores.ref, identical)))
  swapped = unique(paste(swaps$fn, swaps$key))
  proof = differ |> distinct(store, mode, case)
  case_spec = function(case) cases[[match(case, map_chr(cases, "case"))]]
  nearest_vec = function(case) V[match(str_remove(case, "^nearest:"), g$id), ]
  proof$swap = map2_lgl(proof$mode, proof$case, function(mode, case) {
    if (str_starts(case, "nearest:")) return(any(paste(PARITY_NEAREST$table, rlang::hash(as.numeric(nearest_vec(case)))) %in% swapped))
    any(parity_case_keys(case_spec(case), mode) %in% swapped)
  })
  proof$cured = map2_lgl(proof$mode, proof$case, function(mode, case) {
    if (str_starts(case, "nearest:")) {
      got = parity_stubbed(comp, map(PARITY_NEAREST$table, function(t) nearest(NULL, t, "", nearest_vec(case))))
      want = ref[ref$store == store & ref$case == case, ]
      return(all(map2_lgl(got, want$ids[match(PARITY_NEAREST$table, want$table)], identical)))
    }
    stub_ref(parity_stubbed(comp, parity_search(mem, store, case_spec(case), mode)), store, mode, case)$ok
  })
  # d: the whole return of every search, the stubbed one for the cases of c
  explained = paste(proof$mode, proof$case)
  ret = tibble(key = paste(d$returns$mode, d$returns$case)) |> mutate(
    d = set_names(d$returns$r, key)[key], m = set_names(m$returns$r, key)[key],
    stubbed = map2(key, m, function(k, r) if (k %in% explained) {
      parity_stubbed(comp, parity_search(mem, store, case_spec(str_remove(k, "^[a-z]+ ")), str_extract(k, "^[a-z]+")))
    }),
    wrong = map2(d, map2(stubbed, m, function(s, r) s %||% r), parity_same_return))
  ret_bad = ret |> filter(lengths(wrong) > 0)
  # e: the metrics
  mf = read_csv(parity_file("parity_metrics.csv"), col_types = cols(store = "c", mode = "c", .default = "d"), progress = FALSE) |> filter(store == !!store)
  mm = full_join(m$metrics, mf, by = c("store", "mode"), suffix = c("", ".file")) |>
    mutate(same = coalesce(abs(n - n.file) < 1e-9 & abs(hit1 - hit1.file) < 1e-9 & abs(hit5 - hit5.file) < 1e-9 &
                             abs(hit10 - hit10.file) < 1e-9 & abs(mrr - mrr.file) < 1e-9, FALSE))
  summ = parity_summary(m$lists) |> mutate(key = paste(store, mode, case, table), n = as.character(n)) |>
    inner_join(read_csv(parity_file("parity_reference.csv"), col_types = cols(.default = col_character()), progress = FALSE) |>
                 mutate(key = paste(store, mode, case, table)), by = "key", suffix = c("", ".file"))
  fails = c(fn_fails,
            if (!all(d_same$same)) sprintf("%s: %d DuckDB lists differ from the saved ones (check)", store, sum(!d_same$same)),
            if (nrow(bad_swaps)) sprintf("%s: %d swaps of 1e-6 or more or unscored (component lists)", store, nrow(bad_swaps)),
            if (any(!proof$swap)) sprintf("%s: %d differing lists (cases) with no component swap: %s", store, sum(!proof$swap), paste(unique(proof$case[!proof$swap]), collapse = ", ")),
            if (any(!proof$cured)) sprintf("%s: %d differing cases not cured by DuckDB's component lists: %s", store, sum(!proof$cured), paste(unique(proof$case[!proof$cured]), collapse = ", ")),
            if (nrow(ret_bad)) sprintf("%s: %d search returns differ between the backends (%s: %s)", store, nrow(ret_bad), paste(unique(unlist(ret_bad$wrong)), collapse = ", "), paste(ret_bad$key, collapse = "; ")),
            if (!all(mm$same)) sprintf("%s: metrics differ from tests/parity_metrics.csv (%s)", store, paste(mm$mode[!mm$same], collapse = ", ")),
            if (nrow(summ) != nrow(m$lists) || !setequal(summ$key[summ$sha256 != summ$sha256.file | summ$n != summ$n.file], with(a[!a$same, ], paste(store, mode, case, table))))
              sprintf("%s: the committed summary and the saved lists disagree on which lists differ", store))
  detail = bind_rows(swaps |> transmute(store, level = "component", kind, fn, case, ranks, diff, d_ids, m_ids),
                     differ |> transmute(store, level = "final", kind = mode, fn = table, case, ranks = NA_character_, diff = NA_real_,
                                         d_ids = map_chr(ids.ref, paste, collapse = " | "), m_ids = map_chr(ids, paste, collapse = " | ")))
  list(fails = fails, detail = detail, swaps = swaps, comp = comp, lists = m$lists, load_s = load_s, final = a, differ = differ, proof = proof,
       n_ret = nrow(ret), n_ret_bad = nrow(ret_bad), n_ret_stubbed = sum(!map_lgl(ret$stubbed, is.null)), metrics = mm, summ = summ, d_same = d_same)
}

main_memory <- function() {
  g = parity_load()
  V = parity_vectors_made(g)
  ref = parity_saved()
  inputs = parity_inputs(parity_cases(g, V), g, V)
  r = imap(PARITY_STORES, function(path, store) parity_memory_store(store, g, V, ref, inputs))
  say = function(...) cat(sprintf(...), "\n", sep = "")
  walk(r, function(x) {
    s = x$final$store[1]
    say("== %s store (memory loaded in %.1f s)", s, x$load_s)
    say("a. lists compared with the saved ones: %d; identical ids and order: %d (final scores within %g: %d); differing in ids: %d, in scores only: %d",
        nrow(x$final), sum(x$final$same), PARITY_SCORE_TOL, sum(x$final$ok), sum(!x$final$same), sum(x$final$same & !x$final$ok))
    say("   committed summary (hash of the ids): %d of %d lists identical; DuckDB lists identical to the saved ones: %d of %d",
        sum(x$summ$sha256 == x$summ$sha256.file & x$summ$n == x$summ$n.file), nrow(x$summ), sum(x$d_same$same), nrow(x$d_same))
    walk(c("keyword", "vector"), function(kd) {
      cc = x$comp |> filter(kind == kd)
      sw = x$swaps |> filter(kind == kd)
      say("b. %s component lists (DuckDB against memory): %d; identical: %d; with swaps: %d (%d swaps, all under %g: %s)", kd, nrow(cc),
          sum(map_int(cc$swaps, nrow) == 0), sum(map_int(cc$swaps, nrow) > 0), nrow(sw), PARITY_TOL, all(sw$diff < PARITY_TOL))
      pwalk(sw, function(fn, case, n_cases, ranks, diff, ...) say("     swap: %s, %s, ranks %s, DuckDB score difference %.3g%s", fn, case, ranks, diff,
                                                                    if (n_cases > 1) sprintf(" (also in %d more cases)", n_cases - 1L) else ""))
    })
    say("c. final lists differing from the saved ones in ids or scores: %d, in %d cases; with a component swap: %d; cured by DuckDB's component lists: %d",
        nrow(x$differ), nrow(x$proof), sum(x$proof$swap), sum(x$proof$cured))
    pwalk(x$differ, function(mode, case, table, same, ...) say("     differs in %s: %s, %s, %s", if (same) "scores only" else "ids", mode, case, table))
    say("d. whole search_library() returns identical: %d of %d (%d of them with DuckDB's component lists, the cases of c); store functions: %s",
        x$n_ret - x$n_ret_bad, x$n_ret, x$n_ret_stubbed, if (any(str_starts(x$fails, "functions:"))) "DIFFER" else "identical")
    say("e. metrics identical to tests/parity_metrics.csv: %d of %d rows", sum(x$metrics$same), nrow(x$metrics))
  })
  detail = list_rbind(map(r, "detail"))
  dir.create(dirname(parity_readable()), showWarnings = FALSE, recursive = TRUE)
  write_csv(detail, file.path(dirname(parity_readable()), "memory_swaps.csv"))
  fails = unlist(map(r, "fails"), use.names = FALSE)
  walk(fails, function(f) cat("FAIL: ", f, "\n", sep = ""))
  if (length(fails)) quit(status = 1)
  cat("memory store: every list agrees with the reference under the rule\n")
}

if (sys.nframe() == 0L) {
  mode = match.arg(head(commandArgs(trailingOnly = TRUE), 1), c("vectors", "save", "check", "memory"))
  switch(mode, vectors = main_vectors(), save = main_save(), check = main_check(), memory = main_memory())
}

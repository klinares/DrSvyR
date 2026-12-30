# retrieve.R: the library search. Three functions are called from outside this file:
#   search_library()  passages, formulas and R code for a question, with scores
#   store_connect()   the DuckDB store, read only, with no extension ever installed or loaded
#   library_counts()  documents, passages, formulas and code per source
# Every function that reads the store takes either handle: a DuckDB connection, or a memory_store
#   (R/memory.R), which answers the same questions from files loaded into memory. The DuckDB SQL is
#   the reference; the first line of each function sends a memory_store to its mem_ twin.
# (build/store.R also uses tokenize(), weigh_terms() and index_stats(), so that the index is cut into
#  words exactly as the queries are.)
# Inside: BM25 in SQL (tags boost and never filter); cosine similarity to each query's embedding over
#   the FLOAT arrays build/store.R wrote (array_cosine_similarity is built into DuckDB); reciprocal
#   rank fusion; then one call to the worker model reranks the top RERANK_CANDIDATES, and its order is
#   fused with the search order. Fallbacks: no
#   vectors or a failed embedding call -> keywords only; a failed rerank -> the fused order.
# Function definitions and constants only. Needs dplyr, purrr, stringr and tibble attached; DBI and duckdb
#   too, for a DuckDB handle.

# Tuned by tests/eval.R on half of the gold questions. Weights stay multiples of 0.5 so sums are exact.
FIELD_WEIGHTS <- c(heading = 0.5, description = 0.5, topic = 5, formula = 1, fn = 0, text = 0.5)
TAG_BOOST <- 0.15      # not tuned: the gold questions carry no tags
BM25_K1 <- 1.2
BM25_B <- 0.3
PARENT_WEIGHT <- 0.5   # share of the parent passage's score in the formula and code keyword scores
BM25_N <- 30L          # best by keywords per query, before fusion
VEC_N <- 100L          # best by meaning per query
RRF_K <- c(keyword = 60, hybrid = 10, vector = 10)   # fusion: score = sum of weight / (RRF_K + rank)
RAW_WEIGHT <- 3        # the question itself is fused in with this weight (hit@5 0.70 with 0, 0.81 with 3)
KEYWORD_WEIGHT <- 6    # a keyword run's weight in the fusion, against 1 for a vector run
RERANK_WEIGHT <- 0.5   # the rerank's order is fused with the search order (weight 1), not put first
PER_DOC <- 2L          # passages kept per document
FORMULA_PASSAGES <- 5L # general formulas inside the top passages are added
SEARCH_K <- c(passages = 10L, formulas = 6L, code = 4L)
RERANK_CANDIDATES <- 40L
RERANK_KEEP <- 12L
RERANK_TEXT_CHARS <- 600L
RERANK_SCHEMA <- list(type = "object", additionalProperties = FALSE, required = list("best"),
                      properties = list(best = list(type = "array", items = list(type = "string"))))

store_connect <- function(path = STORE_PATH, read_only = TRUE)
  dbConnect(duckdb(path, read_only = read_only, allow_extensions = FALSE, shared_home = FALSE))

STOP_WORDS <- c(
  "a", "about", "above", "after", "again", "all", "also", "am", "an", "and", "any", "are", "as", "at", "be",
  "because", "been", "before", "being", "below", "between", "both", "but", "by", "can", "could", "did", "do",
  "does", "doing", "down", "during", "each", "eg", "e.g", "etc", "few", "for", "from", "further", "get", "given",
  "had", "has", "have", "having", "he", "her", "here", "hers", "him", "his", "how", "i", "ie", "i.e", "if", "in",
  "into", "is", "it", "its", "itself", "just", "let", "may", "me", "might", "more", "most", "much", "must", "my",
  "no", "nor", "not", "now", "of", "off", "on", "once", "one", "only", "or", "other", "our", "ours", "out",
  "over", "own", "same", "shall", "she", "should", "so", "some", "such", "than", "that", "the", "their",
  "theirs", "them", "then", "there", "these", "they", "this", "those", "through", "to", "too", "under",
  "until", "up", "us", "use", "used", "using", "very", "via", "was", "we", "were", "what", "when", "where",
  "which", "while", "who", "whom", "why", "will", "with", "within", "would", "you", "your", "yours")

# Lower-case tokens; R names stay whole (as_survey_design, svydesign, poststratify); LaTeX commands,
#   numbers, single letters and stop words dropped; a plain plural "s" is removed.
tokenize <- function(x) {
  x = str_replace_all(coalesce(x, ""), "\\\\[A-Za-z]+", " ")
  map(str_extract_all(x, "[A-Za-z][A-Za-z0-9._]*[A-Za-z0-9]"), function(w) {
    w = tolower(w)
    str_replace(w[!w %in% STOP_WORDS], "(?<=[a-z]{3}[^siu])s$", "")
  })
}

# The three tables of an index: <terms>(term, id, weight), <len>(id, len), <stats>(term, df, idf).
INDEX <- list(passage = c(terms = "terms", stats = "term_stats", len = "passage_len", id = "passage_id"),
              formula = c(terms = "formula_terms", stats = "formula_term_stats", len = "formula_len", id = "group_id"),
              code = c(terms = "code_terms", stats = "code_term_stats", len = "code_len", id = "code_id"))

index_stats <- function(con, ix) {
  dbExecute(con, sprintf("CREATE OR REPLACE TABLE %s AS SELECT %s, sum(weight) AS len FROM %s GROUP BY ALL ORDER BY 1", ix[["len"]], ix[["id"]], ix[["terms"]]))
  dbExecute(con, sprintf(paste("CREATE OR REPLACE TABLE %s AS SELECT term, count(*) AS df,",
                               "ln(1 + ((SELECT count(*) FROM %s) - count(*) + 0.5) / (count(*) + 0.5)) AS idf FROM %s GROUP BY term ORDER BY term"),
                         ix[["stats"]], ix[["len"]], ix[["terms"]]))
}

# Passage term weights from term_fields(term, passage_id, field, tf) and the field weights.
weigh_terms <- function(con, w = FIELD_WEIGHTS) {
  dbWriteTable(con, "field_weights", tibble(field = names(w), w = unname(as.numeric(w))), overwrite = TRUE)
  dbExecute(con, paste("CREATE OR REPLACE TABLE terms AS SELECT term, passage_id, sum(tf * w) AS weight",
                       "FROM term_fields JOIN field_weights USING (field) GROUP BY ALL ORDER BY term, passage_id"))
  index_stats(con, INDEX$passage)
}

q_values <- function(con, q) paste0("(VALUES ", paste0("(", dbQuoteString(con, q), ")", collapse = ", "), ") AS q(term)")

# SQL for (id, bm25) over one index.
bm25_sql <- function(con, ix, q, k1 = BM25_K1, b = BM25_B) sprintf(paste(
  "SELECT t.%2$s, sum(s.idf * t.weight * (%4$f + 1) / (t.weight + %4$f * (1 - %5$f + %5$f * l.len / a.avgdl))) AS bm25",
  "FROM %1$s t JOIN %3$s ON t.term = q.term JOIN %6$s s ON s.term = t.term JOIN %7$s l ON l.%2$s = t.%2$s,",
  "(SELECT avg(len) AS avgdl FROM %7$s) a GROUP BY t.%2$s"),
  ix[["terms"]], ix[["id"]], q_values(con, q), k1, b, ix[["stats"]], ix[["len"]])

query_terms <- function(query) unique(unlist(tokenize(query)))

tag_where <- function(con, tags) {
  tags = keep(tags, function(v) length(v) > 0)
  if (!length(tags)) return("FALSE")
  paste(imap_chr(tags, function(v, f) sprintf("(facet = %s AND value IN (%s))", dbQuoteString(con, f), paste(dbQuoteString(con, v), collapse = ", "))),
        collapse = " OR ")
}

search_passages <- function(con, query, tags = list(), k = BM25_N) scored_passages(con, query, tags, k)$passage_id

# The same with the scores: a data frame (passage_id, score), best first, ties by id.
scored_passages <- function(con, query, tags = list(), k = BM25_N) {
  if (inherits(con, "memory_store")) return(mem_passages(con, query, tags, k))
  q = query_terms(query)
  dbGetQuery(con, sprintf(paste(
    "WITH s AS (%s), g AS (SELECT passage_id, count(*) AS ntag FROM passage_tags WHERE %s GROUP BY passage_id)",
    "SELECT passage_id, s.bm25 * (1 + %f * coalesce(g.ntag, 0)) AS score FROM s LEFT JOIN g USING (passage_id)",
    "ORDER BY score DESC, passage_id LIMIT %d"),
    bm25_sql(con, INDEX$passage, if (length(q)) q else "\u0001"), tag_where(con, tags), TAG_BOOST, as.integer(k)))
}

# The columns of one formula group (labels are the same on every member): every place it occurs.
FORMULA_GROUP_SQL <- paste(
  "f.group_id, first(f.name ORDER BY f.formula_id) AS name, first(f.role ORDER BY f.formula_id) AS role,",
  "first(f.f_design ORDER BY f.formula_id) AS design, first(f.general ORDER BY f.formula_id) AS general,",
  "first(f.latex ORDER BY f.formula_id) AS latex, first(f.symbols ORDER BY f.formula_id) AS symbols,",
  "first(f.condition ORDER BY f.formula_id) AS condition, first(f.passage_id ORDER BY f.formula_id) AS passage_id,",
  "first(d.course ORDER BY f.formula_id) AS course, first(d.title ORDER BY f.formula_id) AS title, count(*) AS places_n,",
  "string_agg(f.doc_id || coalesce(' p. ' || f.page, ' line ' || f.line_from), '; ' ORDER BY f.formula_id) AS places,",
  "list(f.passage_id ORDER BY f.formula_id) AS place_ids")

# Formula groups (general ones) by keywords: name, symbols and the parent passages all count. An
#   empty query lists them by number of places.
find_formulas <- function(con, query, k = BM25_N) scored_formulas(con, query, k)$group_id

# The same with the scores: cols is the SELECT list, "sc.group_id, sc.score" for both (the memory
#   store always returns both).
scored_formulas <- function(con, query, k = BM25_N, cols = "sc.group_id") {
  if (inherits(con, "memory_store")) return(mem_formulas(con, query, k))
  q = query_terms(query)
  sc = if (length(q)) sprintf(paste("WITH fs AS (%s), ps AS (%s),",
    "pg AS (SELECT f.group_id, max(ps.bm25) AS pb FROM formulas f JOIN ps USING (passage_id) GROUP BY ALL),",
    "sc AS (SELECT group_id, coalesce(fs.bm25, 0) + %f * coalesce(pg.pb, 0) AS score FROM fs FULL JOIN pg USING (group_id))"),
    bm25_sql(con, INDEX$formula, q), bm25_sql(con, INDEX$passage, q), PARENT_WEIGHT) else
    "WITH sc AS (SELECT group_id, count(*) * 1.0 AS score FROM formulas WHERE name <> '' GROUP BY group_id)"
  dbGetQuery(con, sprintf("%s SELECT %s FROM sc JOIN formulas f USING (group_id) WHERE f.general
                          GROUP BY sc.group_id, sc.score ORDER BY sc.score DESC, sc.group_id LIMIT %d", sc, cols, as.integer(k)))
}

# The formula groups with a member inside the given passages (or a passage they stand for), in the
#   order of the passages; general ones only by default.
formulas_in_passages <- function(con, passage_ids, general = TRUE) {
  if (inherits(con, "memory_store")) return(mem_formulas_in_passages(con, passage_ids, general))
  if (!length(passage_ids)) return(tibble())
  ids = paste(dbQuoteString(con, passage_ids), collapse = ", ")
  r = dbGetQuery(con, sprintf(paste(
    "WITH m AS (SELECT DISTINCT f.group_id, coalesce(a.passage_id, f.passage_id) AS at FROM formulas f",
    "LEFT JOIN passage_aliases a ON a.alias_id = f.passage_id WHERE coalesce(a.passage_id, f.passage_id) IN (%s)%s)",
    "SELECT %s, list(DISTINCT m.at) AS ats FROM m JOIN formulas f USING (group_id) JOIN docs d ON d.id = f.doc_id GROUP BY f.group_id"),
    ids, if (isTRUE(general)) " AND f.general" else "", FORMULA_GROUP_SQL)) |> as_tibble()
  r |> mutate(at = map_int(ats, function(a) min(match(unlist(a), passage_ids)))) |> arrange(at, group_id) |> select(-at, -ats)
}

find_code <- function(con, query, k = BM25_N) scored_code(con, query, k)$code_id

# The same with the scores: a data frame (code_id, score).
scored_code <- function(con, query, k = BM25_N) {
  if (inherits(con, "memory_store")) return(mem_code(con, query, k))
  q = query_terms(query)
  if (!length(q)) q = "\u0001"
  dbGetQuery(con, sprintf(paste(
    "WITH cs AS (%s), ps AS (%s)",
    "SELECT c.code_id, coalesce(cs.bm25, 0) + %f * coalesce(ps.bm25, 0) AS score FROM code c",
    "LEFT JOIN cs USING (code_id) LEFT JOIN ps USING (passage_id) WHERE c.usable AND (cs.bm25 IS NOT NULL OR ps.bm25 IS NOT NULL)",
    "ORDER BY score DESC, c.code_id LIMIT %d"),
    bm25_sql(con, INDEX$code, q), bm25_sql(con, INDEX$passage, q), PARENT_WEIGHT, as.integer(k)))
}

id_list <- function(con, ids) paste(dbQuoteString(con, ids), collapse = ", ")

# Rows of the given ids, in their order, with a score column.
formula_rows <- function(con, ids, score) {
  if (inherits(con, "memory_store")) return(mem_formula_rows(con, ids, score))
  if (!length(ids)) return(tibble())
  r = dbGetQuery(con, sprintf("SELECT %s FROM formulas f JOIN docs d ON d.id = f.doc_id WHERE f.group_id IN (%s) GROUP BY f.group_id",
                              FORMULA_GROUP_SQL, id_list(con, ids))) |> as_tibble()
  r[match(ids, r$group_id), ] |> mutate(score = score)
}
code_rows <- function(con, ids, score) {
  if (inherits(con, "memory_store")) return(mem_code_rows(con, ids, score))
  if (!length(ids)) return(tibble())
  r = dbGetQuery(con, sprintf("SELECT code_id, doc_id, passage_id, task, packages, functions, code FROM code WHERE code_id IN (%s)",
                              id_list(con, ids))) |> as_tibble()
  r[match(ids, r$code_id), ] |> mutate(score = score)
}

# What a source shows, for each id as given (an alias id shows the passage it duplicates).
passage_cards <- function(con, ids) {
  if (inherits(con, "memory_store")) return(mem_cards(con, ids))
  if (!length(ids)) return(tibble(id = character(), title = character(), markdown = character(), heading_path = character(),
                                  pages = character(), description = character(), text = character()))
  r = dbGetQuery(con, sprintf(paste(
    "SELECT i.id, d.title, d.markdown, p.heading_path, p.pages, p.description, p.text FROM (SELECT unnest([%s]) AS id) i",
    "LEFT JOIN passage_aliases a ON a.alias_id = i.id JOIN passages p ON p.passage_id = coalesce(a.passage_id, i.id)",
    "JOIN docs d ON d.id = p.doc_id"), id_list(con, ids))) |> as_tibble()
  r[match(ids, r$id), ] |> mutate(id = ids, across(-id, function(x) coalesce(x, "")))
}

# The model and dimensions of the store's vectors, or NULL when it has none.
store_vectors <- function(con) {
  if (inherits(con, "memory_store")) return(mem_vectors_meta(con))
  if (!"embed_meta" %in% dbListTables(con)) return(NULL)
  as.list(dbGetQuery(con, "SELECT model, dimensions FROM embed_meta")[1, ])
}

vec_literal <- function(v) sprintf("[%s]::FLOAT[%d]", paste(formatC(v, digits = 9, format = "g"), collapse = ","), length(v))

# The ids of one vector table, nearest first. general: only the formula groups with a general formula.
nearest <- function(con, table, id, qvec, k = VEC_N, general = FALSE) scored_nearest(con, table, id, qvec, k, general)$id

# The same with the similarities: a data frame (id, sim).
scored_nearest <- function(con, table, id, qvec, k = VEC_N, general = FALSE) {
  if (inherits(con, "memory_store")) return(mem_nearest(con, table, qvec, k, general))
  where = if (isTRUE(general)) "group_id IN (SELECT group_id FROM formulas WHERE general)" else "TRUE"
  dbGetQuery(con, sprintf(
    "SELECT %2$s AS id, array_cosine_similarity(vec, %3$s) AS sim FROM %1$s WHERE %4$s ORDER BY sim DESC, id LIMIT %5$d",
    table, id, vec_literal(qvec), where, as.integer(k)))
}

# Reciprocal rank fusion of ranked id vectors: a tibble(id, score), best first, ties by id.
rrf_fuse <- function(lists, weights = rep(1, length(lists)), rrf_k = RRF_K[["hybrid"]]) {
  x = list_rbind(map2(lists, weights, function(ids, w) tibble(id = as.character(ids), part = w / (rrf_k + seq_along(ids)))))
  if (!nrow(x)) return(tibble(id = character(), score = double()))
  x |> group_by(id) |> summarise(score = sum(part), .groups = "drop") |> arrange(desc(score), id)
}

# The embeddings of the search strings: list(v = named by string, mode, note, usd). When there can be
#   none (no vectors in the store, no embedding model or key, a failed call) mode is "keyword" and
#   note says why.
search_vectors <- function(con, texts, mode, profile, key) {
  keyword = function(note = NULL) {
    if (!is.null(note)) message("Searching by keywords only: ", note)
    list(v = NULL, mode = "keyword", note = note, usd = 0)
  }
  if (identical(mode, "keyword")) return(keyword())
  meta = store_vectors(con)
  if (is.null(meta)) return(keyword("the store has no vectors"))
  e = query_embedder(profile, key)
  if (is.null(e)) return(keyword("no embedding model or key"))
  if (!identical(meta$model, e$model) || isTRUE(meta$dimensions != e$dimensions))
    return(keyword("the store's vectors were made with another model: run build/store.R"))
  # the store says what goes in front of a question for its model; the vectors stay named by the texts
  r = tryCatch(e$run(paste0(meta$query_prefix %||% "", texts)), error = function(err) err)
  if (inherits(r, "error")) return(keyword(conditionMessage(r)))
  list(v = set_names(map(seq_along(texts), function(i) r$vectors[i, ]), texts), mode = mode, note = NULL, usd = r$usd)
}

# One call to the worker: the ids it puts first, best first. Never stops a search: on any failure
#   the order is NULL (the fused order stands) and note says why.
rerank_ids <- function(con, question, ids, profile, key) tryCatch({
  p = passage_cards(con, ids)
  user = paste0("Question:\n", question, "\n\nPassages:\n\n", paste0("[P", seq_along(ids), "] ", p$heading_path, "\nDescription: ",
                p$description, "\n", str_sub(p$text, 1L, RERANK_TEXT_CHARS), collapse = "\n\n"))
  r = call_model(call_model_for(profile, "rerank"), "rerank", read_reflex("rerank.md"), user, key, RERANK_SCHEMA)
  best = tryCatch(as.character(unlist(parse_json_reply(r)$best)), error = function(e) character())
  n = suppressWarnings(as.integer(str_match(str_trim(best), "^\\[?[Pp](\\d+)\\]?$")[, 2]))
  n = unique(n[!is.na(n) & n >= 1L & n <= length(ids)])
  if (!length(n)) message("Rerank: the reply could not be used; keeping the search order.")
  list(order = if (length(n)) ids[head(n, RERANK_KEEP)], calls = 1L, usd = attr(r, "usage")$usd %||% 0,
       note = if (!length(n)) "the reranking reply could not be used")
}, error = function(e) {
  message("Rerank failed; keeping the search order: ", conditionMessage(e))
  list(order = NULL, calls = 1L, usd = 0, note = conditionMessage(e))
})

# The search. queries: the strings to search (each with weight 1); question: searched too, with
#   weight RAW_WEIGHT, and what the rerank judges against. k: passages, or c(passages =, formulas =,
#   code =). mode: "hybrid", "keyword" or "vector" (the tests); "agent" searches as "hybrid". Returns list(passages (with their
#   text), formulas, code, cards (what each source shows, by passage id), mode, note, reranked,
#   rerank_note, calls (model calls made: the rerank), usd (embedding and rerank), functions (every
#   R function in the library's code, for the answer check)).
search_library <- function(con, queries, k = SEARCH_K, question = queries[1], tags = list(), profile = MODEL_PROFILE,
                           key = profile_key(profile), mode = RETRIEVAL_MODE, rerank = RERANK) {
  if (identical(mode, "agent")) mode = "hybrid"   # agent mode (R/agent.R) searches as hybrid, falling back to keywords
  k = as.list(replace(SEARCH_K, if (is.null(names(k))) "passages" else names(k), k))
  w = c(set_names(rep(1, length(queries)), queries), set_names(RAW_WEIGHT, question %||% ""))
  w = w[nzchar(str_squish(names(w))) & !duplicated(names(w))]
  vx = if (length(w)) search_vectors(con, names(w), mode, profile, key) else list(mode = "keyword", usd = 0)
  fuse = function(bm, vec) {
    runs = unlist(imap(w, function(wt, q) compact(list(if (vx$mode != "vector") list(ids = bm(q), wt = wt * KEYWORD_WEIGHT),
                                                       if (!is.null(vx$v[[q]])) list(ids = vec(vx$v[[q]]), wt = wt)))), recursive = FALSE)
    rrf_fuse(map(runs, "ids"), map_dbl(runs, "wt"), RRF_K[[vx$mode]])
  }
  P = fuse(function(q) search_passages(con, q, tags), function(v) nearest(con, "passage_vec", "passage_id", v))
  rr = if (isTRUE(rerank) && k$passages > 0 && nrow(P) > 1) rerank_ids(con, question, head(P$id, RERANK_CANDIDATES), profile, key)
  if (length(rr$order)) P = rrf_fuse(list(P$id, rr$order), c(1, RERANK_WEIGHT), RRF_K[[vx$mode]])
  P = tibble(passage_id = P$id, score = P$score, doc_id = str_remove(P$id, "[#.][^#.]*$")) |>   # file names may hold "#"
    group_by(doc_id) |> filter(row_number() <= PER_DOC) |> ungroup() |> head(k$passages)
  Fs = if (!length(w)) tibble(id = find_formulas(con, "", k$formulas), score = NA_real_) else if (k$formulas > 0)
    fuse(function(q) find_formulas(con, q), function(v) nearest(con, "formula_vec", "group_id", v, general = TRUE))
  inp = if (nrow(P)) formulas_in_passages(con, head(P$passage_id, FORMULA_PASSAGES))[["group_id"]]
  fid = head(unique(c(head(Fs$id, ceiling(k$formulas * 0.8)), inp, Fs$id)), k$formulas)
  Ks = if (k$code > 0 && length(w)) fuse(function(q) find_code(con, q), function(v) nearest(con, "code_vec", "code_id", v)) |> head(k$code)
  Fm = formula_rows(con, fid, Fs$score[match(fid, Fs$id)])
  Kc = code_rows(con, Ks$id, Ks$score)
  cards = passage_cards(con, unique(c(P$passage_id, Fm[["passage_id"]], Kc[["passage_id"]])))
  list(passages = left_join(P, cards, by = c(passage_id = "id")), formulas = Fm, code = Kc, cards = cards, mode = vx$mode,
       note = vx$note, reranked = !is.null(rr$order), rerank_note = rr$note, calls = rr$calls %||% 0L,
       usd = sum(vx$usd, rr$usd, na.rm = TRUE), functions = library_functions(con))
}

# Every R function named in the library's code.
library_functions <- function(con) {
  if (inherits(con, "memory_store")) return(mem_functions(con))
  dbGetQuery(con, "SELECT DISTINCT fn FROM code_functions WHERE fn IS NOT NULL")$fn
}

# The ids of the store's private documents (markdown file name starting with prefix). The public store
#   must have none: the app refuses to start under the public profile otherwise.
store_private_docs <- function(con, prefix = "private_") {
  if (inherits(con, "memory_store")) return(mem_private_docs(con, prefix))
  dbGetQuery(con, sprintf("SELECT id FROM docs WHERE starts_with(regexp_replace(markdown, '^.*/', ''), %s) ORDER BY id",
                          dbQuoteString(con, prefix)))$id
}

# Documents, passages, formulas and usable code blocks per source.
library_counts <- function(con) if (inherits(con, "memory_store")) mem_counts(con) else dbGetQuery(con, paste(
  "SELECT d.source, count(DISTINCT d.id) AS Documents,",
  "(SELECT count(*) FROM passages p WHERE p.source = d.source) AS Passages,",
  "(SELECT count(*) FROM formulas f WHERE f.source = d.source) AS Formulas,",
  "(SELECT count(*) FROM code c WHERE c.source = d.source AND c.usable) AS \"Code examples\"",
  "FROM docs d GROUP BY d.source ORDER BY d.source")) |> as_tibble()

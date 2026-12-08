# llm.R: the question-answering logic. plan_question() (one model call), query_vectors() (one
#   embedding call), gather_ranked() (the store, no model), rerank_passages() (one model call),
#   gather() (what the answer is given), answer_question() (one model call) and ask(), which runs them with the check and the
#   rendering of R/render.R. The model is called through ellmer only; the key is passed to each call
#   as credentials and never kept. Function definitions and constants only.

LLM_MAX_TOKENS <- c(plan = 4000L, rerank = 4000L, answer = 16000L, judge = 6000L, report = 32000L)   # thinking counts against these
LLM_ROLE <- c(plan = "retrieve", rerank = "retrieve", answer = "answer", judge = "answer", report = "answer")   # the profile entry each kind of call uses
RERANK_CANDIDATES <- 40L   # passages the reranking model sees
RERANK_KEEP <- 12L         # passages it picks, best first; the others keep the fused order after them
RERANK_TEXT_CHARS <- 600L  # of each passage's text
LLM_TIMEOUT_S <- 600
INTENTS <- c("formula", "code", "advice", "concept")
MODES <- c("lookup", "advice")   # lookup: the answer is in the library; advice: a situation to weigh (www/reflexes/advise.md)
ADVICE_KINDS <- c("guidance", "worked example", "definition")   # kinds of passage raised in the ranking for advice
GATHER_ADVICE_PASSAGES <- 12L
PLAN_LIMITS <- c(tse = 2L, stage = 2L, design = 2L, topic = 3L)
PLAN_QUERIES <- 3L        # per part
PLAN_PARTS <- 4L          # a message with more distinct questions is answered for the first PLAN_PARTS
SEARCH_DEPTH <- 30L      # passages per query before fusion
RRF_K <- 60              # reciprocal rank fusion: score = sum of 1 / (RRF_K + rank)
GATHER_RAW_WEIGHT <- 3        # the question itself, always fused in as one more query, with this weight (at least 1);
                              #   3 chosen on the 100 planned gold questions (hit@5 0.70 with 0, 0.81 with 3)
GATHER_PER_DOC <- 2L         # 2 found the gold document more often than 3 (hit@10 0.914 against 0.895 on the gold questions)
# What gather() keeps, for a message of one part and per part of a message of several.
GATHER_PASSAGES <- c(one = 10L, part = 6L)
GATHER_FORMULAS <- c(one = 5L, part = 3L)            # found by the formula query
GATHER_FORMULA_PASSAGES <- c(one = 5L, part = 3L)    # general formulas inside the top passages are added
GATHER_FORMULAS_MAX <- c(one = 6L, part = 3L)        # formulas kept, one per group
GATHER_CODE <- c(one = 4L, part = 2L)
GATHER_FORMULA_CODE <- 3L                            # code found for a part's formulas, so each formula gets an R example
SOURCE_TEXT_CHARS <- 3000L

.store <- new.env(parent = emptyenv())

store_con <- function() {
  if (is.null(.store$con) || !DBI::dbIsValid(.store$con)) .store$con = store_connect(STORE_PATH)
  .store$con
}

# One entry of the profile ("retrieve", "answer" or "embed"); an entry still holding <placeholders>
#   stops with a plain message.
profile_model <- function(profile = MODEL_PROFILE, role = "answer") {
  m = MODEL_PROFILES[[profile]][[role]]
  if (is.null(m)) stop("There is no '", role, "' entry for profile '", profile, "' in MODEL_PROFILES (app.R).", call. = FALSE)
  ph = placeholders(m)
  if (length(ph)) stop("The '", profile, "' profile is not filled in yet: set ", paste0(role, "$", ph, collapse = ", "),
                       " in MODEL_PROFILES in app.R.", call. = FALSE)
  m
}

# The model a kind of call uses.
call_model_for <- function(profile, kind) profile_model(profile, LLM_ROLE[[kind]])

read_reflex <- function(name) paste(readLines(file.path(REFLEX_DIR, name), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
read_vocab <- function() utils::read.csv(VOCAB_CSV, colClasses = "character", encoding = "UTF-8")

# The ellmer chat for one kind of call. Anthropic structured output goes in output_config: ellmer
#   0.4.2's chat_structured() forces a tool choice, which Claude Sonnet 5.5 refuses (HTTP 400).
model_chat <- function(m, kind, system, key, schema = NULL) {
  if (is.null(key) || !nzchar(key)) stop("No key: set ", KEY_ENV, " or pass key =.", call. = FALSE)
  effort = if (is.na(m$effort[kind] %||% NA)) NULL else unname(m$effort[kind])
  params = ellmer::params(max_tokens = LLM_MAX_TOKENS[[kind]])
  switch(m$api,
    anthropic = {
      oc = compact(list(effort = effort, format = if (!is.null(schema) && m$json == "output_config") list(type = "json_schema", schema = schema)))
      ellmer::chat_anthropic(system_prompt = system, model = m$id, base_url = m$base_url, params = params,
                             api_args = compact(list(output_config = if (length(oc)) oc)), credentials = function() key, echo = "none")
    },
    openai = ellmer::chat_openai_compatible(
      base_url = m$base_url, name = sub("^[a-z]+://([^/]+).*$", "\\1", m$base_url), system_prompt = system,
      credentials = function() key, model = m$id, params = params, echo = "none",
      api_args = compact(list(reasoning_effort = effort,
                              response_format = if (!is.null(schema) && m$json == "response_format")
                                list(type = "json_schema", json_schema = list(name = "reply", schema = schema, strict = TRUE))))),
    stop("The profile's api is '", m$api, "'; it must be 'anthropic' or 'openai'.", call. = FALSE))
}

# Tokens, seconds and an approximate cost of a finished chat.
chat_usage <- function(chat, m, t0) {
  tk = chat$get_tokens()
  tok = c(input = sum(tk$input), output = sum(tk$output), cached = sum(tk$cached_input))
  list(tokens = tok, sec = as.numeric(difftime(Sys.time(), t0, units = "secs")), usd = sum(tok * m$price[names(tok)]) / 1e6)
}

# A failed call's message with the key removed. When the endpoint refuses a feature, say which of the
#   profile's three settings to change (app.R): nothing is switched off silently.
call_error <- function(e, key) {
  msg = gsub(key, "[key]", conditionMessage(e), fixed = TRUE)
  hint = c("response_format|json_schema|output_config|structured" = "set json = \"prompt\"",
           "stream" = "set stream = FALSE", "reasoning|effort" = "set effort = NULL")
  h = hint[map_lgl(names(hint), function(rx) grepl(rx, msg, ignore.case = TRUE))]
  if (length(h)) paste0(msg, "\nIf the endpoint does not support this, ", paste(h, collapse = " or "), " in this profile in app.R.") else msg
}

# One call: the reply text with attribute usage.
call_model <- function(m, kind, system, user, key, schema = NULL) {
  chat = model_chat(m, kind, system, key, schema)
  t0 = Sys.time()
  old = options(ellmer_timeout_s = LLM_TIMEOUT_S)
  on.exit(options(old), add = TRUE)
  txt = tryCatch(chat$chat(user), error = function(e) stop(call_error(e, key), call. = FALSE))
  structure(as.character(txt), usage = chat_usage(chat, m, t0))
}

parse_json_reply <- function(txt) {
  j = str_sub(txt, str_locate(txt, fixed("{"))[1], str_locate_all(txt, fixed("}"))[[1]] |> (function(x) x[nrow(x), 1])())
  tryCatch(jsonlite::fromJSON(j, simplifyVector = TRUE), error = function(e) stop("The model's reply is not valid JSON.", call. = FALSE))
}

# ---- plan ---------------------------------------------------------------------------------------------------

plan_schema <- function(v) {
  arr = function(items) list(type = "array", items = items)
  enum = function(x) list(type = "string", enum = as.list(x))
  f = names(PLAN_LIMITS)
  tags = list(type = "object", additionalProperties = FALSE, required = as.list(f),
              properties = set_names(map(f, function(x) arr(enum(v$value[v$facet == x]))), f))
  part = list(type = "object", additionalProperties = FALSE, required = list("question", "queries", "formula_query", "code_query"),
              properties = list(question = list(type = "string"), queries = arr(list(type = "string")),
                                formula_query = list(type = "string"), code_query = list(type = "string")))
  list(type = "object", additionalProperties = FALSE,
       required = list("mode", "decision", "error_sources", "intents", "tags", "parts", "more_than_four"),
       properties = list(mode = enum(MODES), decision = list(type = "string"), error_sources = arr(enum(v$value[v$facet == "tse"])),
                         intents = arr(enum(INTENTS)), tags = tags, parts = arr(part), more_than_four = list(type = "boolean")))
}

# Fields checked in R: unknown intents and tag values are dropped (and listed in $dropped); at most
#   PLAN_PARTS parts. A single part searches with the whole message as its question. $queries,
#   $formula_query and $code_query join the parts', for reports.
clean_plan <- function(p, v, question) {
  tags = imap(PLAN_LIMITS, function(lim, f) unique(as.character(unlist(p$tags[[f]]))))
  ok = imap(tags, function(x, f) head(x[x %in% v$value[v$facet == f]], PLAN_LIMITS[[f]]))
  raw = if (is.data.frame(p$parts)) pmap(p$parts, list) else p$parts %||% list()
  parts = map(raw, function(x) {
    q = str_squish(as.character(x$question %||% ""))
    qs = head(discard(str_squish(as.character(unlist(x$queries))), function(y) !nzchar(y)), PLAN_QUERIES)
    list(question = q, queries = if (length(qs)) qs else q,
         formula_query = str_squish(as.character(x$formula_query %||% "")), code_query = str_squish(as.character(x$code_query %||% "")))
  }) |> discard(function(x) !any(nzchar(c(x$question, x$queries))))
  more = isTRUE(p$more_than_four) || length(parts) > PLAN_PARTS
  parts = head(parts, PLAN_PARTS)
  if (!length(parts)) parts = list(list(question = question, queries = question, formula_query = "", code_query = ""))
  if (length(parts) == 1L) parts[[1]]$question = question
  first = function(x) { x = x[nzchar(x)]; if (length(x)) x[1] else "" }
  list(question = question, mode = if (identical(as.character(p$mode %||% ""), "advice")) "advice" else "lookup",
       decision = str_squish(as.character(p$decision %||% "")[1]),
       error_sources = intersect(as.character(unlist(p$error_sources)), setdiff(v$value[v$facet == "tse"], "none")),
       intents = intersect(as.character(unlist(p$intents)), INTENTS), tags = ok, parts = parts,
       more_than_four = more, queries = unique(unlist(map(parts, "queries"))),
       formula_query = first(map_chr(parts, "formula_query")), code_query = first(map_chr(parts, "code_query")),
       dropped = unlist(imap(tags, function(x, f) if (length(setdiff(x, ok[[f]]))) paste0(f, ": ", setdiff(x, ok[[f]])))))
}

# No sampling setting is sent: ellmer's params(temperature =) exists, but Claude Sonnet 5.5 refuses a
#   non-default temperature (HTTP 400), and API version 2026-10-21 refuses it on every model.
plan_request <- function(question, context = NULL, my_data = NULL) {
  v = read_vocab()
  w = v[v$facet %in% names(PLAN_LIMITS), ]
  list(v = v, schema = plan_schema(v), user = paste0(context_text(context), question, survey_text(my_data)),
       system = paste0(read_reflex("plan.md"), "\n\nVocabulary (facet: value: definition):\n",
                       paste(w$facet, w$value, w$definition, sep = ": ", collapse = "\n")))
}

plan_from_reply <- function(r, req, question) structure(clean_plan(parse_json_reply(r), req$v, question), usage = attr(r, "usage"))

# A reply that is not valid JSON (possible when the profile's json is "prompt") is asked for once more.
JSON_AGAIN <- "\n\nYour last reply was not one valid JSON object. Reply again with the JSON object only: no words before or after it, no code fence."

# Usage of two calls made for one purpose, added up.
add_usage <- function(a, b) if (is.null(a)) b else list(tokens = a$tokens + b$tokens, sec = a$sec + b$sec, usd = a$usd + b$usd)

# One call whose reply must be a JSON object (the plan, the judges): the parsed reply with attribute
#   usage, asked for once more when the reply is not valid JSON; the usage counts both calls.
call_json <- function(m, kind, system, user, key, schema = NULL) {
  r = call_model(m, kind, system, user, key, schema)
  tryCatch(structure(parse_json_reply(r), usage = attr(r, "usage")), error = function(e) {
    r2 = call_model(m, kind, system, paste0(user, JSON_AGAIN), key, schema)
    structure(parse_json_reply(r2), usage = add_usage(attr(r, "usage"), attr(r2, "usage")))
  })
}

plan_question <- function(question, profile = MODEL_PROFILE, key = Sys.getenv(KEY_ENV), context = NULL, my_data = NULL) {
  req = plan_request(question, context, my_data)
  j = call_json(call_model_for(profile, "plan"), "plan", req$system, req$user, key, req$schema)
  structure(clean_plan(j, req$v, question), usage = attr(j, "usage"))
}

# The mode the person chose on the Ask tab ("lookup" or "advice") replaces the plan's; anything else leaves it.
force_mode <- function(plan, mode = NULL) {
  if (!is.null(mode) && mode %in% MODES) plan$mode = mode
  plan
}

# ---- gather -------------------------------------------------------------------------------------------------

# The parts of a plan; a plan made without parts (an older plan, or a test's) is one part.
plan_parts <- function(plan) plan$parts %||%
  list(list(question = plan$question, queries = plan$queries, formula_query = plan$formula_query %||% "", code_query = plan$code_query %||% ""))

# The strings a part searches formulas and code with.
part_formula_query <- function(part) if (nzchar(part$formula_query)) part$formula_query else paste(part$queries, collapse = " ")
part_code_query <- function(part) if (nzchar(part$code_query)) part$code_query else paste(part$queries, collapse = " ")

# Every string of a plan that is searched by meaning, so that one call embeds them all.
plan_texts <- function(plan) {
  x = unlist(map(plan_parts(plan), function(p) c(p$queries, p$question, part_formula_query(p), part_code_query(p))))
  unique(x[nzchar(x)])
}

# The embeddings of a plan's searches: list(v = named by search string, mode, note, usd). When there
#   can be none (the store has no vectors, no embedding model or key, or the call fails) mode is
#   "keyword" and note says why: the question is still answered. embedder: query_embedder().
query_vectors <- function(con, plan, embedder = NULL, mode = RETRIEVAL_MODE) {
  keyword = function(note = NULL) {
    if (!is.null(note)) message("Searching by keywords only: ", note)
    list(v = NULL, mode = "keyword", note = note, usd = 0)
  }
  if (!identical(mode, "hybrid")) return(keyword())
  meta = store_vectors(con)
  if (is.null(meta)) return(keyword("the store has no vectors"))
  if (is.null(embedder)) return(keyword("no embedding model or key"))
  if (!identical(meta$model, embedder$model) || isTRUE(meta$dimensions != embedder$dimensions))
    return(keyword("the store's vectors were made with another model: run build/03_store.R embed"))
  texts = plan_texts(plan)
  r = tryCatch(embedder$run(texts), error = function(e) e)
  if (inherits(r, "error")) return(keyword(conditionMessage(r)))
  list(v = set_names(map(seq_len(nrow(r$vectors)), function(i) r$vectors[i, ]), texts), mode = "hybrid", note = NULL, usd = r$usd)
}

# One part's passages, ranked: its queries and its own question (its words find the document it came
#   from best, so it is always searched, with weight raw_weight), fused. With vectors, each string
#   brings a keyword list and a meaning list.
part_ranked <- function(con, part, tags, raw_weight, v = NULL) {
  w = c(set_names(rep(1, length(part$queries)), part$queries), set_names(max(1, raw_weight), part$question))
  w = w[nzchar(names(w)) & !duplicated(names(w))]
  runs = unlist(imap(w, function(wt, q) {
    hybrid = !is.null(v[[q]])
    bm = search_passages(con, q, tags = tags, k = if (hybrid) HYBRID_BM25_N else SEARCH_DEPTH)$passage_id
    map(c(list(bm), if (hybrid) list(vector_passages(con, v[[q]], HYBRID_VEC_N))), function(ids) list(ids = ids, wt = wt))
  }), recursive = FALSE)
  f = rrf_fuse(map(runs, "ids"), map_dbl(runs, "wt"), if (is.null(v)) RRF_K else HYBRID_RRF_K)
  tibble(passage_id = f$id, rrf = f$score, doc_id = str_remove(f$id, "#[^#]*$"))   # file names may hold a "#"
}

# The passages kept from a part's ranking: at most GATHER_PER_DOC per document, the first k.
keep_passages <- function(ranked, k) ranked |> group_by(doc_id) |> filter(row_number() <= GATHER_PER_DOC) |> ungroup() |> head(k)

# One part's formulas: those found by its formula query, then the general ones inside its top
#   passages, one per group. With one part the formula query runs when the plan wants a formula
#   (falling back on the queries); with several, for each part that has a formula query.
part_formulas <- function(con, part, P, n, want, v = NULL) {
  q = part_formula_query(part)
  Fm = bind_rows(if (want) { if (is.null(v[[q]])) find_formulas(con, q, k = GATHER_FORMULAS[[n]]) else
                             find_formulas_hybrid(con, q, v[[q]], k = GATHER_FORMULAS[[n]]) },
                 formulas_in_passages(con, head(P$passage_id, GATHER_FORMULA_PASSAGES[[n]])))
  if (nrow(Fm)) Fm |> distinct(group_id, .keep_all = TRUE) |> head(GATHER_FORMULAS_MAX[[n]]) else Fm
}

# One part's code: by its code query when it wants code, and, when it wants a formula, by the
#   formula query and the names of the formulas found (GATHER_FORMULA_CODE blocks).
part_code <- function(con, part, n, want, want_f, Fm, v = NULL) {
  q = part_code_query(part)
  f = part_formula_query(part)
  fq = paste(c(f, if (nrow(Fm)) Fm$name), collapse = " ")   # by meaning, the formula query stands for it
  find = function(query, qvec, k) if (is.null(qvec)) find_code(con, query, k = k) else find_code_hybrid(con, query, qvec, k = k)
  bind_rows(if (want) find(q, v[[q]], GATHER_CODE[[n]]), if (want_f) find(fq, v[[f]], GATHER_FORMULA_CODE))
}

# Each part's passages, ranked in full. Advice raises guidance, worked examples and definitions
#   (never filters).
gather_ranked <- function(con, plan, vectors = NULL, raw_weight = GATHER_RAW_WEIGHT) {
  tags = if (identical(plan$mode, "advice")) c(plan$tags, list(kind = ADVICE_KINDS)) else plan$tags
  map(plan_parts(plan), function(pt) part_ranked(con, pt, tags, raw_weight, vectors$v))
}

# ---- rerank -------------------------------------------------------------------------------------------------

# The passages the reranking model sees: the parts' rankings taking turns, no passage twice.
rerank_ids <- function(ranked) {
  x = list_rbind(map(ranked, function(r) tibble(passage_id = r$passage_id, turn = seq_len(nrow(r)))))
  if (!nrow(x)) return(character())
  head(unique(x$passage_id[order(x$turn)]), RERANK_CANDIDATES)
}

rerank_request <- function(con, question, ids, context = NULL) {
  p = passages_by_id(con, ids, 0)
  blocks = paste0("[P", seq_along(ids), "] ", p$heading_path, "\nDescription: ", p$description, "\n", str_sub(p$text, 1L, RERANK_TEXT_CHARS))
  list(ids = ids, system = read_reflex("rerank.md"),
       schema = list(type = "object", additionalProperties = FALSE, required = list("best"),
                     properties = list(best = list(type = "array", items = list(type = "string")))),
       user = paste0(if (nzchar(context_text(context))) context_text(context) else "Question:\n", question,
                     "\n\nPassages:\n\n", paste(blocks, collapse = "\n\n")))
}

# The passage ids the reply picked, best first. An id that was not shown is dropped; NULL when the
#   reply holds nothing usable.
rerank_order <- function(reply, ids) {
  best = tryCatch(as.character(unlist(parse_json_reply(reply)$best)), error = function(e) character())
  n = suppressWarnings(as.integer(str_match(str_trim(best), "^\\[?[Pp](\\d+)\\]?$")[, 2]))
  n = unique(n[!is.na(n) & n >= 1L & n <= length(ids)])
  if (length(n)) ids[head(n, RERANK_KEEP)] else NULL
}

# What gather() is told about a rerank: the order (NULL keeps the fused one), the calls made, usage.
rerank_result <- function(reply, req) {
  force(reply)   # the call is made here, so that its failure is a failure and not an unusable reply
  order = rerank_order(reply, req$ids)
  if (is.null(order)) message("Rerank: the reply could not be used; keeping the search order.")
  list(order = order, calls = 1L, usage = attr(reply, "usage"), note = if (is.null(order)) "the reranking reply could not be used")
}
rerank_failed <- function(e) {
  message("Rerank failed; keeping the search order: ", conditionMessage(e))
  list(order = NULL, calls = 1L, usage = NULL, note = conditionMessage(e))
}

# One call per question to the retrieve model. Never stops a question: on any failure the fused
#   order stands.
rerank_passages <- function(con, plan, ranked, profile = MODEL_PROFILE, key = Sys.getenv(KEY_ENV), context = NULL) {
  ids = rerank_ids(ranked)
  if (length(ids) < 2L) return(NULL)
  tryCatch({
    req = rerank_request(con, plan$question, ids, context)
    rerank_result(call_model(call_model_for(profile, "rerank"), "rerank", req$system, req$user, key, req$schema), req)
  }, error = rerank_failed)
}

rerank_passages_async <- function(con, plan, ranked, profile, key, context = NULL) {
  ids = rerank_ids(ranked)
  if (length(ids) < 2L) return(promises::promise_resolve(NULL))
  req = rerank_request(con, plan$question, ids, context)
  promises::catch(
    promises::then(call_model_async(call_model_for(profile, "rerank"), "rerank", req$system, req$user, key, req$schema),
                   function(r) rerank_result(r, req)),
    rerank_failed)
}

# The picked passages first, in the picked order; the rest as they were.
apply_order <- function(P, order) if (is.null(order)) P else arrange(P, coalesce(match(passage_id, order), length(order) + 1L))

# ---- what the answer is given -------------------------------------------------------------------------------

# Each part is searched separately (GATHER_PASSAGES etc. per part), then duplicates are removed.
#   pin: a formula group (a row of find_formulas()) given first, as F1, whatever the search finds.
#   vectors: query_vectors(); NULL searches by keywords. ranked: gather_ranked(), made here when not
#   given. rerank: rerank_passages(), or NULL.
gather <- function(con, plan, raw_weight = GATHER_RAW_WEIGHT, pin = NULL, vectors = NULL, ranked = NULL, rerank = NULL) {
  v = vectors$v
  parts = plan_parts(plan)
  n = if (length(parts) == 1L) "one" else "part"
  one = n == "one"
  # advice: the parts are the angles of one decision; GATHER_ADVICE_PASSAGES are kept in all, the
  #   reranked ones first and then the parts taking turns, GATHER_PER_DOC holding across the parts (each
  #   part searches for all of them, so the turns can fill what one document's cap leaves)
  advice = identical(plan$mode, "advice")
  ranked = ranked %||% gather_ranked(con, plan, vectors, raw_weight)
  kp = if (advice) GATHER_ADVICE_PASSAGES else GATHER_PASSAGES[[n]]
  want_f = map_lgl(parts, function(pt) if (one) "formula" %in% plan$intents || !is.null(pin) || (advice && nzchar(pt$formula_query)) else nzchar(pt$formula_query))
  Ps = map(ranked, function(r) keep_passages(apply_order(r, rerank$order), kp))
  P = bind_rows(map(Ps, function(x) mutate(x, turn = row_number()))) |> distinct(passage_id, .keep_all = TRUE)
  if (advice) P = P |> arrange(turn) |> apply_order(rerank$order) |> group_by(doc_id) |>
    filter(row_number() <= GATHER_PER_DOC) |> ungroup() |> head(GATHER_ADVICE_PASSAGES)
  Fp = pmap(list(parts, Ps, want_f), function(pt, pp, w) part_formulas(con, pt, pp, n, w, v))
  Fm = bind_rows(pin, Fp)
  Fm = if (nrow(Fm)) Fm |> distinct(group_id, .keep_all = TRUE) |> mutate(fid = paste0("F", row_number())) else tibble()
  Kc = bind_rows(pmap(list(parts, want_f, Fp), function(pt, w, f)
    part_code(con, pt, n, if (one) "code" %in% plan$intents else nzchar(pt$code_query), w, bind_rows(pin, f), v)))
  if (nrow(Kc)) Kc = Kc |> distinct(code_id, .keep_all = TRUE) |> mutate(cid = paste0("C", row_number()))
  col = function(d, x) if (x %in% names(d)) d[[x]] else character()
  src = bind_rows(tibble(kind = "passage", passage_id = P$passage_id, ref = P$passage_id),
                  tibble(kind = "formula", passage_id = col(Fm, "passage_id"), ref = col(Fm, "fid")),
                  tibble(kind = "code", passage_id = col(Kc, "passage_id"), ref = col(Kc, "cid"))) |>
    mutate(label = paste0("S", row_number()), .before = 1)
  cards = map(src$passage_id, function(p) source_card(con, p) %||% list())
  src = src |> mutate(doc_id = str_remove(passage_id, "#.*$"), title = map_chr(cards, function(x) x$title %||% ""),
                      markdown = map_chr(cards, function(x) x$markdown %||% ""), heading = map_chr(cards, function(x) x$heading_path %||% ""),
                      pages = map_chr(cards, function(x) x$pages %||% ""), description = map_chr(cards, function(x) x$description %||% ""),
                      text = map_chr(cards, function(x) x$text %||% ""))
  list(plan = plan, sources = src, formulas = Fm, code = Kc,
       retrieval = list(mode = vectors$mode %||% "keyword", note = vectors$note, embed_usd = vectors$usd %||% 0,
                        reranked = !is.null(rerank$order), rerank_note = rerank$note, rerank_calls = rerank$calls %||% 0L,
                        rerank_usage = rerank$usage),
       known_fns = dbGetQuery(con, "SELECT DISTINCT fn FROM code_functions WHERE fn IS NOT NULL")$fn)
}

# The sources as the answering model reads them.
sources_text <- function(g) {
  s = g$sources
  pmap_chr(list(s$label, s$kind, s$ref, s$title, s$heading, s$pages, s$text), function(l, k, r, ti, h, pg, tx) {
    head_line = paste(discard(c(ti, h, pg), function(x) !nzchar(x)), collapse = " | ")
    switch(k,
      passage = paste0("[", l, "] ", head_line, "\n", str_trunc(tx, SOURCE_TEXT_CHARS)),
      formula = with(g$formulas[g$formulas$fid == r, ], paste0(
        "[", l, "] Formula ", r, ": ", name, ". Role: ", role, "; design: ", design, "; general: ", general,
        if (nzchar(coalesce(symbols, ""))) paste0("\nSymbols: ", symbols) else "",
        if (nzchar(coalesce(condition, ""))) paste0("\nCondition: ", condition) else "",
        "\nOccurs in: ", places, "\nLaTeX (for reading only; show it with the token {{F:", r, "}}): ", latex)),
      code = with(g$code[g$code$cid == r, ], paste0("[", l, "] R code ", r, " from ", head_line, ": ", task,
                                                    "\nPackages: ", packages, "\n```r\n", code, "\n```")))
  }) |> paste(collapse = "\n\n")
}

# ---- answer and ask -----------------------------------------------------------------------------------------

# A follow-up: the previous question and answer (the answer cut to CONTEXT_ANSWER_CHARS).
# A follow-up: the last CONTEXT_TURNS questions and answers (each answer cut to CONTEXT_ANSWER_CHARS),
#   so a discussion can build. context is list(turns = list(list(question, answer), ...)); the older
#   list(question, answer) is one turn.
CONTEXT_ANSWER_CHARS <- 1500L
CONTEXT_TURNS <- 3L
context_turns <- function(context) {
  if (is.null(context)) return(list())
  if (!is.null(context$turns)) return(tail(context$turns, CONTEXT_TURNS))
  if (nzchar(context$question %||% "")) list(context[c("question", "answer")]) else list()
}
add_turn <- function(context, question, answer) list(turns = tail(c(context_turns(context), list(list(question = question, answer = answer))), CONTEXT_TURNS))
context_text <- function(context) {
  t = context_turns(context)
  if (!length(t)) return("")
  paste0(paste(map_chr(t, function(x) paste0("Earlier question:\n", x$question, "\n\nEarlier answer:\n", str_trunc(x$answer %||% "", CONTEXT_ANSWER_CHARS))),
               collapse = "\n\n"),
         "\n\nThe new question follows up on that exchange.\n\nQuestion:\n")
}

# The person's own design variables (My data on the Ask page), for the R code; empty fields left out.
# My survey on the Ask page: the survey in the person's words (SURVEY_KEYS), then the columns of their
#   data file, for the R code. Empty fields are left out.
DATA_FIELDS <- c(population = "Who the survey is about", selection = "How people were chosen",
                 collection = "How they answered", counts = "How many were selected and how many answered",
                 estimates = "What must be estimated, and for which groups", limits = "Limits (budget, time, what cannot change)",
                 design = "About the design",
                 weight = "Weight variable", strata = "Strata variable", cluster = "Cluster (PSU) variable",
                 fpc = "Population size (finite population correction) variable", replicates = "Replicate weight variables",
                 outcomes = "Outcome variables")
SURVEY_KEYS <- c("population", "selection", "collection", "counts", "estimates", "limits", "design")
fields_block <- function(my_data, keys, head) {
  x = keep(my_data %||% list(), function(v) is.character(v) && nzchar(str_squish(v)))
  x = x[intersect(keys, names(x))]
  if (!length(x)) return("")
  paste0("\n\n", head, "\n", paste0("- ", DATA_FIELDS[names(x)], ": ", str_squish(unlist(x)), collapse = "\n"))
}
survey_text <- function(my_data) fields_block(my_data, SURVEY_KEYS, "The person's survey (take it into account):")
data_text <- function(my_data) paste0(survey_text(my_data),
  fields_block(my_data, setdiff(names(DATA_FIELDS), SURVEY_KEYS), "The person's data (use these names in any R code):"))

# Advice: the decision and the sources of error the plan named.
advice_text <- function(plan) {
  if (!identical(plan$mode, "advice")) return("")
  paste0(if (nzchar(plan$decision %||% "")) paste0("\n\nThe decision the person faces: ", plan$decision) else "",
         if (length(plan$error_sources)) paste0("\nSources of error at stake: ", paste(plan$error_sources, collapse = ", ")) else "")
}

# What the answering model is told: advise.md for advice, answer.md for a lookup.
answer_reflex <- function(plan) read_reflex(if (identical(plan$mode, "advice")) "advise.md" else "answer.md")

# A message of several parts: the parts to answer, each under its own heading.
parts_text <- function(plan) {
  parts = plan_parts(plan)
  if (identical(plan$mode, "advice")) return("")   # an advice plan's parts are search angles, not separate questions
  more = if (isTRUE(plan$more_than_four)) paste0("\nThe message holds more than ", PLAN_PARTS, " questions. Answer only these ",
                                                 PLAN_PARTS, ", and end with one line asking the person to send the others separately.") else ""
  if (length(parts) < 2L) return(more)
  paste0("\n\nThe message asks ", length(parts), " separate questions. Answer each under its own short heading:\n",
         paste0(seq_along(parts), ". ", map_chr(parts, "question"), collapse = "\n"), more)
}

answer_user <- function(question, gathered, context = NULL, my_data = NULL) {
  no_f = if (!nrow(gathered$formulas)) "\n\nNo formula ids were given with these sources: write no {{F:...}} tokens." else ""
  q = if (nzchar(context_text(context))) paste0(context_text(context), question) else paste0("Question:\n", question)
  paste0(q, parts_text(gathered$plan), advice_text(gathered$plan), data_text(my_data), "\n\nSources:\n\n", sources_text(gathered), no_f)
}

# stream = TRUE returns ellmer's stream generator (chunks of text) with the chat as attribute "chat".
answer_question <- function(question, gathered, profile = MODEL_PROFILE, key = Sys.getenv(KEY_ENV), stream = FALSE,
                            context = NULL, my_data = NULL) {
  m = profile_model(profile)
  user = answer_user(question, gathered, context, my_data)
  if (stream) { chat = model_chat(m, "answer", answer_reflex(gathered$plan), key); return(structure(chat$stream(user), chat = chat)) }
  call_model(m, "answer", answer_reflex(gathered$plan), user, key)
}

# The whole search of a plan: embed its strings, rank, rerank, gather.
search_plan <- function(con, plan, profile = MODEL_PROFILE, key = Sys.getenv(KEY_ENV), context = NULL, pin = NULL,
                        embedder = query_embedder(profile), rerank = RERANK) {
  vx = query_vectors(con, plan, embedder)
  ranked = gather_ranked(con, plan, vx)
  rr = if (isTRUE(rerank)) rerank_passages(con, plan, ranked, profile, key, context)
  gather(con, plan, pin = pin, vectors = vx, ranked = ranked, rerank = rr)
}

# pin: a formula group to give first (the Formulas tab's "Show me how in R").
#   mode: "lookup" or "advice" to choose; NULL lets the plan decide.
#   gathered: a search_plan() already made for this plan (the tests), so it is not paid for twice.
ask <- function(question, profile = MODEL_PROFILE, key = Sys.getenv(KEY_ENV), con = store_con(), plan = NULL,
                context = NULL, my_data = NULL, pin = NULL, mode = NULL, embedder = query_embedder(profile), gathered = NULL) {
  t0 = Sys.time()
  plan = force_mode(plan %||% plan_question(question, profile, key, context, my_data), mode)
  t1 = Sys.time()
  g = gathered %||% search_plan(con, plan, profile, key, context, pin, embedder)
  t2 = Sys.time()
  a = answer_question(question, g, profile, key, context = context, my_data = my_data)
  ask_result(question, plan, g, a, c(plan = as.numeric(difftime(t1, t0, units = "secs")), search = as.numeric(difftime(t2, t1, units = "secs"))))
}

# What ask() and the app's ask_async() return: the answer checked (against the sources as given),
#   then its sources renumbered in citation order and rendered; $cited lists the cited sources.
ask_result <- function(question, plan, g, a, sec, open_input = NULL) {
  rn = renumber_sources(a, g)
  r = render_answer(rn$answer, rn$gathered, open_input)
  use = compact(list(plan = attr(plan, "usage"), answer = attr(a, "usage")))
  also = g$retrieval   # the rerank call (counted even when it failed) and the embedding of the searches
  list(question = question, plan = plan, mode = plan$mode %||% "lookup", gathered = g, answer = as.character(a), checks = check_answer(a, g),
       html = r$html, cited = rn$cited, retrieval = g$retrieval, sec = c(sec, answer = attr(a, "usage")$sec %||% NA_real_),
       usd = sum(map_dbl(use, "usd"), also$rerank_usage$usd, also$embed_usd, na.rm = TRUE),
       calls = length(use) + (also$rerank_calls %||% 0L))
}


# ==== the app's calls ====
# The app's versions of the calls above. Each returns a promise, so a question in one session does
#   not hold up the others (ellmer's chat_async() and stream_async(), driven by later; no extra R process).

call_model_async <- function(m, kind, system, user, key, schema = NULL) {
  chat = model_chat(m, kind, system, key, schema)
  t0 = Sys.time()
  promises::then(chat$chat_async(user),
                 onFulfilled = function(txt) structure(as.character(txt), usage = chat_usage(chat, m, t0)),
                 onRejected = function(e) stop(call_error(e, key), call. = FALSE))
}

plan_question_async <- function(question, profile, key, context = NULL, my_data = NULL) {
  req = plan_request(question, context, my_data)
  m = call_model_for(profile, "plan")
  promises::then(call_model_async(m, "plan", req$system, req$user, key, req$schema), function(r)
    tryCatch(plan_from_reply(r, req, question), error = function(e)
      promises::then(call_model_async(m, "plan", req$system, paste0(req$user, JSON_AGAIN), key, req$schema),
                     function(r2) plan_from_reply(r2, req, question))))
}

# The answer as it streams: on_text(text so far) after each chunk; resolves to the whole reply.
answer_stream_async <- function(question, gathered, profile, key, on_text = function(x) NULL, context = NULL, my_data = NULL) {
  m = profile_model(profile)
  user = answer_user(question, gathered, context, my_data)
  # a profile with stream = FALSE (an endpoint that cannot stream): one call, the text shown when complete
  if (isFALSE(m$stream)) return(promises::then(call_model_async(m, "answer", answer_reflex(gathered$plan), user, key),
                                               function(a) { on_text(as.character(a)); a }))
  chat = model_chat(m, "answer", answer_reflex(gathered$plan), key)
  t0 = Sys.time()
  gen = chat$stream_async(user)
  acc = new.env()
  acc$text = ""
  pump = function() promises::then(gen(), function(x) {
    if (coro::is_exhausted(x)) return(structure(acc$text, usage = chat_usage(chat, m, t0)))
    acc$text = paste0(acc$text, x)
    on_text(acc$text)
    pump()
  })
  promises::catch(pump(), function(e) stop(call_error(e, key), call. = FALSE))
}

# plan, search (with its rerank), answer; on_stage("plan" | "search" | "answer") as each starts.
#   Resolves to ask_result().
ask_async <- function(question, profile, key, con, context = NULL, my_data = NULL, open_input = NULL,
                      on_stage = function(s) NULL, on_text = function(x) NULL, pin = NULL, mode = NULL) {
  t0 = Sys.time()
  on_stage("plan")
  promises::then(plan_question_async(question, profile, key, context, my_data), function(plan) {
    plan = force_mode(plan, mode)
    t1 = Sys.time()
    on_stage("search")
    vx = query_vectors(con, plan, query_embedder(profile, key))
    ranked = gather_ranked(con, plan, vx)
    rr = if (isTRUE(RERANK)) rerank_passages_async(con, plan, ranked, profile, key, context) else promises::promise_resolve(NULL)
    promises::then(rr, function(rr) {
      g = gather(con, plan, pin = pin, vectors = vx, ranked = ranked, rerank = rr)
      t2 = Sys.time()
      on_stage("answer")
      promises::then(answer_stream_async(question, g, profile, key, on_text, context, my_data), function(a)
        ask_result(question, plan, g, a, c(plan = as.numeric(difftime(t1, t0, units = "secs")),
                                           search = as.numeric(difftime(t2, t1, units = "secs"))), open_input))
    })
  })
}

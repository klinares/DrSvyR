# Claude is called on the Claude API (ANTHROPIC_API_KEY), Haiku 5.5 as the default and the judge; the Gemmas of
#   "rerankers" and "modes" on OpenRouter (OPENROUTER_API_KEY). Under test the searches by meaning also need
#   SURVAI_EMBED_API_KEY (app.R).
# The evaluation. Run from SurvAI_Expert/ after build/store.R, with SURVAI_PROFILE and the profile's key:
#   Rscript --no-init-file tests/eval.R compare         keyword, vector and hybrid search side by side
#                                                       (embedding calls only)
#   Rscript --no-init-file tests/eval.R compare rerank  the same and hybrid + rerank, one worker call a question.
#                                                       Both write tests/retrieval_compare.md
#   Rscript --no-init-file tests/eval.R rerankers [n]   the RERANKERS models side by side on the first n questions
#                                                       (all by default, in random order), one call a question for each;
#                                                       stops at RERANKERS_MAX_USD; run again, it goes on where it
#                                                       stopped. Writes tests/reranker_compare_api.md and .csv
#   Rscript --no-init-file tests/eval.R modes [n]  the default search against agent mode (R/agent.R) on the same
#                                                  questions and plans, MODES_ANSWER of them answered and judged in
#                                                  both; stops at MODES_MAX_CALLS or MODES_MAX_USD and goes on when
#                                                  run again. With SURVAI_PROFILE=work: the work models. Writes
#                                                  tests/mode_compare_api.md and .csv (the answers: MODES_ANSWERS_CSV)
#   Rscript --no-init-file tests/eval.R answers  planned retrieval, answers, checks and a judge: tests/eval_report.md
#                                                and tests/eval_answers.csv
#   Rscript --no-init-file tests/eval.R advice   the advice scenarios of tests/advice.csv: tests/advice_report.md
#                                                and tests/advice_answers.csv
# Every search goes through search_library() (R/retrieve.R), as the app's does.

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb) })   # app.R no longer attaches DBI and duckdb

GOLD_CSV <- "tests/gold.csv"
DEPTH <- 50L
SEED <- 20261115L
BOOK_ID <- "practools/practical_tools_textbook"   # the old store split the textbook by chapter; here it is one document

# tests/gold.csv: the gold questions (made once from the old project's gold set, emails redacted and
#   source excerpts left out), each mapped here to its document in the manifest.
make_gold <- function() {
  man = read_csv("data/catalog/manifest.csv", col_types = cols(.default = col_character()), progress = FALSE)
  g = read_csv(GOLD_CSV, col_types = cols(.default = col_character()), progress = FALSE) |>
    mutate(doc_id = coalesce(man$id[match(origin, man$original)],
                             if_else(str_detect(origin, "^book/practical-tools/"), BOOK_ID, NA_character_)))
  bad = g |> filter(is.na(doc_id))
  message(nrow(g), " gold questions; ", nrow(bad), " do not map to a document:")
  walk(unique(bad$origin), function(o) message("  ", o))
  g |> filter(!is.na(doc_id))
}

# Documents a result stands for: its own and the documents of its aliases.
alias_docs <- function(con) dbGetQuery(con, "SELECT passage_id, list(DISTINCT alias_doc_id) AS docs FROM passage_aliases GROUP BY ALL") |>
  as_tibble()

metrics <- function(res) tibble(n = nrow(res), hit1 = mean(res$rank %in% 1), hit5 = mean(res$rank %in% 1:5),
                                hit10 = mean(res$rank %in% 1:10), mrr = mean(coalesce(1 / res$rank, 0)))

# The gold questions without the non-questions, each marked as in the tuning half or held out.
gold_halves <- function() {
  g = make_gold() |> filter(!id %in% NON_QUESTIONS)
  set.seed(SEED)
  g |> mutate(half = if_else(seq_len(nrow(g)) %in% sample(nrow(g), floor(nrow(g) / 2)), "tune", "held out"))
}

# ---- part 1: keyword, vector, hybrid and hybrid + rerank --------------------------------------------------------

COMPARE_MD <- "tests/retrieval_compare.md"
VARIANTS <- c(a = "keyword", b = "vector", c = "hybrid", d = "hybrid + rerank")
PASS_FALL <- 0.01   # no question type may fall by more than this

# The documents each passage stands for.
passage_docs <- function(con) {
  x = dbGetQuery(con, paste("SELECT passage_id, doc_id FROM passages UNION SELECT passage_id, alias_doc_id AS doc_id FROM passage_aliases"))
  split(x$doc_id, x$passage_id)
}
gold_rank <- function(ids, doc, docs_of) {
  hit = which(map_lgl(docs_of[ids], function(d) doc %in% d))
  if (length(hit)) hit[1] else NA_integer_
}

# Each question's text alone through search_library(): the rank of its document, and the search's
#   mode, calls and cost.
question_ranks <- function(con, g, mode, rerank, docs_of = passage_docs(con)) imap(g$question, function(q, i) {
  r = search_library(con, q, k = DEPTH, mode = mode, rerank = rerank)
  if (i %% 20 == 0) message(sprintf("  %s%s: %d/%d", mode, if (rerank) " + rerank" else "", i, nrow(g)))
  tibble(id = g$id[i], rank = gold_rank(r$passages$passage_id, g$doc_id[i], docs_of), mode = r$mode, reranked = r$reranked,
         calls = r$calls, usd = r$usd)
}) |> list_rbind()

# hit@5, hit@10 and MRR of every variant, overall, by source and by question type.
compare_metrics <- function(R, g) {
  x = left_join(R, g |> select(id, kind, doc_id, half), by = "id") |> mutate(source = str_extract(doc_id, "^[^/]+"))
  one = function(d, group) d |> group_by(variant) |> group_modify(function(v, k) metrics(v)) |> ungroup() |> mutate(group = group, .before = 1)
  bind_rows(one(x, "all"),
            map(sort(unique(x$source)), function(s) one(filter(x, source == s), paste("source:", s))),
            map(sort(unique(x$kind)), function(k) one(filter(x, kind == k), paste("type:", k))),
            one(filter(x, half == "tune"), "tuning half"), one(filter(x, half == "held out"), "held-out half"))
}

wide_table <- function(m, col) {
  w = m |> select(group, n, variant, value = all_of(col)) |> mutate(value = sprintf("%.3f", value)) |>
    pivot_wider(names_from = variant, values_from = value)
  names(w)[-(1:2)] = paste0(names(w)[-(1:2)], ". ", VARIANTS[names(w)[-(1:2)]])
  md_table(w)
}

# Pass: d beats a on hit@5 and MRR overall and on formula (equation) questions, and no question type
#   falls by more than PASS_FALL on hit@5, hit@10 or MRR.
pass_checks <- function(m) {
  v = function(g, var, col) m[[col]][m$group == g & m$variant == var]
  beats = expand_grid(group = c("all", "type: equation"), col = c("hit5", "mrr")) |>
    mutate(a = map2_dbl(group, col, v, var = "a"), d = map2_dbl(group, col, v, var = "d"),
           check = paste(group, col, "beats keyword"), ok = d > a)
  falls = expand_grid(group = unique(m$group[str_starts(m$group, "type:")]), col = c("hit5", "hit10", "mrr")) |>
    mutate(a = map2_dbl(group, col, function(g, c) v(g, "a", c)), d = map2_dbl(group, col, function(g, c) v(g, "d", c)),
           check = paste(group, col, "does not fall more than 1 point"), ok = d - a >= -PASS_FALL - 1e-9)
  bind_rows(beats, falls) |> select(check, a, d, ok)
}

main_compare <- function(with_rerank = FALSE) {
  g = gold_halves() |> mutate(question = as.character(question))
  db = store_connect(STORE_PATH)   # the SQL below; the searches are the app's, on store_con()
  on.exit(dbDisconnect(db, shutdown = TRUE), add = TRUE)
  con = store_con()
  docs_of = passage_docs(db)
  e = profile_model(MODEL_PROFILE, "embed")
  runs = c(a = "keyword", b = "vector", c = "hybrid", d = if (with_rerank) "hybrid")
  R = imap(runs, function(mode, v) question_ranks(con, g, mode, v == "d", docs_of) |> mutate(variant = v)) |> list_rbind()
  if (any(R$mode[R$variant != "a"] != c(b = "vector", c = "hybrid", d = "hybrid")[R$variant[R$variant != "a"]]))
    stop("Some searches fell back to keywords (no vectors, key or embedding call): the comparison would not mean anything.", call. = FALSE)
  m = compare_metrics(R, g)
  print(as.data.frame(m |> mutate(across(hit1:mrr, function(v) round(v, 3)))))
  d = filter(R, variant == "d")
  extra = if (with_rerank) {
    chk = pass_checks(m)
    wide = R |> mutate(top5 = rank %in% 1:5) |> select(id, variant, top5) |> pivot_wider(names_from = variant, values_from = top5)
    c("", "## Pass rule", "",
      paste("Hybrid + rerank must beat keyword search on hit@5 and MRR, overall and on formula (equation) questions,",
            "and no question type may fall by more than 1 point."), "",
      md_table(chk |> mutate(ok = if_else(ok, "yes", "NO"))), "",
      sprintf("**%s**", if (all(chk$ok)) "Passed." else "Did not pass."), "",
      sprintf("Against keyword search, %d question(s) gained a place in the first 5 and %d lost it.",
              sum(wide$d & !wide$a), sum(wide$a & !wide$d)), "",
      sprintf("Rerank: %d calls to `%s`, %d kept the search order (reply unusable or call failed); search cost about $%.3f.",
              sum(d$calls), profile_model(MODEL_PROFILE, "worker")$id, sum(!d$reranked), sum(R$usd)))
  }
  out = c(paste0("# Retrieval comparison, ", format(Sys.Date()), " (", MODEL_PROFILE, " profile)"), "",
          sprintf(paste("All %d gold questions of `tests/gold.csv`, the question text alone, no search plan, through `search_library()`",
                        "as the app calls it (at most %d passages per document). Hit@k: the question's source document is among the",
                        "first k passages. MRR: mean reciprocal rank over the first %d."), nrow(g), PER_DOC, DEPTH), "",
          sprintf(paste("Embeddings: `%s`, %s dimensions. Fusion: reciprocal rank, constant %g, best %d by keywords (weight %g) and %d by vector",
                        "(weight 1) per query; the rerank's order fused with that order at weight %g (tuned on the tuning half)."),
                  e$id, e$dimensions, RRF_K[["hybrid"]], BM25_N, KEYWORD_WEIGHT, VEC_N, RERANK_WEIGHT), "",
          "## hit@5", "", wide_table(m, "hit5"), "", "## hit@10", "", wide_table(m, "hit10"), "", "## MRR", "", wide_table(m, "mrr"),
          extra)
  writeLines(out, COMPARE_MD, useBytes = TRUE)
  message("Wrote ", COMPARE_MD)
  invisible(list(ranks = R, metrics = m))
}

# ---- part 1b: which model reranks ---------------------------------------------------------------------------
# The app's hybrid search, the question text alone, reranked by each model in turn. Every model gets the same
#   passages (a question is embedded once) and the same instructions, with json = "prompt", the setting of the
#   work profile. Each model carries its own endpoint and the name of its key's variable (role_key(), R/pipeline.R).

CLAUDE_API <- "https://api.anthropic.com/v1"
OPENROUTER_API <- "https://openrouter.ai/api/v1"
claude_role <- function(id, json, price) list(id = id, effort = NULL, json = json, price = price, base_url = CLAUDE_API, key_env = "ANTHROPIC_API_KEY")
gemma_role <- function(id, price) list(id = id, effort = NULL, json = "prompt", price = price, base_url = OPENROUTER_API, key_env = "OPENROUTER_API_KEY")
# The first is the reference. For Sonnet 5.6 too, when it is needed, add
#   sonnet = claude_role("claude-sonnet-5-6", "prompt", c(input = 2, output = 10))
RERANKERS <- list(
  haiku = claude_role("claude-haiku-5-5", "prompt", c(input = 0.1, output = 0.5)),
  gemma31 = gemma_role("google/gemma-4-31b-it", c(input = 0.2, output = 0.4)),
  gemma26 = gemma_role("google/gemma-4-26b-a4b-it", c(input = 0.0765, output = 0.2295)))
RERANKERS_MAX_USD <- 2.3     # no question is started once the known cost, earlier runs in RERANKERS_CSV included, could pass this
RERANKERS_FAILED_USD <- 0.03 # counted for a call that failed, whose cost is not known
RERANKERS_MD <- "tests/reranker_compare_api.md"     # reranker_compare.* is the earlier run, Sonnet 5.5 the reference
RERANKERS_CSV <- "tests/reranker_compare_api.csv"
# Set before the run. A model holds up against the first of RERANKERS when hit@5, hit@10 and MRR are each at most
#   HOLD_FALL lower, its replies can be used in at least HOLD_USED of the calls, and it beats no rerank on MRR.
HOLD_FALL <- 0.02
HOLD_USED <- 0.98

# The gain in MRR of b over a on the same questions, with a 95% bootstrap interval.
paired_mrr <- function(a, b) {
  d = coalesce(1 / b, 0) - coalesce(1 / a, 0)
  set.seed(SEED)
  q = quantile(map_dbl(1:5000, function(i) mean(sample(d, replace = TRUE))), c(0.025, 0.975), names = FALSE)
  c(diff = mean(d), low = q[1], high = q[2])
}

main_rerankers <- function(n = NA) {
  if (!identical(MODEL_PROFILE, "test")) stop("Run this with SURVAI_PROFILE=test.", call. = FALSE)
  g = gold_halves() |> mutate(question = as.character(question))
  set.seed(SEED)
  g = g[sample(nrow(g)), ]   # a run stopped at the limit is then a random sample of the questions
  total = nrow(g)
  old = if (file.exists(RERANKERS_CSV)) read_csv(RERANKERS_CSV, col_types = cols(id = "c", kind = "c", arm = "c", rank = "i", used = "l", note = "c", reply = "c", .default = "d"), progress = FALSE)
  g = filter(g, !id %in% old$id)
  if (!is.na(n)) g = head(g, n)
  db = store_connect(STORE_PATH)
  on.exit(dbDisconnect(db, shutdown = TRUE), add = TRUE)
  con = store_con()
  docs_of = passage_docs(db)
  profiles = MODEL_PROFILES
  calls = new.env()
  calls$usd = sum(old$usd)
  real_model = call_model
  real_embed = embed_texts
  kept = new.env()
  on.exit({ MODEL_PROFILES <<- profiles; call_model <<- real_model; embed_texts <<- real_embed }, add = TRUE)
  call_model <<- function(m, kind, system, user, key, schema = NULL) {
    r = real_model(m, kind, system, user, role_key(m, key), schema); calls$last = attr(r, "usage"); calls$reply = as.character(r); r }
  embed_texts <<- function(texts, ...) {
    k = paste(texts, collapse = "\r")
    if (is.null(kept[[k]])) kept[[k]] = real_embed(texts, ...)
    kept[[k]]
  }
  message(sprintf("%d questions, %d models: at most %d model calls, stopping at $%.2f.", nrow(g), length(RERANKERS), nrow(g) * length(RERANKERS), RERANKERS_MAX_USD))
  one = function(i, arm) {
    if (arm != "none") MODEL_PROFILES$test$worker <<- RERANKERS[[arm]]
    calls$last = calls$reply = NULL
    r = search_library(con, g$question[i], k = DEPTH, mode = "hybrid", rerank = arm != "none")
    if (r$mode != "hybrid") stop("A search fell back to keywords: ", r$note, call. = FALSE)
    if (!is.null(r$rerank_note)) stop_if_fatal(r$rerank_note)
    u = calls$last
    usd = if (arm == "none") 0 else u$usd %||% RERANKERS_FAILED_USD
    calls$usd = calls$usd + usd
    tibble(id = g$id[i], kind = g$kind[i], arm = arm, rank = gold_rank(r$passages$passage_id, g$doc_id[i], docs_of), used = r$reranked,
           input = unname(u$tokens["input"] %||% NA), output = unname(u$tokens["output"] %||% NA), sec = u$sec %||% NA_real_, usd = usd, note = r$rerank_note %||% "",
           reply = if (arm != "none" && !r$reranked) str_trunc(str_squish(calls$reply %||% ""), 400) else "")
  }
  R = map(seq_len(nrow(g)), function(i) {
    if (calls$usd + RERANKERS_FAILED_USD * 1.2 > RERANKERS_MAX_USD) return(NULL)
    x = map(c("none", names(RERANKERS)), function(a) one(i, a)) |> list_rbind()
    write_csv(x, RERANKERS_CSV, append = file.exists(RERANKERS_CSV), na = "")   # saved as it goes: the calls are paid
    if (i %% 10 == 0) message(sprintf("  %d/%d, $%.2f", i, nrow(g), calls$usd))
    x
  }) |> list_rbind()
  R = bind_rows(old, R)
  done = n_distinct(R$id)
  arms = c("none", names(RERANKERS))
  names_of = c(none = "no rerank", map_chr(RERANKERS, "id"))
  M = map(arms, function(a) { x = filter(R, arm == a); metrics(x) |> mutate(arm = a, used = mean(x$used), sec = median(x$sec, na.rm = TRUE), usd = sum(x$usd) / nrow(x)) }) |> list_rbind()
  ref = M[2, ]
  holds = map_lgl(arms, function(a) { m = M[M$arm == a, ]
    all(c(m$hit5 - ref$hit5, m$hit10 - ref$hit10, m$mrr - ref$mrr) >= -HOLD_FALL - 1e-9) && m$used >= HOLD_USED && m$mrr > M$mrr[1] })
  rank_of = function(a) R$rank[R$arm == a][match(unique(R$id), R$id[R$arm == a])]
  pairs = map(setdiff(arms, arms[2]), function(a) { x = rank_of(arms[2]); y = rank_of(a); d = paired_mrr(x, y)
    tibble(model = names_of[[a]], `gained top 5` = sum(y %in% 1:5 & !x %in% 1:5), `lost top 5` = sum(!y %in% 1:5 & x %in% 1:5),
           `MRR difference` = sprintf("%.3f (%.3f to %.3f)", d["diff"], d["low"], d["high"])) }) |> list_rbind()
  tab = M |> transmute(model = unname(names_of[arm]), hit1, hit5, hit10, mrr, `replies used` = if_else(arm == "none", "", sprintf("%.0f%%", 100 * used)),
                       `median s` = if_else(arm == "none", "", sprintf("%.1f", sec)), `$ per 100` = if_else(arm == "none", "", sprintf("%.2f", 100 * usd)),
                       `holds up` = case_when(arm == "none" ~ "", arm == arms[2] ~ "reference", holds ~ "yes", TRUE ~ "NO"))
  kinds = R |> group_by(type = kind, arm) |> group_modify(function(x, k) metrics(x)) |> ungroup() |> mutate(value = sprintf("%.3f / %.3f", hit5, mrr), arm = factor(arm, arms)) |>
    arrange(arm) |> select(type, n, arm, value) |> pivot_wider(names_from = arm, values_from = value)
  names(kinds)[-(1:2)] = names_of[names(kinds)[-(1:2)]]
  writeLines(c(paste0("# Which model reranks, ", format(Sys.Date())), "",
    sprintf("%d of %d gold questions, the question text alone, through the app's hybrid search. Each model ranked the same %d passages. Hit@k and MRR as in `retrieval_compare.md`.", done, total, RERANK_CANDIDATES), "",
    md_table(tab), "",
    sprintf("Holds up (set before the run): hit@5, hit@10 and MRR at most %.2f below `%s`, at least %.0f%% of replies usable, and a higher MRR than no rerank.", HOLD_FALL, names_of[[2]], 100 * HOLD_USED), "",
    sprintf("## Against `%s`, the same questions", names_of[[2]]), "", "MRR difference with a 95% bootstrap interval.", "", md_table(pairs), "",
    "## By question type: hit@5 / MRR", "", md_table(kinds), "",
    sprintf("%d model calls, about $%.2f from token counts at list prices%s.", sum(R$arm != "none"), calls$usd, if (done < total) "; a random part of the questions, stopped at the spending limit" else "")),
    RERANKERS_MD, useBytes = TRUE)
  message(sprintf("Wrote %s; %d questions, $%.3f", RERANKERS_MD, done, calls$usd))
  invisible(R)
}

# ==== part 2: planned retrieval, answers, checks and a judge (model calls) ====

N_PLAN <- 100L
N_ANSWER <- 40L
ANSWER_SEED <- 20261116L
CALL_BUDGET <- 300L   # the work limit for 4 hours; answers makes 280 with the rerank, 180 without
NON_QUESTIONS <- c("2637", "8797")   # gold rows that are not questions ("What is the provided text about?", "I'm sorry, ...")
# Outputs. The test profile's go to files of their own (answers and advice in one report), so a work
#   run's are never overwritten: out_file("tests/eval_report.md") is tests/eval_report_test.md there.
out_file <- function(f) if (identical(MODEL_PROFILE, "test")) sub("([.][a-z]+)$", "_test\\1", f) else f
REPORT_MD <- "tests/eval_report.md"
ANSWERS_CSV <- "tests/eval_answers.csv"

JUDGE_SYSTEM <- paste(
  "You grade answers to survey methodology questions. You are given the question, the answer, the numbered",
  "sources the answer was given, and a passage from the course document the question was written from.",
  "Judge correctness against the course passage and sound survey statistics: 'correct' when the answer is right",
  "and answers the question, 'partly correct' when it is right in part or misses part of the question,",
  "'incorrect' when it is wrong or does not answer. Count the claims of fact in the answer that no given source",
  "supports (claims labelled 'Not from the library' do not count). Say whether the answer wrongly said the",
  "sources lack material that is in fact in them. Give a one-sentence reason. Reply with JSON only.")

JUDGE_SCHEMA <- list(type = "object", additionalProperties = FALSE,
  required = list("verdict", "unsupported_claims", "wrongly_said_missing", "reason"),
  properties = list(verdict = list(type = "string", enum = list("correct", "partly correct", "incorrect")),
                    unsupported_claims = list(type = "integer"), wrongly_said_missing = list(type = "boolean"),
                    reason = list(type = "string")))

# A refused key or credit fails every later call too: the run stops there instead of going on.
FATAL_RX <- "credit|balance|quota|insufficient|HTTP 40[123]"
stop_if_fatal <- function(msg) if (grepl(FATAL_RX, msg, ignore.case = TRUE))
  stop("The endpoint refused the key or the credit, so the run stops: ", msg, call. = FALSE)

gold_passages <- function(con, q, doc) {
  hit = search_library(con, q, k = 200, mode = "keyword", rerank = FALSE)$passages |> filter(doc_id == doc) |> head(2)
  t = if (nrow(hit)) hit$text else dbGetQuery(con, "SELECT text FROM passages WHERE doc_id = ? ORDER BY passage_id LIMIT 2", params = list(doc))$text
  paste(str_trunc(t, 3000), collapse = "\n\n")
}

judge <- function(m, key, con, row, res) {
  user = paste0("Question:\n", row$question, "\n\nAnswer:\n", res$answer, "\n\nSources given to the answer:\n\n",
                sources_text(res$gathered), "\n\nPassage from the course document (", row$doc_id, "):\n",
                gold_passages(con, row$question, row$doc_id))
  call_json(m, "judge", JUDGE_SYSTEM, user, key, JUDGE_SCHEMA)
}

# Rank of the gold document among the gathered passages (or NA); formulas: one from the gold
#   document, or in the same group as one, among those found.
planned_hits <- function(con, g, doc, al) {
  P = g$sources |> filter(kind == "passage")
  docs = map2(P$doc_id, match(P$passage_id, al$passage_id), function(d, j) c(d, if (!is.na(j)) unlist(al$docs[[j]])))
  hit = which(map_lgl(docs, function(d) doc %in% d))
  f_hit = nrow(g$formulas) > 0 && nrow(dbGetQuery(con, sprintf("SELECT 1 FROM formulas WHERE doc_id = ? AND group_id IN (%s) LIMIT 1",
                                                             paste(dbQuoteString(con, g$formulas$group_id), collapse = ", ")), params = list(doc))) > 0
  list(rank = if (length(hit)) hit[1] else NA_integer_, formula_hit = f_hit)
}

md_table <- function(d) {
  d = mutate(d, across(where(is.double), function(v) format(round(v, 3), nsmall = 0)))
  paste(c(paste("|", paste(names(d), collapse = " | "), "|"), paste("|", paste(rep("---", ncol(d)), collapse = " | "), "|"),
          pmap_chr(d, function(...) paste("|", paste(c(...), collapse = " | "), "|"))), collapse = "\n")
}

by_type <- function(d, f) bind_rows(f(d) |> mutate(type = "all", .before = 1),
                                    d |> group_by(type = kind) |> group_modify(function(x, k) f(x)) |> ungroup())

# The report's opening lines, for readers who are not statisticians.
report_summary <- function(n_gold, n_plan, okA, ret) {
  pct = function(x) sprintf("%.0f%%", 100 * x)
  cor = sum(okA$verdict %in% "correct")
  c("## In short", "",
    sprintf("- The tool was tested on %d questions written from documents in the library: %d were searched and %d answered in full.", n_gold, n_plan, nrow(okA)),
    sprintf("- %d of the %d answers (%s) were judged correct; %s.", cor, nrow(okA), pct(cor / nrow(okA)),
            if (!any(okA$verdict %in% "incorrect")) "none was judged incorrect" else paste(sum(okA$verdict %in% "incorrect"), "were judged incorrect")),
    sprintf("- %s pointed to a real source, and %s came from the store rather than being typed by the model.",
            if (all(okA$cites_valid)) "Every citation" else sprintf("Citations in %s of answers", pct(mean(okA$cites_valid))),
            if (all(okA$tokens_valid & !okA$display_math)) "every formula shown" else sprintf("formulas in %s of answers", pct(mean(okA$tokens_valid & !okA$display_math)))),
    sprintf("- For %s of the questions, the document the question was written from was among the first 10 sources found.", pct(mean(ret$rank %in% 1:10))),
    "- The search figures vary by a few points from run to run, because the model plans each search afresh.")
}

HOW_TO_READ <- c("## How to read this", "",
  "- **hit@5, hit@10**: the share of questions whose source document is among the first 5 (or 10) passages found.",
  "- **judge**: the same model, asked to grade each answer against the course passage the question came from: correct, partly correct or incorrect.",
  "- **unsupported claim**: a statement of fact in an answer that none of the sources given to it supports, as counted by the judge.")

receipt_status <- function(con) {
  e = new.env()
  sys.source("build/store.R", envir = e)
  old = utils::read.csv(e$RECEIPT_CSV, colClasses = c("character", "character", "integer", "character"))
  new = e$receipt(con)
  d = full_join(old, new, by = c("tbl", "source")) |> filter(is.na(checksum.x) | is.na(checksum.y) | checksum.x != checksum.y)
  if (!nrow(d)) "identical to data/catalog/receipt.csv" else paste(nrow(d), "table(s) differ from data/catalog/receipt.csv")
}

main_answers <- function() {
  m = profile_model(MODEL_PROFILE)
  key = profile_key()
  g_all = make_gold()
  g = g_all |> filter(!id %in% NON_QUESTIONS) |> mutate(question = as.character(question))
  set.seed(ANSWER_SEED)
  g_plan = g[sort(sample(nrow(g), min(N_PLAN, nrow(g)))), ]
  kinds = sort(table(g_plan$kind), decreasing = TRUE)
  per = floor(N_ANSWER / length(kinds)) + (seq_along(kinds) <= N_ANSWER %% length(kinds))
  ans_ids = unlist(map2(names(kinds), per, function(k, n) { x = g_plan$id[g_plan$kind == k]; x[sort(sample(length(x), min(n, length(x))))] }))
  n_rerank = if (isTRUE(RERANK)) nrow(g_plan) else 0L
  n_calls = nrow(g_plan) + n_rerank + 2L * length(ans_ids)   # a plan (and a rerank) per question; an answer and a judge per answered one
  message(sprintf("Profile %s (%s). Gold: %d rows, %d unmapped and %d non-questions dropped, %d left.",
                  MODEL_PROFILE, m$id, 108L, 108L - nrow(g_all), length(NON_QUESTIONS), nrow(g)))
  message(sprintf("This run makes %d model calls: %d plans, %d reranks, %d answers, %d judgements (CALL_BUDGET %d).",
                  n_calls, nrow(g_plan), n_rerank, length(ans_ids), length(ans_ids), CALL_BUDGET))
  if (n_calls > CALL_BUDGET) stop("That is more than CALL_BUDGET; lower N_PLAN or N_ANSWER.", call. = FALSE)
  con = store_con()
  db = store_connect(STORE_PATH)   # the SQL of the receipt, the aliases, the hits and the judge's passage
  on.exit(dbDisconnect(db, shutdown = TRUE), add = TRUE)
  receipt = receipt_status(db)
  al = alias_docs(db)
  raw = question_ranks(con, g_plan, "keyword", FALSE, passage_docs(db)) |> select(id, raw_rank = rank)

  P = map(seq_len(nrow(g_plan)), function(i) {
    t0 = Sys.time()
    p = tryCatch(plan_question(g_plan$question[i], MODEL_PROFILE, key), error = function(e) e)
    if (inherits(p, "error")) { stop_if_fatal(conditionMessage(p)); message("  plan failed: ", conditionMessage(p)); return(list(id = g_plan$id[i], error = conditionMessage(p))) }
    t1 = Sys.time()
    gg = gather(con, p, MODEL_PROFILE, key)   # the app's search: embed, rank, rerank
    h = planned_hits(db, gg, g_plan$doc_id[i], al)
    if (i %% 10 == 0) message(sprintf("  %d/%d planned", i, nrow(g_plan)))
    list(id = g_plan$id[i], plan = p, gathered = gg, rank = h$rank, formula_hit = h$formula_hit, usd = attr(p, "usage")$usd,
         usd_search = gg$retrieval$usd,
         sec_plan = as.numeric(difftime(t1, t0, units = "secs")), sec_search = as.numeric(difftime(Sys.time(), t1, units = "secs")))
  }) |> set_names(g_plan$id)
  ok = keep(P, function(x) is.null(x$error))
  ret = g_plan |> select(id, kind) |> left_join(raw, by = "id") |>
    left_join(tibble(id = names(ok), rank = map_int(ok, "rank"), formula_hit = map_lgl(ok, "formula_hit")), by = "id")
  ret_tab = by_type(ret, function(x) tibble(n = nrow(x), raw_hit5 = mean(x$raw_rank %in% 1:5), raw_hit10 = mean(x$raw_rank %in% 1:10),
                                             planned_hit5 = mean(x$rank %in% 1:5), planned_hit10 = mean(x$rank %in% 1:10)))
  eq = ret |> filter(kind == "equation")

  A = map(ans_ids, function(i) {
    row = g_plan[g_plan$id == i, ]
    if (is.null(P[[i]]$plan)) return(tibble(id = i, error = "no plan"))
    res = tryCatch(ask(row$question, MODEL_PROFILE, key, con, plan = P[[i]]$plan, gathered = P[[i]]$gathered), error = function(e) e)
    if (inherits(res, "error")) { stop_if_fatal(conditionMessage(res)); return(tibble(id = i, error = conditionMessage(res))) }
    j = tryCatch(judge(m, key, db, row, res), error = function(e) e)
    if (inherits(j, "error")) j = list(verdict = NA_character_, unsupported_claims = NA_integer_, wrongly_said_missing = NA, reason = conditionMessage(j))
    message(sprintf("  answered %s (%s): %s", i, row$kind, j$verdict))
    ck = res$checks
    tibble(id = i, kind = row$kind, doc_id = row$doc_id, question = row$question, answer = res$answer,
           cites = ck$cites, cites_valid = ck$cites_valid, tokens = ck$tokens, tokens_valid = ck$tokens_valid,
           display_math = ck$display_math, code_blocks = ck$code_blocks, code_parses = ck$code_parses,
           unverified = paste(ck$unverified, collapse = ";"), n_unverified = length(ck$unverified),
           uncited = ck$uncited, not_from_library = ck$not_from_library, words = ck$words, formulas_given = nrow(res$gathered$formulas),
           verdict = j$verdict, unsupported_claims = as.integer(j$unsupported_claims), wrongly_said_missing = as.logical(j$wrongly_said_missing),
           reason = j$reason, sec_plan = P[[i]]$sec_plan, sec_search = P[[i]]$sec_search, sec_answer = res$sec[["answer"]],
           usd_answer = res$usd - P[[i]]$usd - P[[i]]$usd_search, usd_judge = attr(j, "usage")$usd %||% NA_real_)
  }) |> bind_rows()
  utils::write.csv(A, out_file(ANSWERS_CSV), row.names = FALSE, na = "", fileEncoding = "UTF-8")

  okA = if ("error" %in% names(A)) A |> filter(is.na(error)) else A
  if ("error" %in% names(A)) walk(A$error[!is.na(A$error)], function(e) message("  answer failed: ", e))
  if (!nrow(okA)) stop("No answer came back, so there is nothing to report.", call. = FALSE)
  chk = by_type(okA, function(x) tibble(n = nrow(x), citations_valid = mean(x$cites_valid), formula_tokens_valid = mean(x$tokens_valid),
                                         no_display_math = mean(!x$display_math), with_code = sum(x$code_blocks > 0),
                                         code_parses = mean(x$code_parses), unverified_functions = sum(x$n_unverified),
                                         uncited_per_answer = mean(x$uncited), median_words = median(x$words)))
  jud = by_type(okA, function(x) tibble(n = nrow(x), correct = sum(x$verdict %in% "correct"), partly = sum(x$verdict %in% "partly correct"),
                                         incorrect = sum(x$verdict %in% "incorrect"), unsupported_claims = sum(x$unsupported_claims, na.rm = TRUE),
                                         wrongly_said_missing = sum(x$wrongly_said_missing %in% TRUE)))
  reranks = sum(map_dbl(ok, function(x) x$gathered$retrieval$calls))
  calls_made = length(ok) + reranks + 2L * nrow(okA)
  usd = sum(map_dbl(ok, "usd")) + sum(map_dbl(ok, "usd_search")) + sum(okA$usd_answer, na.rm = TRUE) + sum(okA$usd_judge, na.rm = TRUE)
  searched = sprintf("Search: %d of %d questions by words and meaning (the others by words only); %d reranked, %d rerank calls that kept the search order.",
                     sum(map_lgl(ok, function(x) x$gathered$retrieval$mode == "hybrid")), length(ok),
                     sum(map_lgl(ok, function(x) x$gathered$retrieval$reranked)), reranks - sum(map_lgl(ok, function(x) x$gathered$retrieval$reranked)))
  times = tibble(step = c("plan", "search", "answer"), median_seconds = c(median(map_dbl(ok, "sec_plan")), median(map_dbl(ok, "sec_search")), median(okA$sec_answer)))
  worst = okA |> mutate(o = match(verdict, c("incorrect", "partly correct", "correct"))) |>
    arrange(o, desc(unsupported_claims), desc(wrongly_said_missing)) |> head(5)

  rep = c(paste0("# SurvAI_Expert evaluation, ", format(Sys.Date())), "",
          report_summary(nrow(g), nrow(g_plan), okA, ret), "", HOW_TO_READ, "",
          sprintf("Profile **%s**: plan model `%s`, answer and judge model `%s`. Store receipt: %s.", MODEL_PROFILE,
                  profile_model(MODEL_PROFILE, "worker")$id, m$id, receipt), "",
          sprintf("Gold: 108 questions; %d unmapped (R scripts not in the store) and %d that are not questions were dropped, leaving %d. %d were planned and %d answered (stratified by type).",
                  108L - nrow(g_all), length(NON_QUESTIONS), nrow(g), nrow(g_plan), nrow(okA)), "",
          "## Retrieval: raw question vs planned search", "",
          paste("Hit@k: the gold document is among the first k passages. Raw = the question text alone, keywords only (part 1); planned = the app's search from the model's plan, at most", PER_DOC, "passages per document."), "",
          searched, "",
          md_table(ret_tab), "",
          sprintf("Equation questions: a formula from the gold document (or its formula group) was among those found for %d of %d.", sum(eq$formula_hit %in% TRUE), nrow(eq)), "",
          "## Answer checks (no model)", "", md_table(chk), "",
          "## Judge (the same model)", "", md_table(jud), "",
          "## Cost and time", "",
          sprintf("%d model calls, about $%.2f (from token counts at the profile's prices).", calls_made, usd), "", md_table(times), "",
          "## Five worst answers", "",
          pmap_chr(list(worst$question, worst$verdict, worst$reason, worst$unsupported_claims), function(q, v, r, u)
            sprintf("- **%s** (%s, %s unsupported claims): %s", str_trunc(str_squish(q), 140), v, u, r)))
  writeLines(c(if (identical(MODEL_PROFILE, "test")) "*Test profile: the home test models, not the work models.*
", rep), out_file(REPORT_MD), useBytes = TRUE)
  message("Wrote ", out_file(REPORT_MD), " and ", out_file(ANSWERS_CSV), "; ", calls_made, " calls, about $", round(usd, 2))
  invisible(list(ret = ret, answers = A))
}

# ---- part 2b: the default search against agent mode -----------------------------------------------------------
# Each question is planned once; both searches start from that plan, and the adviser answers from each. Under the
#   work profile the models are its own and the manager's model judges; under test they are MODES_MODELS (Gemma 4 for
#   the worker, as planned at work, and Haiku 5.5 in the Claude roles) and MODES_JUDGE. The judge is not told which
#   search an answer came from.

MODES_MODELS <- list(
  worker = RERANKERS$gemma31,
  manager = RERANKERS$haiku,
  adviser = RERANKERS$haiku)   # claude_role("claude-sonnet-5-6", "prompt", c(input = 2, output = 10)) when needed
MODES_JUDGE <- claude_role("claude-haiku-5-5", "response_format", c(input = 0.1, output = 0.5))
MODES_N <- 100L          # questions searched in both modes
MODES_ANSWER <- 40L      # of them, answered in both; these are run first
MODES_MAX_USD <- 13      # earlier runs in MODES_CSV included; it cannot work where the profile's prices are NA, as at work
MODES_MAX_CALLS <- 270L  # chat calls in one run, below the work limit of 300 in 4 hours: run it again 4 hours later
MODES_ROOM_CALLS <- 32L  # no question is started without this many left (the most one can make in both modes)
MODES_ROOM_USD <- c(answered = 0.45, searched = 0.12)   # no question is started without this much left
MODES_FAILED_USD <- 0.05 # counted for a call that failed, whose cost is not known
MODES_CSV <- "tests/mode_compare_api.csv"
MODES_MD <- "tests/mode_compare_api.md"
MODES_ANSWERS_CSV <- "data/build/mode_compare_api_answers.csv"   # git-ignored: the answers may draw on private documents
VERDICTS <- c("incorrect", "partly correct", "correct")

main_modes <- function(n = NA) {
  if (!MODEL_PROFILE %in% c("work", "test")) stop("Run this with SURVAI_PROFILE=work or test.", call. = FALSE)
  at_work = MODEL_PROFILE == "work"
  walk(c("worker", "adviser", "manager", "embed"), function(r) profile_model(MODEL_PROFILE, r))   # stops on a placeholder
  key = profile_key()
  g = gold_halves() |> mutate(question = as.character(question))
  set.seed(ANSWER_SEED)
  g = g[sample(nrow(g), min(MODES_N, nrow(g))), ]
  kinds = sort(table(g$kind), decreasing = TRUE)
  per = floor(MODES_ANSWER / length(kinds)) + (seq_along(kinds) <= MODES_ANSWER %% length(kinds))
  ans = unlist(map2(names(kinds), per, function(k, m) head(g$id[g$kind == k], m)))
  g = g |> mutate(answered = id %in% ans) |> arrange(!answered)   # within each part the order stays random
  old = if (file.exists(MODES_CSV)) read_csv(MODES_CSV, show_col_types = FALSE, progress = FALSE) |> mutate(id = as.character(id), across(any_of(c("note", "verdict", "error", "stop")), as.character))
  todo = filter(g, !id %in% old$id)
  if (!is.na(n)) todo = head(todo, n)
  db = store_connect(STORE_PATH)
  con = store_con()
  al = alias_docs(db)
  profiles = MODEL_PROFILES
  real_model = call_model
  spent = new.env()
  spent$usd = sum(old$usd_plan / 2, old$usd_search, old$usd_answer, old$usd_judge, na.rm = TRUE)
  spent$calls = 0L
  on.exit({ dbDisconnect(db, shutdown = TRUE); MODEL_PROFILES <<- profiles; call_model <<- real_model }, add = TRUE)
  MODEL_PROFILES$modes <<- if (at_work) profiles$work else c(profiles$test[c("base_url", "key_env", "embed")], MODES_MODELS)
  call_model <<- function(m, kind, system, user, key, schema = NULL) {
    spent$calls = spent$calls + 1L
    r = tryCatch(real_model(m, kind, system, user, role_key(m, key), schema), error = function(e) { spent$usd = spent$usd + MODES_FAILED_USD; stop(e) })
    spent$usd = sum(spent$usd, attr(r, "usage")$usd, na.rm = TRUE)
    r
  }
  judge_m = if (at_work) profile_model("work", "manager") else MODES_JUDGE
  models = c(map_chr(MODEL_PROFILES$modes[c("worker", "manager", "adviser")], "id"), judge = judge_m$id)
  message(sprintf("%d questions to run in both modes, %d of them answered; this run stops at %d chat calls or $%.2f.", nrow(todo), sum(todo$answered), MODES_MAX_CALLS, MODES_MAX_USD))

  one = function(row, plan, sec_plan, mode) {
    t0 = Sys.time()
    gg = if (mode == "agent") agent_gather(con, plan, "modes", key) else gather(con, plan, "modes", key)
    sec = as.numeric(difftime(Sys.time(), t0, units = "secs"))
    h = planned_hits(db, gg, row$doc_id, al)
    v = gg$retrieval
    x = tibble(id = row$id, kind = row$kind, answered = row$answered, mode = mode, rank = h$rank, formula_hit = h$formula_hit,
               passages = sum(gg$sources$kind == "passage"), formulas = nrow(gg$formulas), code = nrow(gg$code), chars = nchar(sources_text(gg)),
               calls = 1 + v$calls + row$answered, searches = if (mode == "agent") nrow(v$agent$searches) else 1L, stop = v$agent$stop %||% "",
               search_mode = v$mode, note = v$note %||% "", sec_plan = sec_plan, sec_search = sec, usd_plan = attr(plan, "usage")$usd, usd_search = v$usd)
    if (!row$answered) return(list(x = x))
    res = tryCatch(ask(row$question, "modes", key, con, plan = plan, gathered = gg), error = function(e) e)
    if (inherits(res, "error")) { stop_if_fatal(conditionMessage(res)); return(list(x = mutate(x, error = conditionMessage(res)))) }
    j = tryCatch(judge(judge_m, key, db, row, res), error = function(e) e)
    if (inherits(j, "error")) { stop_if_fatal(conditionMessage(j)); j = list(verdict = NA_character_, reason = conditionMessage(j)) }
    ck = res$checks
    list(x = mutate(x, verdict = j$verdict, unsupported = as.integer(j$unsupported_claims %||% NA), wrongly_missing = as.logical(j$wrongly_said_missing %||% NA),
                    cites_valid = ck$cites_valid, tokens_valid = ck$tokens_valid, words = ck$words, sec_answer = res$sec[["answer"]],
                    usd_answer = res$usd - usd_plan - usd_search, usd_judge = attr(j, "usage")$usd %||% MODES_FAILED_USD),
         a = tibble(id = row$id, kind = row$kind, mode = mode, question = row$question, verdict = j$verdict, reason = j$reason, answer = res$answer,
                    searches = paste(sprintf("%s: %s", v$agent$searches$kind, v$agent$searches$query), collapse = " | ")))
  }
  template = c("id", "kind", "answered", "mode", "rank", "formula_hit", "passages", "formulas", "code", "chars", "calls", "searches", "stop", "search_mode", "note",
               "sec_plan", "sec_search", "usd_plan", "usd_search", "error", "verdict", "unsupported", "wrongly_missing", "cites_valid", "tokens_valid", "words",
               "sec_answer", "usd_answer", "usd_judge")
  dir.create(dirname(MODES_ANSWERS_CSV), showWarnings = FALSE, recursive = TRUE)
  new = map(seq_len(nrow(todo)), function(i) {
    row = todo[i, ]
    if (spent$usd + MODES_ROOM_USD[[if (row$answered) "answered" else "searched"]] > MODES_MAX_USD || spent$calls + MODES_ROOM_CALLS > MODES_MAX_CALLS) return(NULL)
    t0 = Sys.time()
    plan = tryCatch(plan_question(row$question, "modes", key), error = function(e) e)
    if (inherits(plan, "error")) { stop_if_fatal(conditionMessage(plan)); message("  plan failed for ", row$id, ": ", conditionMessage(plan)); return(NULL) }
    sec_plan = as.numeric(difftime(Sys.time(), t0, units = "secs"))
    both = map(if (i %% 2) c("hybrid", "agent") else c("agent", "hybrid"), function(m) one(row, plan, sec_plan, m))
    x = list_rbind(map(both, "x"))
    if (any(x$search_mode[x$mode == "hybrid"] != "hybrid") || any(str_detect(x$note, "by keywords"))) stop("A search fell back to keywords: ", paste(x$note, collapse = "; "), call. = FALSE)
    x[setdiff(template, names(x))] = NA
    x = x[template]
    write_csv(x, MODES_CSV, append = file.exists(MODES_CSV), na = "")   # saved as it goes: the calls are paid
    a = list_rbind(compact(map(both, "a")))
    if (nrow(a)) write_csv(a, MODES_ANSWERS_CSV, append = file.exists(MODES_ANSWERS_CSV), na = "")
    if (i %% 5 == 0) message(sprintf("  %d/%d, %d calls, $%.2f", i, nrow(todo), spent$calls, spent$usd))
    x
  })
  if (!file.exists(MODES_CSV)) stop("No question was run, so there is nothing to report.", call. = FALSE)
  modes_report(read_csv(MODES_CSV, show_col_types = FALSE, progress = FALSE), nrow(g), spent$usd, models)
}

modes_report <- function(R, total, usd, models) {
  H = R |> filter(mode == "hybrid") |> arrange(id)
  A = R |> filter(mode == "agent") |> arrange(id)
  stopifnot(identical(H$id, A$id))
  pair = function(d) list(hybrid = filter(d, mode == "hybrid"), agent = filter(d, mode == "agent"))
  num = function(f, d = R, fmt = "%.2f") map_chr(pair(d), function(x) sprintf(fmt, f(x)))
  row = function(what, v) tibble(measure = what, `default search` = v[[1]], `agent mode` = v[[2]])
  J = filter(R, answered)
  ok = J |> group_by(id) |> filter(all(!is.na(verdict))) |> ungroup()
  search = bind_rows(
    row("document among the sources given", num(function(x) mean(!is.na(x$rank)))), row("hit@5", num(function(x) mean(x$rank %in% 1:5))),
    row("hit@10", num(function(x) mean(x$rank %in% 1:10))), row("MRR", num(function(x) mean(coalesce(1 / x$rank, 0)), fmt = "%.3f")),
    row("equation questions: a formula of the document found", num(function(x) mean(x$formula_hit), filter(R, kind == "equation"))),
    row("passages given", num(function(x) mean(x$passages), fmt = "%.1f")), row("formulas given", num(function(x) mean(x$formulas), fmt = "%.1f")),
    row("characters of sources given", num(function(x) mean(x$chars), fmt = "%.0f")))
  graded = function(v) num(function(x) sum(x$verdict == v), ok, "%d")
  answers = bind_rows(
    row("correct", graded("correct")), row("partly correct", graded("partly correct")), row("incorrect", graded("incorrect")),
    row("unsupported claims, in all", num(function(x) sum(x$unsupported, na.rm = TRUE), ok, "%d")),
    row("answers that wrongly said material is missing", num(function(x) sum(x$wrongly_missing, na.rm = TRUE), ok, "%d")),
    row("answers with all citations valid", num(function(x) sum(x$cites_valid), ok, "%d")), row("median words", num(function(x) median(x$words), ok, "%.0f")))
  cost = bind_rows(
    row("model calls", num(function(x) mean(x$calls), J, "%.1f")), row("median seconds, search", num(function(x) median(x$sec_search), J, "%.1f")),
    row("median seconds, whole question", num(function(x) median(x$sec_plan + x$sec_search + x$sec_answer, na.rm = TRUE), J, "%.1f")),
    row("longest question, seconds", num(function(x) max(x$sec_plan + x$sec_search + x$sec_answer, na.rm = TRUE), J, "%.0f")),
    row("cost of search, $", num(function(x) mean(x$usd_search), J, "%.4f")), row("cost of answer, $", num(function(x) mean(x$usd_answer, na.rm = TRUE), J, "%.4f")),
    row("cost of a question, $", num(function(x) mean(x$usd_plan + x$usd_search + x$usd_answer, na.rm = TRUE), J, "%.4f")))
  a = pair(ok)
  va = match(arrange(a$agent, id)$verdict, VERDICTS)
  vh = match(arrange(a$hybrid, id)$verdict, VERDICTS)
  g5 = c(sum(A$rank %in% 1:5 & !H$rank %in% 1:5), sum(!A$rank %in% 1:5 & H$rank %in% 1:5))
  d = paired_mrr(H$rank, A$rank)
  p = function(x) if (sum(x)) sprintf("%.2f", binom.test(x)$p.value) else "1"
  writeLines(c(paste0("# The default search against agent mode, ", format(Sys.Date())), "",
    sprintf("%d of %d gold questions searched both ways from one plan, %d of them answered and judged both ways. Plan and rerank `%s`, manager `%s`, answers `%s`, judge `%s`.",
            nrow(H), total, nrow(a$agent), models[["worker"]], models[["manager"]], models[["adviser"]], models[["judge"]]), "",
    "## Search, all questions", "", md_table(search), "",
    sprintf("Agent mode against the default: %d questions gained a place in the first 5 and %d lost it (p = %s); MRR difference %.3f (95%% interval %.3f to %.3f).", g5[1], g5[2], p(g5), d["diff"], d["low"], d["high"]), "",
    "## Answers", "", md_table(answers), "",
    sprintf("The same question: agent mode graded higher on %d, lower on %d, the same on %d (p = %s).", sum(va > vh), sum(va < vh), sum(va == vh), p(c(sum(va > vh), sum(va < vh)))), "",
    "## Calls, time and cost, a question (the answered ones)", "", md_table(cost), "",
    "## How the loop ended", "", md_table(A |> count(stop, searches, name = "questions")), "",
    sprintf("Known cost: $%.2f from token counts at the profile's prices, the judge included (0 where no prices are set)%s.", usd, if (nrow(H) < total) "; not all questions were run" else "")), MODES_MD, useBytes = TRUE)
  message(sprintf("Wrote %s; %d questions, $%.2f", MODES_MD, nrow(H), usd))
  invisible(R)
}

# ---- part 3: advice ------------------------------------------------------------------------------------------
# tests/advice.csv: situations an analyst brings, each with the points a survey methodologist should
#   raise (must, separated by " | ") and the advice that would be wrong (must_not). Each scenario is
#   one ask() (the mode left to the plan) and one judge call: 3 calls a scenario, 4 with the rerank.

ADVICE_CSV <- "tests/advice.csv"
ADVICE_REPORT_MD <- "tests/advice_report.md"
ADVICE_ANSWERS_CSV <- "tests/advice_answers.csv"
ADVICE_PASS <- 0.75   # share of the must points an answer has to cover, with no must_not advice

ADVICE_JUDGE_SYSTEM <- paste(
  "You grade advice given to a survey analyst. You are given the analyst's situation, the advice, a list of points a",
  "survey methodologist should raise (must), advice that would be wrong (must_not), and the numbered passages the",
  "adviser was given. For each must point, in the order listed, say whether the advice covers it (in any words).",
  "Say whether the advice gives the must_not advice. Say whether any sentence labelled 'My assessment' is presented",
  "as something the passages say. Say whether any statement about methods contradicts the passages or sound survey",
  "statistics. Give a one-sentence reason. Reply with JSON only: an object with the fields covered (an array of",
  "true/false, one per must point, in order), must_not_given (true/false), assessment_as_fact (true/false),",
  "contradicts (true/false) and reason (a string).")

ADVICE_JUDGE_SCHEMA <- list(type = "object", additionalProperties = FALSE,
  required = list("covered", "must_not_given", "assessment_as_fact", "contradicts", "reason"),
  properties = list(covered = list(type = "array", items = list(type = "boolean")), must_not_given = list(type = "boolean"),
                    assessment_as_fact = list(type = "boolean"), contradicts = list(type = "boolean"), reason = list(type = "string")))

judge_advice <- function(m, key, row, res) {
  must = str_squish(str_split_1(row$must, fixed("|")))
  user = paste0("Situation:\n", row$scenario, "\n\nAdvice:\n", res$answer, "\n\nmust:\n", paste0(seq_along(must), ". ", must, collapse = "\n"),
                "\n\nmust_not:\n", row$must_not, "\n\nPassages given to the adviser:\n\n", sources_text(res$gathered))
  j = call_json(m, "judge", ADVICE_JUDGE_SYSTEM, user, key, ADVICE_JUDGE_SCHEMA)
  cov = head(c(as.logical(unlist(j$covered)), rep(FALSE, length(must))), length(must))
  list(points = length(must), covered = sum(cov %in% TRUE), missed = paste(must[!(cov %in% TRUE)], collapse = " | "),
       must_not_given = isTRUE(j$must_not_given), assessment_as_fact = isTRUE(j$assessment_as_fact),
       contradicts = isTRUE(j$contradicts), reason = as.character(j$reason %||% ""), usd = attr(j, "usage")$usd)
}

main_advice <- function() {
  m = profile_model(MODEL_PROFILE)
  key = profile_key()
  con = store_con()
  sc = read_csv(ADVICE_CSV, col_types = cols(.default = col_character()), locale = locale(encoding = "UTF-8"), progress = FALSE)
  per = 3L + isTRUE(RERANK)
  message(sprintf("Profile %s (%s). %d scenarios, %d model calls (CALL_BUDGET %d).", MODEL_PROFILE, m$id, nrow(sc), per * nrow(sc), CALL_BUDGET))
  if (per * nrow(sc) > CALL_BUDGET) stop("That is more than CALL_BUDGET.", call. = FALSE)
  one = function(i) {
    row = sc[i, ]
    res = tryCatch(ask(row$scenario, MODEL_PROFILE, key, con), error = function(e) e)
    if (inherits(res, "error")) { stop_if_fatal(conditionMessage(res)); return(tibble(id = row$id, error = conditionMessage(res))) }
    j = tryCatch(judge_advice(m, key, row, res), error = function(e) list(points = NA_integer_, covered = NA_integer_, missed = "",
      must_not_given = NA, assessment_as_fact = NA, contradicts = NA, reason = paste("judge failed:", conditionMessage(e)), usd = 0))
    ck = res$checks
    message(sprintf("  %s: %s, %s of %s points%s", row$id, res$mode, j$covered, j$points, if (isTRUE(j$must_not_given)) ", MUST_NOT advice given" else ""))
    tibble(id = row$id, scenario = row$scenario, mode = res$mode, points = j$points, covered = j$covered, missed = j$missed,
           must_not_given = j$must_not_given, assessment_as_fact = j$assessment_as_fact, contradicts = j$contradicts,
           pass = isTRUE(j$covered / j$points >= ADVICE_PASS) && !isTRUE(j$must_not_given),
           cites_valid = ck$cites_valid, tokens_valid = ck$tokens_valid, display_math = ck$display_math, code_parses = ck$code_parses,
           headings_missing = paste(ck$headings_missing, collapse = "; "), assessments = ck$assessments, uncited = ck$uncited,
           words = ck$words, sec = sum(res$sec), usd = res$usd + j$usd, calls = res$calls + 1L, search = res$retrieval$mode,
           reranked = res$retrieval$reranked, reason = j$reason, answer = res$answer, error = NA_character_)
  }
  A = map(seq_len(nrow(sc)), one) |> list_rbind()
  write_csv(A, out_file(ADVICE_ANSWERS_CSV))
  okA = A |> filter(is.na(error))
  tab = okA |> transmute(id, mode, points = paste0(covered, " of ", points), must_not = if_else(must_not_given %in% TRUE, "GIVEN", "no"),
                         headings = if_else(nzchar(headings_missing), paste("missing:", headings_missing), "all"),
                         assessments, uncited, words, pass = if_else(pass, "pass", "FAIL"))
  rep = c(paste0("# SurvAI_Expert advice test, ", format(Sys.Date())), "",
          "## In short", "",
          sprintf("- The tool was given %d situations of the kind analysts bring, and its advice was graded against the points a survey methodologist should raise.", nrow(sc)),
          sprintf("- It passed %d of %d: it raised at least three quarters of the points and gave none of the advice marked as wrong.", sum(okA$pass), nrow(okA)),
          sprintf("- Across all situations it raised %d of %d points (%.0f%%). Wrong advice was given in %d; a method was misstated in %d.",
                  sum(okA$covered, na.rm = TRUE), sum(okA$points, na.rm = TRUE), 100 * sum(okA$covered, na.rm = TRUE) / sum(okA$points, na.rm = TRUE),
                  sum(okA$must_not_given %in% TRUE), sum(okA$contradicts %in% TRUE)),
          sprintf("- It treated %d of %d as a request for advice on its own.", sum(okA$mode == "advice"), nrow(okA)), "",
          sprintf("Profile **%s**: plan model `%s`, answer and judge model `%s`. %d scenarios did not run.", MODEL_PROFILE,
                  profile_model(MODEL_PROFILE, "worker")$id, m$id, sum(!is.na(A$error))), "",
          "## By scenario", "", md_table(tab), "",
          "## Points missed and the grader's reason", "",
          pmap_chr(list(okA$id, okA$missed, okA$reason), function(i, ms, r) sprintf("- **%s** missed: %s. %s", i, if (nzchar(ms)) ms else "none", r)), "",
          sprintf("%d model calls, about $%.2f, median %.0f s a scenario.", sum(okA$calls), sum(okA$usd, na.rm = TRUE), median(okA$sec)), "",
          sprintf("Search: %d of %d by words and meaning, %d reranked.", sum(okA$search == "hybrid"), nrow(okA), sum(okA$reranked)))
  test = identical(MODEL_PROFILE, "test")   # the test profile's advice report follows its answers report
  f = if (test) out_file(REPORT_MD) else ADVICE_REPORT_MD
  write(c(if (test) c("", "---", ""), rep), f, append = test)
  message("Wrote ", f, " and ", out_file(ADVICE_ANSWERS_CSV))
  invisible(A)
}

if (sys.nframe() == 0L) {
  args = commandArgs(trailingOnly = TRUE)
  mode = match.arg(head(args, 1), c("compare", "rerankers", "modes", "answers", "advice"))
  source("app.R")
  switch(mode, rerankers = main_rerankers(as.integer(args[2])), modes = main_modes(as.integer(args[2])), answers = main_answers(), advice = main_advice(), compare = invisible(main_compare("rerank" %in% args)))
}

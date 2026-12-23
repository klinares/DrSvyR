# models.R: which models can run SurvAI's agent mode (R/agent.R) from end to end: the plan, the manager's
#   searches, the rerank and the answer, all by one model, on the same questions. Claude Haiku 5.5 is the
#   baseline; five sizes of Gemma 4 are tried against it, and Claude Sonnet 5.6 only when named. Claude is called
#   on the Claude API (ANTHROPIC_API_KEY), the hosted Gemmas on OpenRouter (OPENROUTER_API_KEY). Run from SurvAI_Expert/:
#     Rscript --no-init-file tests/models.R dry               every step with recorded replies: no network, no cost
#     Rscript --no-init-file tests/models.R cost              the estimate of a live run, from the dry run's tokens
#     Rscript --no-init-file tests/models.R run [model ...]   live (paid for the hosted models: ask Kevin first)
#     Rscript --no-init-file tests/models.R report            tests/model_compare_api.md from what has been run
#   tests/model_compare.md and .csv are the earlier run, with Sonnet 5.5 and Haiku 5.5 through OpenRouter; they stay.
#   The questions are 24 gold questions (tests/gold.csv), each asked twice: as written, in the words of the course
#   material, and in plain words (tests/plain.csv, written by hand), as an analyst who does not know the term
#   would ask. The source document of each is known, so the search is scored with no model: is that document
#   among the passages found, and at what rank. Each answer is then graded by Haiku 5.5 with the judge of
#   tests/eval.R. A run is saved after every question and goes on where it stopped; it stops at MODELS_MAX_USD.
#   Embeddings stay text-embedding-3-large on OpenRouter (the store's model; a live run needs SURVAI_EMBED_API_KEY) for every model, and query
#   embeddings are cached in data/build/query_embed_cache/, so a search text is paid for once.
#   The local models run in Ollama (localhost) through its own API, with a context of LOCAL_CTX tokens, while
#   this script holds the machine's GPU lock (D:/repos/heavy.lock); when another job holds it they are skipped.
#   AGENT_MAX_SECONDS is raised to TEST_AGENT_SECONDS for every model, so a slow local model is not cut short
#   by a limit meant for the app; the seconds are reported.

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb) })

OPENROUTER <- "https://openrouter.ai/api/v1"
CLAUDE <- "https://api.anthropic.com/v1"
OLLAMA <- "http://127.0.0.1:11434"
# Ids: Claude's from the Claude API's models page (2026-12-23), the others from OpenRouter's model list and
#   `ollama list` (2026-12-19). Prices in USD per million tokens.
MODEL_SET <- list(
  haiku     = list(label = "Claude Haiku 5.5 (baseline)", id = "claude-haiku-5-5", where = "claude", price = c(input = 0.1, output = 0.5)),
  sonnet    = list(label = "Claude Sonnet 5.6", id = "claude-sonnet-5-6", where = "claude", price = c(input = 2, output = 10)),
  gemma31   = list(label = "Gemma 4 31B", id = "google/gemma-4-31b-it", where = "openrouter", price = c(input = 0.2, output = 0.4)),
  gemma26   = list(label = "Gemma 4 26B-A4B (mixture of experts)", id = "google/gemma-4-26b-a4b-it", where = "openrouter", price = c(input = 0.056, output = 0.169)),
  gemma12   = list(label = "Gemma 4 12B (local, 4-bit)", id = "gemma4:12b-it-qat", where = "ollama", price = c(input = 0, output = 0)),
  gemma_e4b = list(label = "Gemma 4 E4B (local, 4-bit)", id = "gemma4:e4b-it-qat", where = "ollama", price = c(input = 0, output = 0)),
  gemma_e2b = list(label = "Gemma 4 E2B (local, 4-bit)", id = "gemma4:e2b-it-qat", where = "ollama", price = c(input = 0, output = 0)))
BASELINE <- "haiku"
JUDGE <- "haiku"
RUN_DEFAULT <- setdiff(names(MODEL_SET), "sonnet")   # Sonnet runs only when named
MODELS_MAX_USD <- 15
TEST_AGENT_SECONDS <- 900
LOCAL_CTX <- 32768L
LOCAL_TIMEOUT_S <- 900
LOCK <- "D:/repos/heavy.lock"
PLAIN_CSV <- "tests/plain.csv"
OUT_CSV <- "tests/model_compare_api.csv"
OUT_MD <- "tests/model_compare_api.md"
MODEL_ANSWERS_CSV <- "data/build/model_compare_api_answers.csv"
DRY_CSV <- "data/build/model_compare_dry.csv"
QCACHE <- "data/build/query_embed_cache"
FAILED_USD <- 0.02   # counted for a paid call that fails, whose cost is unknown

# ---- the questions ---------------------------------------------------------------------------------------------

questions <- function() {
  g = make_gold() |> select(id, kind, question, doc_id)
  p = read_csv(PLAIN_CSV, col_types = cols(.default = col_character()), progress = FALSE)
  base = g |> filter(id %in% p$id)
  bind_rows(base |> mutate(wording = "course", gold_question = question),
            base |> left_join(p, by = "id") |> mutate(wording = "plain", gold_question = question, question = plain) |> select(-plain)) |>
    arrange(id, wording)
}

# ---- the models: one profile each, the embed role always the store's (test profile's) -------------------------------

model_profile <- function(name) {
  x = MODEL_SET[[name]]
  url = switch(x$where, claude = CLAUDE, openrouter = OPENROUTER, ollama = "ollama")
  role = list(id = x$id, effort = NULL, json = "response_format", price = x$price, base_url = url)
  c(list(base_url = url, key_env = if (x$where == "claude") "ANTHROPIC_API_KEY" else "OPENROUTER_API_KEY"),
    if (x$where == "openrouter" && startsWith(x$id, "google/")) list(api_args = list(provider = list(require_parameters = TRUE))),
    list(worker = role, adviser = role, manager = role, embed = MODEL_PROFILES$test$embed))
}

# One call to a local model through Ollama's own API: the schema as its format, the context set, thinking off.
ollama_call <- function(m, kind, system, user, key, schema = NULL) {
  t0 = Sys.time()
  body = compact(list(model = m$id, stream = FALSE, think = FALSE, format = schema,
                      messages = list(list(role = "system", content = system), list(role = "user", content = user)),
                      options = list(num_ctx = LOCAL_CTX, num_predict = LLM_MAX_TOKENS[[kind]])))
  r = httr2::request(paste0(OLLAMA, "/api/chat")) |> httr2::req_body_json(body, auto_unbox = TRUE) |>
    httr2::req_timeout(LOCAL_TIMEOUT_S) |> httr2::req_perform() |> httr2::resp_body_json()
  structure(r$message$content, usage = list(tokens = c(input = r$prompt_eval_count %||% 0, output = r$eval_count %||% 0, cached = 0),
                                            sec = as.numeric(difftime(Sys.time(), t0, units = "secs")), usd = 0))
}

# Query embeddings, cached by model and text.
cached_embed <- function(real) function(texts, e, key, ...) {
  dir.create(QCACHE, showWarnings = FALSE, recursive = TRUE)
  f = file.path(QCACHE, paste0(map_chr(paste(e$id, e$dimensions, texts), function(t) digest::digest(t, "sha256", serialize = FALSE)), ".rds"))
  miss = !file.exists(f)
  got = if (any(miss)) real(texts[miss], e, key, ...) else list(vectors = NULL, calls = 0L, tokens = 0, usd = 0)
  walk(which(miss), function(i) saveRDS(got$vectors[match(i, which(miss)), ], f[i]))
  list(vectors = do.call(rbind, map(f, readRDS)), calls = got$calls, tokens = got$tokens, usd = got$usd)
}

# Recorded replies, for the dry run: the shape of a real reply of each kind, with lengths like a real one's.
dry_call <- function(m, kind, system, user, key, schema = NULL) {
  out = switch(kind,
    plan = '{"intents": ["formula"], "tags": [], "more_than_four": false, "mode": "lookup", "parts": [{"question": "q", "formula_query": "design effect effective sample size", "code_query": "", "queries": ["design effect deff effective sample size", "intraclass correlation cluster size"]}]}',
    manager = if (str_count(user, "Search \\d") >= 2 || grepl("searches so far: 2", user, fixed = TRUE)) '{"action": "answer"}' else
      sprintf('{"action": "search", "kind": "%s", "query": "design effect effective sample size"}', if (grepl("passages", user)) "formulas" else "passages"),
    rerank = '{"best": ["P1", "P2", "P3"]}',
    answer = paste(c("The design effect compares the variance of the estimate with that of a simple random sample of the same size [S1].",
                     "The effective sample size is the sample size divided by the design effect [S2].", "{{F:F1}}"), collapse = "\n\n"),
    judge = '{"verdict": "correct", "unsupported_claims": 0, "wrongly_said_missing": false, "reason": "Recorded reply."}', "{}")
  structure(out, usage = list(tokens = c(input = nchar(system) / 3.5 + nchar(user) / 3.5, output = nchar(out) / 3.5 + if (kind == "answer") 900 else 120, cached = 0),
                              sec = 0, usd = 0))
}

# ---- one question ------------------------------------------------------------------------------------------------

run_one <- function(name, row, con, db, al, key, judge_key, spent, dry) {
  prof = paste0("m_", name)
  t0 = Sys.time()
  res = tryCatch(ask(row$question, prof, key, con), error = function(e) e)
  sec = as.numeric(difftime(Sys.time(), t0, units = "secs"))
  base = tibble(model = name, id = row$id, kind = row$kind, wording = row$wording, sec = sec)
  if (inherits(res, "error")) { stop_if_fatal(conditionMessage(res)); return(list(x = mutate(base, error = str_trunc(conditionMessage(res), 300)))) }
  h = planned_hits(db, res$gathered, row$doc_id, al)
  code_hit = nrow(res$gathered$code %||% tibble()) > 0 && "doc_id" %in% names(res$gathered$code) && row$doc_id %in% res$gathered$code$doc_id
  v = res$retrieval
  jr = list(question = row$question, doc_id = row$doc_id)
  j = if (dry) list(verdict = "correct", unsupported_claims = 0L, wrongly_said_missing = FALSE, reason = "dry run") else
    tryCatch(judge(model_profile(JUDGE)$adviser, judge_key, db, list(question = row$question, doc_id = row$doc_id), res),
             error = function(e) e)
  if (inherits(j, "error")) { stop_if_fatal(conditionMessage(j)); j = list(verdict = NA_character_, reason = conditionMessage(j)) }
  ck = res$checks
  x = mutate(base, mode = res$mode, rank = h$rank, formula_hit = h$formula_hit, code_hit = code_hit, passages = sum(res$gathered$sources$kind == "passage"),
             searches = nrow(v$agent$searches %||% tibble()), stop = v$agent$stop %||% "", search_mode = v$mode %||% "", calls = res$calls,
             verdict = j$verdict, unsupported = as.integer(j$unsupported_claims %||% NA), cites_valid = ck$cites_valid, tokens_valid = ck$tokens_valid,
             code_ok = ck$code_parses, words = ck$words, usd = res$usd, usd_judge = attr(j, "usage")$usd %||% 0, error = NA_character_)
  a = tibble(model = name, id = row$id, wording = row$wording, question = row$question, verdict = j$verdict, reason = j$reason, answer = res$answer,
             searches = paste(sprintf("%s: %s", v$agent$searches$kind, v$agent$searches$query), collapse = " | "))
  list(x = x, a = a)
}

COLS <- c("model", "id", "kind", "wording", "sec", "mode", "rank", "formula_hit", "code_hit", "passages", "searches", "stop", "search_mode", "calls",
          "verdict", "unsupported", "cites_valid", "tokens_valid", "code_ok", "words", "usd", "usd_judge", "error")

read_out <- function(f) if (file.exists(f)) read_csv(f, col_types = cols(id = "c", error = "c", stop = "c", verdict = "c", mode = "c", search_mode = "c", code_hit = "l"), progress = FALSE)

main_run <- function(names, dry = FALSE, n = NA) {
  # Each model's chat key is the variable its profile names; a local model needs none, but search_library()
  #   embeds only for a non-empty key, so it is given a word.
  key_of = function(name) if (dry) "dry-run-not-a-key" else if (MODEL_SET[[name]]$where == "ollama") "local" else Sys.getenv(model_profile(name)$key_env)
  if (!dry) {
    need = c(map_chr(keep(set_names(c(names, JUDGE)), function(n) MODEL_SET[[n]]$where != "ollama"), function(n) model_profile(n)$key_env),
             MODEL_PROFILES$test$embed$key_env)
    missing = unique(discard(need, function(v) nzchar(Sys.getenv(v))))
    if (length(missing)) stop("Set ", paste(missing, collapse = " and "), ".", call. = FALSE)
  }
  judge_key = key_of(JUDGE)
  out = if (dry) DRY_CSV else OUT_CSV
  if (dry && file.exists(out)) file.remove(out)
  q = questions()
  if (!is.na(n)) q = head(q, n)
  db = store_connect(STORE_PATH)
  con = store_con()
  al = alias_docs(db)
  keep = list(cm = call_model, et = embed_texts, eb = embed_batch, mp = MODEL_PROFILES, rm = RETRIEVAL_MODE, sec = AGENT_MAX_SECONDS)
  on.exit({ dbDisconnect(db, shutdown = TRUE); call_model <<- keep$cm; embed_texts <<- keep$et; embed_batch <<- keep$eb
            MODEL_PROFILES <<- keep$mp; RETRIEVAL_MODE <<- keep$rm; AGENT_MAX_SECONDS <<- keep$sec }, add = TRUE)
  RETRIEVAL_MODE <<- "agent"
  AGENT_MAX_SECONDS <<- TEST_AGENT_SECONDS
  MODEL_PROFILES <<- c(keep$mp, set_names(map(names, model_profile), paste0("m_", names)))
  spent = new.env()
  old = read_out(out)
  spent$usd = sum(old$usd, old$usd_judge, na.rm = TRUE)
  call_model <<- function(m, kind, ...) {
    r = tryCatch(if (dry) dry_call(m, kind, ...) else if (identical(m$base_url, "ollama")) ollama_call(m, kind, ...) else keep$cm(m, kind, ...),
                 error = function(e) { if (!identical(m$base_url, "ollama")) spent$usd = spent$usd + FAILED_USD; stop(e) })
    spent$usd = spent$usd + (attr(r, "usage")$usd %||% 0)
    r
  }
  if (dry) embed_batch <<- function(x, e, ...) list(vectors = matrix(runif(length(x) * e$dimensions), length(x)), tokens = sum(nchar(x)) / 4, usd = 0)
  else embed_texts <<- cached_embed(keep$et)
  walk(names, function(name) {
    local = MODEL_SET[[name]]$where == "ollama"
    done = if (is.null(old)) character() else paste(old$id, old$wording)[old$model == name]
    todo = q |> filter(!paste(id, wording) %in% done)
    if (!nrow(todo)) return(message(name, ": nothing left to run"))
    if (local && !dry) {
      if (!dir.create(LOCK, showWarnings = FALSE)) return(message(name, ": skipped, another job holds ", LOCK))
      on.exit({ unlink(LOCK, recursive = TRUE); system2("ollama", c("stop", MODEL_SET[[name]]$id), stdout = FALSE, stderr = FALSE) }, add = TRUE)
    }
    message(sprintf("%s: %d questions, $%.2f spent so far, stops at $%.2f", MODEL_SET[[name]]$label, nrow(todo), spent$usd, MODELS_MAX_USD))
    walk(seq_len(nrow(todo)), function(i) {
      if (!dry && spent$usd >= MODELS_MAX_USD) return(NULL)
      r = run_one(name, todo[i, ], con, db, al, key_of(name), judge_key, spent, dry)
      x = r$x
      x[setdiff(COLS, names(x))] = NA
      write_csv(x[COLS], out, append = file.exists(out), na = "")
      if (!dry && !is.null(r$a)) { dir.create(dirname(MODEL_ANSWERS_CSV), showWarnings = FALSE, recursive = TRUE); write_csv(r$a, MODEL_ANSWERS_CSV, append = file.exists(MODEL_ANSWERS_CSV), na = "") }
      if (i %% 8 == 0) message(sprintf("  %d/%d, $%.2f", i, nrow(todo), spent$usd))
    })
    if (local && !dry) { unlink(LOCK, recursive = TRUE); system2("ollama", c("stop", MODEL_SET[[name]]$id), stdout = FALSE, stderr = FALSE) }
  })
  invisible(read_out(out))
}

# ---- the estimate and the report -----------------------------------------------------------------------------------

# The cost of a live run of every model, Sonnet included, from the tokens the dry run's calls carried (prompts as built, answers
#   given typical lengths), with a margin for re-asked and longer replies. The judge is JUDGE for every answer.
COST_MARGIN <- 1.5
main_cost <- function() {
  tok = new.env(); tok$x = list()
  real = dry_call
  dry_call <<- function(m, kind, ...) { r = real(m, kind, ...); tok$x = c(tok$x, list(tibble(kind = kind, input = attr(r, "usage")$tokens[["input"]], output = attr(r, "usage")$tokens[["output"]]))); r }
  on.exit(dry_call <<- real)
  main_run(BASELINE, dry = TRUE)
  t = list_rbind(tok$x)
  n_q = nrow(questions())
  per_q = c(input = sum(t$input), output = sum(t$output)) / n_q
  judge_q = c(input = 6000, output = 250)   # the question, the answer, its sources and the course passage
  est = imap(MODEL_SET, function(x, nm) tibble(model = nm, label = x$label, where = x$where,
    usd_model = n_q * sum(per_q * x$price) / 1e6 * COST_MARGIN,
    usd_judge = n_q * sum(judge_q * MODEL_SET[[JUDGE]]$price) / 1e6 * COST_MARGIN)) |> list_rbind() |> mutate(usd = usd_model + usd_judge)
  cat(sprintf("%d questions (24 in two wordings); per question, all calls of one model: %s input and %s output tokens (dry run, before the margin of %.1f)\n\n",
              n_q, format(round(per_q[["input"]]), big.mark = ","), format(round(per_q[["output"]]), big.mark = ","), COST_MARGIN))
  print(est |> mutate(across(starts_with("usd"), function(v) round(v, 2))), n = Inf, width = 200)
  cat(sprintf("\nTotal: $%.2f, of which the judge $%.2f. Embeddings: under $0.01.\n", sum(est$usd), sum(est$usd_judge)))
}

# Source found: the question's source document among what was gathered: a passage, a formula from it, or (in
#   runs since the column was added) an R example from it. A model that searched only formulas or code is not
#   counted as missing the source.
main_report <- function() {
  d = read_out(OUT_CSV)
  if (is.null(d)) stop("Nothing has been run yet.", call. = FALSE)
  if (!"code_hit" %in% names(d)) d$code_hit = NA
  d = d |> mutate(found = (!is.na(rank) & rank <= 10) | formula_hit %in% TRUE | code_hit %in% TRUE, ok = verdict %in% "correct")
  lab = function(m) map_chr(m, function(x) MODEL_SET[[x]]$label)
  order = names(MODEL_SET)
  s = d |> group_by(model) |> summarise(n = n(), failed = sum(!is.na(error)),
          course = mean(ok[wording == "course"]), plain = mean(ok[wording == "plain"]), partly = mean(verdict %in% "partly correct"),
          incorrect = sum(verdict %in% "incorrect"), found = mean(found), cites = mean(cites_valid %in% TRUE), advice = sum(mode %in% "advice"),
          sec = median(sec), searches = mean(searches, na.rm = TRUE), usd = sum(usd, na.rm = TRUE) / n(), .groups = "drop") |>
    arrange(match(model, order))
  b = d |> filter(model == BASELINE) |> select(id, wording, b_ok = ok)
  vs = d |> filter(model != BASELINE) |> left_join(b, by = c("id", "wording")) |> group_by(model) |>
    summarise(lost = sum(b_ok & !ok), gained = sum(!b_ok & ok), .groups = "drop")
  s = s |> left_join(vs, by = "model")
  f = function(x) sprintf("%.0f%%", 100 * x)
  tab = s |> transmute(Model = lab(model), `Correct, course words` = f(course), `Correct, plain words` = f(plain), `Partly correct` = f(partly),
                       Incorrect = incorrect, `Right where the baseline was wrong / wrong where it was right` = if_else(model == BASELINE, "baseline", sprintf("%d / %d", gained, lost)),
                       `Source found` = f(found), `Valid citations` = f(cites), `Answered as advice` = advice, Failed = failed,
                       `Median seconds` = round(sec), Searches = round(searches, 1), `USD a question` = sprintf("%.4f", usd))
  total = sum(d$usd, d$usd_judge, na.rm = TRUE)
  md = c(paste0("# Models for agent mode, ", format(Sys.Date())), "",
         sprintf("Each model ran the whole question alone (the plan, the manager's searches, the rerank and the answer) on 24 gold questions, each asked in the course's words and in plain words (tests/plain.csv): %d runs, all of them live, $%.2f in all with the judge.", nrow(d), total),
         paste0("Correct is the grade of ", MODEL_SET[[JUDGE]]$id, " against a passage of the question's source document (tests/eval.R's judge). Source found: that document among what was gathered (a passage, a formula from it, or an R example from it)."), "",
         paste("|", paste(names(tab), collapse = " | "), "|"), paste("|", paste(rep("---", ncol(tab)), collapse = " | "), "|"),
         pmap_chr(tab, function(...) paste("|", paste(c(...), collapse = " | "), "|")), "",
         "## How far to trust this", "",
         "- 24 questions per wording: a difference of one question is 4 points, and differences under about 15 points between two models may be chance.",
         paste0("- The judge is ", MODEL_SET[[JUDGE]]$id, ", the baseline, which may favour answers written like its own."),
         "- Local models ran 4-bit in Ollama on a laptop GPU (RTX 4070, 8 GB) with a context of 32,768 tokens; their seconds are this machine's, and the hosted Gemmas ran on OpenRouter's providers.",
         "- Not tested: the advice cases (tests/advice.csv), the chat's short replies, and the default (non-agent) search.")
  writeLines(md, OUT_MD)
  cat(md, sep = "\n")
}

if (sys.nframe() == 0L) {
  args = commandArgs(trailingOnly = TRUE)
  what = match.arg(head(args, 1), c("dry", "cost", "run", "report"))
  suppressPackageStartupMessages(source("app.R"))
  source("tests/eval.R")   # make_gold(), alias_docs(), planned_hits(), judge(), stop_if_fatal(); its own main does not run
  pick = setdiff(args[-1], "")
  bad = setdiff(pick, names(MODEL_SET))
  if (length(bad)) stop("Unknown models: ", paste(bad, collapse = ", "), ". They are: ", paste(names(MODEL_SET), collapse = ", "), call. = FALSE)
  if (!length(pick)) pick = if (what == "cost") names(MODEL_SET) else RUN_DEFAULT
  switch(what, dry = { d = main_run(pick, dry = TRUE); print(count(d, model, wording, failed = !is.na(error))) },
         cost = main_cost(), run = invisible(main_run(pick)), report = main_report())
}

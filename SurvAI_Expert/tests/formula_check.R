# A blind check of the formula (equation) questions: can the passages each search puts first answer
#   the question? The search test credits only the document a question was written from; this asks a
#   model to judge the passages themselves, not knowing which search found them.
# Run from SurvAI_Expert/ (needs vectors in the store, the retrieve model's key and
#   OPENROUTER_API_KEY):  Rscript --no-init-file tests/formula_check.R
#   That reruns tests/eval.R compare rerank first (one rerank call a question), then makes at most
#   2 calls a formula question and CHECK_CONTROLS more. Writes tests/formula_check.md.
#
# The rule, fixed before the first grade was seen:
#   * Compared: the first 5 passages of a (keyword) and of d (hybrid + rerank) for each formula question.
#   * Each set is graded on its own: yes (1), partly (0.5) or no (0). The grader is not the reranking
#     model, is not told of any search or document name, and sees the passages in an order unrelated
#     to their rank.
#   * d is no worse on formula questions when its mean score is at least a's AND it is better on at
#     least as many questions as it is worse on.
#   * The grader is trusted only when it says "no" to at least 9 of 10 controls (a question given the
#     passages found for another question).
#   * This does not replace the pass rule of tests/eval.R compare. It is evidence for a decision.

CHECK_GRADER <- list(api = "openai", base_url = "https://openrouter.ai/api/v1", id = "openai/gpt-6.2-sol",
                     effort = c(judge = "low"), json = "prompt", price = c(input = 2, output = 10, cached = 0.2))
CHECK_KEY_ENV <- "OPENROUTER_API_KEY"
CHECK_TOP <- 5L
CHECK_CONTROLS <- 10L
CHECK_SEED <- 20261207L
CHECK_MD <- "tests/formula_check.md"
SCORE <- c(yes = 1, partly = 0.5, no = 0)

CHECK_SYSTEM <- paste(
  "You are given a survey methodology question that asks for a formula or calculation, and some passages from a",
  "library, in no particular order. Judge only whether a person could answer the question from these passages.",
  "'yes': they give the formula or procedure asked for, right for the setting the question describes, with enough",
  "to apply it. 'partly': they give part of it, a related or more general formula that needs outside knowledge to",
  "adapt, or the idea without the formula. 'no': they do not give it. Reply with one JSON object only:",
  "{\"verdict\": \"yes\" | \"partly\" | \"no\", \"reason\": \"one sentence\"}.")

CHECK_SCHEMA <- list(type = "object", additionalProperties = FALSE, required = list("verdict", "reason"),
                     properties = list(verdict = list(type = "string", enum = as.list(names(SCORE))), reason = list(type = "string")))

# The passages as the grader reads them: ordered by a hash of their ids, so rank cannot be read off.
check_prompt <- function(con, question, ids) {
  ids = ids[order(map_chr(ids, digest::digest, algo = "sha256", serialize = FALSE))]
  p = passages_by_id(con, ids, 0)
  paste0("Question:\n", question, "\n\nPassages:\n\n",
         paste0("--- passage ", seq_along(ids), " ---\n", p$heading_path, "\n", str_trunc(p$text, SOURCE_TEXT_CHARS), collapse = "\n\n"))
}

check_grade <- function(prompt, key) {
  j = tryCatch(call_json(CHECK_GRADER, "judge", CHECK_SYSTEM, prompt, key, CHECK_SCHEMA), error = function(e) e)
  if (inherits(j, "error")) return(tibble(verdict = NA_character_, reason = conditionMessage(j), usd = 0))
  v = tolower(str_trim(as.character(j$verdict %||% "")))
  tibble(verdict = if (v %in% names(SCORE)) v else NA_character_, reason = as.character(j$reason %||% ""), usd = attr(j, "usage")$usd)
}

# out: what main_compare(TRUE) of tests/eval.R returned.
formula_check <- function(out) {
  g = gold_halves() |> mutate(question = as.character(question))
  con = store_connect(STORE)
  on.exit(dbDisconnect(con, shutdown = TRUE), add = TRUE)
  key = Sys.getenv(CHECK_KEY_ENV)
  eq = which(g$kind == "equation")
  top = list(a = map(g$question[eq], function(q) search_passages(con, q, k = CHECK_TOP)$passage_id),
             d = map(eq, function(i) head(out$rerank[[i]]$order, CHECK_TOP)))
  # the sets graded must be the ones the comparison scored
  docs_of = passage_docs(con)
  iwalk(top, function(x, v) {
    scored = out$ranks |> filter(variant == v)
    scored = scored$rank[match(g$id[eq], scored$id)] %in% seq_len(CHECK_TOP)
    stopifnot(identical(!is.na(map2_int(x, g$doc_id[eq], gold_rank, docs_of = docs_of)), scored))
  })
  set.seed(CHECK_SEED)
  ctl = sample(length(eq), CHECK_CONTROLS)
  other = ctl %% length(eq) + 1L
  jobs = bind_rows(tibble(n = seq_along(eq), variant = "a", ids = top$a), tibble(n = seq_along(eq), variant = "d", ids = top$d),
                   tibble(n = ctl, variant = "control", ids = top$a[other]))
  jobs$prompt = map2_chr(jobs$n, jobs$ids, function(n, ids) check_prompt(con, g$question[eq[n]], ids))
  todo = unique(jobs$prompt)   # the same set for the same question is graded once
  todo = todo[sample(length(todo))]
  message(sprintf("%d formula questions; %d calls to %s.", length(eq), length(todo), CHECK_GRADER$id))
  graded = map(seq_along(todo), function(i) {
    if (i %% 20 == 0) message(sprintf("  %d/%d graded", i, length(todo)))
    check_grade(todo[i], key) |> mutate(prompt = todo[i])
  }) |> list_rbind()
  J = left_join(jobs, graded, by = "prompt")
  J$id = g$id[eq[J$n]]
  check_report(J, out, g, eq, usd = sum(graded$usd, na.rm = TRUE), calls = length(todo))
}

check_report <- function(J, out, g, eq, usd, calls) {
  W = J |> filter(variant != "control") |> select(n, variant, verdict) |> pivot_wider(names_from = variant, values_from = verdict) |>
    mutate(sa = unname(SCORE[a]), sd = unname(SCORE[d]))
  ok = W |> filter(!is.na(sa), !is.na(sd))
  better = sum(ok$sd > ok$sa); worse = sum(ok$sd < ok$sa)
  controls = J |> filter(variant == "control")
  trusted = sum(controls$verdict %in% "no") >= ceiling(0.9 * nrow(controls))
  no_worse = mean(ok$sd) >= mean(ok$sa) && better >= worse
  counts = tibble(search = c("a. keyword", "d. hybrid + rerank"), yes = c(sum(ok$a == "yes"), sum(ok$d == "yes")),
                  partly = c(sum(ok$a == "partly"), sum(ok$d == "partly")), no = c(sum(ok$a == "no"), sum(ok$d == "no")),
                  mean_score = sprintf("%.3f", c(mean(ok$sa), mean(ok$sd))))
  rank_of = function(v) out$ranks$rank[out$ranks$variant == v][match(g$id[eq], out$ranks$id[out$ranks$variant == v])]
  moved = tibble(n = seq_along(eq), a5 = rank_of("a") %in% 1:5, d5 = rank_of("d") %in% 1:5) |> inner_join(ok, by = "n")
  group_line = function(label, x) tibble(`questions where the search test says` = label, n = nrow(x), `d better` = sum(x$sd > x$sa),
                                         same = sum(x$sd == x$sa), `d worse` = sum(x$sd < x$sa))
  by_test = bind_rows(group_line("d lost the document from the first 5", filter(moved, a5, !d5)),
                      group_line("d gained it", filter(moved, !a5, d5)),
                      group_line("both found it", filter(moved, a5, d5)),
                      group_line("neither found it", filter(moved, !a5, !d5)))
  rows = moved |> mutate(question = str_trunc(str_replace_all(str_squish(g$question[eq[n]]), fixed("|"), "/"), 90)) |>
    transmute(question, `a: document in first 5` = if_else(a5, "yes", "no"), `d: document in first 5` = if_else(d5, "yes", "no"),
              `a grade` = a, `d grade` = d)
  md = c(paste0("# Blind check of the formula questions, ", format(Sys.Date())), "",
         sprintf(paste("For each of the %d formula questions, the first %d passages of keyword search (a) and of hybrid + rerank (d) were",
                       "graded by `%s`, which was not told how they were found: could the question be answered from them?",
                       "The rule was fixed in `tests/formula_check.R` before the first grade."), length(eq), CHECK_TOP, CHECK_GRADER$id), "",
         "## Result", "", md_table(counts), "",
         sprintf("d better on %d questions, worse on %d, the same on %d (two-sided sign test p = %s). %d question(s) without both grades.",
                 better, worse, sum(ok$sd == ok$sa),
                 if (better + worse) sprintf("%.2f", binom.test(better, better + worse)$p.value) else "not defined", length(eq) - nrow(ok)), "",
         sprintf("Controls: %d of %d graded \"no\", so the grader is %s.", sum(controls$verdict %in% "no"), nrow(controls),
                 if (trusted) "trusted" else "NOT trusted"), "",
         sprintf("**By the rule, hybrid + rerank is %s on formula questions.**", if (!trusted) "not judged" else if (no_worse) "no worse" else "worse"), "",
         "## Against the search test", "", md_table(by_test), "",
         "## By question", "", md_table(rows), "",
         sprintf("%d calls, about $%.2f.", calls, usd))
  writeLines(md, CHECK_MD, useBytes = TRUE)
  message("Wrote ", CHECK_MD)
  invisible(J)
}

if (sys.nframe() == 0L) {
  suppressPackageStartupMessages(source("app.R"))
  sys.source("tests/eval.R", envir = globalenv())
  invisible(formula_check(main_compare(TRUE)))
}

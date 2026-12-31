# Run from inside store/, after build/make.R:  Rscript --no-init-file tests/eval_sections.R [out.csv]
# Retrieval evaluation scored by R: no model, no embedding, no network. Prints counts and scores only.
#   (a) the document metrics of the gold.csv questions on export_v2/full against baseline_keyword.csv, the figures of the first store;
#   (b) section hit@1, hit@3, hit@6 and MRR on the answerable rows of gold_sections_v2.csv, for the question
#       alone and with the theme tags, the search phrases, or both, that its design facts give;
#   (c) the support score on answerable and unanswerable questions.
# With no argument it writes tests/eval_sections.csv and renders the block of numbers in README.md; with a
#   file name it writes that file only (run_all.R uses this to see that the committed CSV is current).
# Sourced, it only defines. theme_id in gold_sections_v2.csv is a label and is never given to the search.

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(stringr)
  library(tibble)
  library(readr)
})

EVAL_CSV <- "tests/eval_sections.csv"
README <- "README.md"
NUMBERS_START <- "<!-- numbers:start (written by tests/eval_sections.R; do not edit by hand) -->"
NUMBERS_END <- "<!-- numbers:end -->"
SMALL_SENTENCE <- "A comparison this small cannot detect a moderate gain, so no variant is switched on by default because of it."

SECTION_K <- 6L        # sections asked for, the default of library_search(); MRR is counted within them
BOOT_REPS <- 2000L
BOOT_SEED <- 20261223L
VARIANTS <- list(question_only = character(), tags = "tags", phrases = "phrases", both = c("tags", "phrases"))
SPLITS <- c("tune", "test", "all")
EVAL_COLUMNS <- c("block", "set", "variant", "split", "n", "n_fact", "n_unanswerable", "hit1", "hit3", "hit5", "hit6",
                  "hit10", "mrr", "better", "worse", "p_value", "min", "q1", "median", "q3", "max", "auc", "auc_low",
                  "auc_high", "threshold", "answerable_at_or_above", "unanswerable_below")

in_split <- function(x, split) if (split == "all") x else x[x$split == split, ]

# "weights=yes;cluster=no" as list(weights = "yes", cluster = "no"); "" as list().
parse_facts <- function(x) {
  pairs = str_split(x, ";")[[1]]
  pairs = pairs[nzchar(pairs)]
  if (!length(pairs)) return(list())
  parts = str_split_fixed(pairs, "=", 2)
  set_names(as.list(parts[, 2]), parts[, 1])
}

# ---- (b) sections -------------------------------------------------------------------------------------------

# The position of the first gold section among those returned, or NA.
section_rank <- function(store, question, facts, gold, use) {
  found = library_search(store, question, facts = facts, k = SECTION_K, unit = "section", use = use)
  match(TRUE, found$section_id %in% gold)
}

reciprocal <- function(rank) coalesce(1 / rank, 0)

section_metrics <- function(rank) tibble(n = length(rank), hit1 = mean(rank %in% 1), hit3 = mean(rank %in% 1:3),
                                         hit6 = mean(rank %in% 1:6), mrr = mean(reciprocal(rank)))

# Discordant pairs on the reciprocal rank, variant against question only, and the two-sided exact sign
#   test on them. No discordant pair: no p-value.
sign_test <- function(rank, base) {
  better = sum(reciprocal(rank) > reciprocal(base))
  worse = sum(reciprocal(rank) < reciprocal(base))
  p = if (better + worse == 0) NA_real_ else stats::binom.test(better, better + worse, 0.5)$p.value
  tibble(better = better, worse = worse, p_value = p)
}

# gold: the gold_sections rows. One row per answerable question and variant; part A carries no design
#   fact, so only the question alone is run for it.
section_ranks <- function(store, gold) {
  a = gold |> filter(answerable == "TRUE")
  facts = map(a$facts, parse_facts)
  a$has_fact = map_lgl(facts, function(f) any(unlist(f) != "unknown"))
  stopifnot("a part A row has a design fact" = !any(a$has_fact & a$part == "A"))
  map(names(VARIANTS), function(v) {
    run = which(v == "question_only" | a$part == "B")
    rank = map_int(run, function(i)
      section_rank(store, a$question[i], facts[[i]], str_split(a$section_ids[i], ";")[[1]], VARIANTS[[v]]))
    a[run, c("qid", "part", "split", "has_fact")] |> mutate(variant = v, rank = rank)
  }) |> list_rbind()
}

section_rows_eval <- function(ranks) {
  one = function(set, x, variant, split) {
    d = in_split(x[x$variant == variant, ], split)
    out = section_metrics(d$rank) |> mutate(block = "section", set = set, variant = variant, split = split, n_fact = sum(d$has_fact))
    if (variant != "question_only") {
      base = in_split(x[x$variant == "question_only", ], split)
      stopifnot(identical(base$qid, d$qid))
      out = bind_cols(out, sign_test(d$rank, base$rank))
    }
    out
  }
  plain = expand.grid(split = SPLITS, set = c("A", "B"), stringsAsFactors = FALSE)
  with_fact = expand.grid(split = SPLITS, variant = names(VARIANTS), stringsAsFactors = FALSE)
  bind_rows(
    pmap(plain, function(split, set) one(set, filter(ranks, part == set), "question_only", split)),
    pmap(with_fact, function(split, variant) one("B with a fact", filter(ranks, part == "B", has_fact), variant, split))
  )
}

# ---- (c) support --------------------------------------------------------------------------------------------

# The share of (answerable, unanswerable) pairs in which the answerable question scores higher; a tie
#   counts half.
auc <- function(yes, no) mean(outer(yes, no, ">") + 0.5 * outer(yes, no, "=="))

# 95% percentile bootstrap interval: questions resampled with replacement within each of the two groups.
auc_interval <- function(yes, no, reps = BOOT_REPS, seed = BOOT_SEED) {
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
  again = map_dbl(seq_len(reps), function(i) auc(sample(yes, replace = TRUE), sample(no, replace = TRUE)))
  stats::quantile(again, c(0.025, 0.975), names = FALSE)
}

# "At or above the threshold is answerable." Candidates are the midpoints between neighbouring scores;
#   the one with the largest share of answerable above plus share of unanswerable below, the lowest
#   such one when several tie (it flags fewer answerable questions).
choose_threshold <- function(yes, no) {
  s = sort(unique(c(yes, no)))
  cut = (head(s, -1) + tail(s, -1)) / 2
  j = map_dbl(cut, function(t) mean(yes >= t) + mean(no < t))
  cut[which(j >= max(j) - 1e-9)[1]]
}

distribution <- function(x) {
  q = stats::quantile(x, c(0, 0.25, 0.5, 0.75, 1), names = FALSE)
  tibble(n = length(x), min = q[1], q1 = q[2], median = q[3], q3 = q[4], max = q[5])
}

# scored: the gold_sections rows with a column support. The threshold is chosen on part B 'tune' only.
support_rows_eval <- function(scored) {
  group = function(set, answerable_is, split) {
    x = in_split(scored, split)
    x = x[x$part %in% set & x$answerable == answerable_is, ]
    x$support
  }
  row = function(data, set, variant, split) mutate(data, block = "support", set = set, variant = variant, split = split)
  sets = list(B = "B", `A+B` = c("A", "B"))
  dists = bind_rows(
    map(SPLITS, function(s) row(distribution(group("A", "TRUE", s)), "A", "answerable", s)),
    map(SPLITS, function(s) row(distribution(group("B", "TRUE", s)), "B", "answerable", s)),
    map(SPLITS, function(s) row(distribution(group("B", "FALSE", s)), "B", "unanswerable", s))
  )
  aucs = imap(sets, function(parts, set) map(SPLITS, function(s) {
    yes = group(parts, "TRUE", s)
    no = group("B", "FALSE", s)
    ci = auc_interval(yes, no)
    row(tibble(n = length(yes), n_unanswerable = length(no), auc = auc(yes, no), auc_low = ci[1], auc_high = ci[2]), set, "auc", s)
  }) |> list_rbind()) |> list_rbind()
  threshold = choose_threshold(group("B", "TRUE", "tune"), group("B", "FALSE", "tune"))
  at = map(c("tune", "test"), function(s) {
    yes = group("B", "TRUE", s)
    no = group("B", "FALSE", s)
    row(tibble(n = length(yes), n_unanswerable = length(no), threshold = threshold,
               answerable_at_or_above = mean(yes >= threshold), unanswerable_below = mean(no < threshold)), "B", "threshold", s)
  }) |> list_rbind()
  bind_rows(dists, aucs, at)
}

# ---- (a) documents ------------------------------------------------------------------------------------------

document_rows_eval <- function(store) {
  g = gold_questions("tests/gold.csv", store$t$docs$id)
  of = docs_of(store)
  res = g |> mutate(rank = map2_int(question, doc_id, function(q, doc) {
    r = search_library(store, q, k = DEPTH, mode = "keyword", rerank = FALSE, key = "", profile = "test")
    first_rank(r$passages$passage_id, doc, of)
  }))
  now = bind_rows(metrics(res) |> mutate(set = "all", .before = 1),
                  split(res, res$kind) |> map(metrics) |> list_rbind(names_to = "set"))
  base = read_csv("tests/baseline_keyword.csv", col_types = cols(set = col_character(), .default = col_double()), progress = FALSE)
  bind_rows(mutate(select(base, -any_of("spec")), variant = "baseline"), mutate(now, variant = "export_v2/full")) |>
    mutate(block = "document", split = "all") |>
    arrange(set != "all", set, variant)
}

# ---- the table ----------------------------------------------------------------------------------------------

evaluate <- function() {
  store = memory_store("export_v2/full")
  gold = read_csv("tests/gold_sections_v2.csv", col_types = cols(.default = col_character()), na = character(), progress = FALSE)
  sections = readRDS("export_v2/full/sections.rds")
  themes = readRDS("export_v2/full/themes.rds")
  size = tibble(block = "store", set = c("documents", "passages", "sections", "themes"),
                n = c(nrow(store$t$docs), nrow(store$t$passages), nrow(sections), nrow(themes)))
  scored = gold |> mutate(support = map_dbl(question, function(q) support_score(store, q)))
  all_rows = bind_rows(size, document_rows_eval(store), section_rows_eval(section_ranks(store, gold)), support_rows_eval(scored))
  missing = setdiff(EVAL_COLUMNS, names(all_rows))
  all_rows[missing] = NA
  all_rows[EVAL_COLUMNS] |> mutate(across(where(is.double), function(x) round(x, 4)))
}

# ---- the block of numbers in README.md ----------------------------------------------------------------------

md_table <- function(x, columns) {
  cells = x[unname(columns)]
  cells[is.na(cells)] = "-"
  c(paste0("| ", paste(names(columns), collapse = " | "), " |"),
    paste0("|", strrep("---|", length(columns))),
    paste0("| ", do.call(paste, c(as.list(cells), sep = " | ")), " |"))
}

# Built from the CSV as text, so every number reads in README.md exactly as it does in the file.
readme_block <- function(csv = EVAL_CSV) {
  x = read_csv(csv, col_types = cols(.default = col_character()), progress = FALSE)
  b = function(block, variants = NULL) x[x$block == block & (is.null(variants) | x$variant %in% variants), ]
  s = b("store")
  c(NUMBERS_START,
    "",
    paste0("Store: ", paste(s$n, s$set, collapse = ", "), "."),
    "",
    "**Right document found** (keyword search, `tests/gold.csv`):",
    "",
    md_table(b("document"), c(questions = "set", store = "variant", n = "n", `hit@1` = "hit1", `hit@5` = "hit5",
                              `hit@10` = "hit10", MRR = "mrr")),
    "",
    "**Right section found** (`tests/gold_sections_v2.csv`; better, worse and p are against the question alone):",
    "",
    md_table(b("section"), c(questions = "set", split = "split", variant = "variant", n = "n", `n with a fact` = "n_fact",
                             `hit@1` = "hit1", `hit@3` = "hit3", `hit@6` = "hit6", `MRR@6` = "mrr", better = "better",
                             worse = "worse", `sign test p` = "p_value")),
    "",
    "**Support score**, distribution:",
    "",
    md_table(b("support", c("answerable", "unanswerable")),
             c(part = "set", split = "split", questions = "variant", n = "n", min = "min", q1 = "q1", median = "median",
               q3 = "q3", max = "max")),
    "",
    "AUC, answerable against the unanswerable questions of part B:",
    "",
    md_table(b("support", "auc"), c(`answerable from` = "set", split = "split", `n answerable` = "n",
                                    `n unanswerable` = "n_unanswerable", AUC = "auc", `95% low` = "auc_low", `95% high` = "auc_high")),
    "",
    "Threshold, chosen on part B 'tune', **provisional**:",
    "",
    md_table(b("support", "threshold"), c(split = "split", threshold = "threshold", `n answerable` = "n",
                                          `answerable at or above` = "answerable_at_or_above",
                                          `n unanswerable` = "n_unanswerable", `unanswerable below` = "unanswerable_below")),
    "",
    NUMBERS_END)
}

# The lines of the block as README.md holds them now; character(0) when a marker is missing.
readme_now <- function(readme = README) {
  lines = read_lines(readme)
  from = match(NUMBERS_START, lines)
  to = match(NUMBERS_END, lines)
  if (is.na(from) || is.na(to) || to < from) character() else lines[from:to]
}

write_readme_block <- function(readme = README, csv = EVAL_CSV) {
  lines = read_lines(readme)
  from = match(NUMBERS_START, lines)
  to = match(NUMBERS_END, lines)
  if (is.na(from) || is.na(to) || to < from) stop(readme, " lacks the two markers of the numbers block.", call. = FALSE)
  write_lines(c(head(lines, from - 1L), readme_block(csv), tail(lines, length(lines) - to)), readme)
}

eval_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  stopifnot("run from inside store/" = basename(getwd()) == "store")
  walk(c("R/retrieve.R", "R/memory.R", "R/embed.R", "R/design_facts.R", "R/support.R", "R/search_log.R",
         "R/library_search.R", "tests/score.R"), source)
  assign("MODEL_PROFILE", "test", globalenv())
  assign("RETRIEVAL_MODE", "keyword", globalenv())
  assign("RERANK", FALSE, globalenv())
  # Any HTTP request made through httr2 stops the run.
  httr2::local_mocked_responses(function(req) stop("A network request was made.", call. = FALSE), env = environment())

  local_options = options(width = 200)
  on.exit(options(local_options))
  out = if (length(args)) args[1] else EVAL_CSV
  x = evaluate()
  write_csv(x, out, na = "", eol = "\n")

  show = function(block, title) {
    d = x[x$block == block, ]
    d = d[, map_lgl(d, function(v) !all(is.na(v)))]
    d = mutate(d[, names(d) != "block"], across(everything(), function(v) coalesce(as.character(v), "-")))
    cat("\n", title, "\n", sep = "")
    print(as.data.frame(d), row.names = FALSE)
  }
  show("document", "(a) Right document, export_v2/full against the baseline")
  show("section", "(b) Right section. MRR is counted within the sections returned (6 asked). Part A has no design facts.")
  cat("Discordant: better / worse reciprocal rank than the question alone; p: two-sided exact sign test.\n",
      SMALL_SENTENCE, "\n", sep = "")
  show("support", "(c) Support score")
  cat("AUC interval: 95% percentile bootstrap over questions, resampled within group, ", BOOT_REPS,
      " draws, seed ", BOOT_SEED, ".\nThe threshold is chosen on part B 'tune' and is provisional.\n", sep = "")
  if (!length(args)) write_readme_block()
  cat("\nWritten: ", out, if (!length(args)) paste0(" and the numbers block of ", README), "\nAll checks passed.\n", sep = "")
}

if (sys.nframe() == 0L) eval_main()

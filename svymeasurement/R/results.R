# results.R: scoring, group comparison, and the facts the report and the
#   writing requests are given. Function definitions and constants only. The
#   statistics are the engine's (R/engine.R).

#   1. Scoring
#   2. Group comparison
#   3. Evidence in words
#   4. Report pieces that hold no result of their own


# Section 1 places the respondents the model was fitted on.
#______________________________________________________________________________

# scored has one row per respondent in the analysis: row (its place in the
#   file) and one column per factor, in population standard deviations. The
#   factor columns are named by factor key.
score_model <- function(m, an) {
  S = score_factors(m)
  list(scored = bind_cols(tibble(row = which(an$keep)), S), coverage = score_coverage(an))
}

# Who the results rest on.
score_coverage <- function(an) {
  n = length(an$keep)
  k = sum(an$keep)
  w = weights(an$rep_des, type = "sampling")
  w = replace(w, is.na(w), 0)
  tibble(group = c("In the file", "In the analysis and scored",
                   if (an$ordered) "Left out: did not answer every item" else "Left out: answered no item"),
         n = c(n, k, n - k), percent = round(100 * n / n[1], 1),
         weighted_percent = round(100 * c(1, sum(w[an$keep]) / sum(w), sum(w[!an$keep]) / sum(w)), 1))
}


# Section 2 compares groups on the factors.
#______________________________________________________________________________

# The composition of the population on a recoded variable, from the full
#   design, with n (everyone at that level) and n_scored (those the group
#   means rest on).
population_shares <- function(rep_des, x, keep, variable) {
  rep_des$variables$.lvl = droplevels(x)
  lv = levels(rep_des$variables$.lvl)
  est = svymean(~.lvl, rep_des, na.rm = TRUE)
  tibble(variable = variable, level = lv, weighted = as.numeric(coef(est)), se = as.numeric(SE(est)),
         n = tabulate(match(x, lv), length(lv)), n_scored = tabulate(match(x[keep], lv), length(lv)))
}

# One comparison: what domain_estimates() returns, with three things settled
#   for the pages. x is the recoded variable over the whole file.
#   - Not stated is estimated and shown but not tested: nobody acts on it, and
#     testing it would weaken the tests that matter. With fewer than
#     RECODE_MIN_N interviews, or all of them in one sampling unit, it cannot
#     be estimated inside the model and is left out (not_stated_left_out).
#   - dom gains undetermined and shown, as quantities_shown() does for a model.
#   - marg is the composition of the population.
#   - centred_on_compared: some people are left out (a value excluded by the
#     analyst, or too few Not stated), so 0 is the average of those compared.
# tick(done, total, detail) moves a progress bar.
estimate_comparison <- function(m, an, scores, x, v, tick = NULL) {
  g = x[an$keep]
  ns = g %in% NOT_STATED
  thin = any(ns) && (sum(ns) < RECODE_MIN_N ||
    any(colSums(replicate_weights(an$rep_des, an$keep)[ns, , drop = FALSE]) <= 0))
  if (thin) g[ns] = NA
  out = domain_estimates(m, an$dat, an$w, droplevels(g), an$rep_des, an$keep, variable = v,
                         scores = select(scores, -row), answers = an$answers,
                         tick = if (!is.null(tick)) function(r, n) tick(r, n, paste("replicate", r, "of", n)))
  # An impossible solution with the groups in it, or one of several, can print a mean of zero with
  #   no interval at all: a loading has run off and the factor's regression on
  #   the groups has collapsed. Nothing estimated inside that model is a
  #   result, so its means carry no interval and its pairs are not tested.
  if (!isTRUE(out$latent$admissible)) {
    out$dom = mutate(out$dom, across(c(se, lo, hi), function(z)
      if_else(estimator == "Latent", NA_real_, z)))
    out$wald$V[] = NA_real_
  }
  out$wald = wald_without(out$wald, NOT_STATED)
  out$dom = mutate(out$dom,
    undetermined = !is.finite(se) | hi - lo >= MEAS_WIDE_GROUP,
    shown = if_else(undetermined, "not determined", paste0(signed2(est), " [", signed2(lo), ", ", signed2(hi), "]")))
  # A difference from a mean the data do not determine is not a finding, whatever its test says.
  open = filter(out$dom, estimator == "Latent", undetermined)
  open = paste(open$factor, open$level)
  out$pairs = mutate(pair_tests(out$wald), undetermined = paste(factor, a) %in% open | paste(factor, b) %in% open)
  out$marg = population_shares(an$rep_des, x, an$keep, v)
  out$not_stated_left_out = if (thin) sum(ns) else 0L
  out$centred_on_compared = anyNA(g)
  out$values_header = if (out$centred_on_compared) POSITION_HEADER_COMPARED else POSITION_HEADER
  out
}

# What 0 stands for on a comparison's scale.
zero_words <- function(res)
  if (isTRUE(res$centred_on_compared)) "average of the people compared" else "population average"

# Why nothing estimated inside the model with the groups in it is a result.
groups_model_words <- function(res) {
  if (isFALSE(res$latent$identified)) "the data cannot settle the model once these groups are in it"
  else "the model with these groups in it gave an impossible solution"
}

not_tested_words <- function(res) paste0("Not tested, because ", groups_model_words(res), ".")

# The latent means without one level. pair_tests() finds a mean by its position
#   (idx), so the estimates and their covariance lose the same rows as meta and
#   the positions are counted again. Dropping rows of meta alone pairs every
#   factor after the first with the wrong groups' names.
wald_without <- function(wald, lvl) {
  stay = !wald$meta$level %in% lvl
  wald$meta = mutate(wald$meta[stay, ], idx = row_number())
  wald$est = wald$est[stay]
  wald$V = wald$V[stay, stay, drop = FALSE]
  wald
}

# One table over every comparison added, for the report.
domain_rows <- function(state, what)
  if (length(state$domains)) list_rbind(compact(map(unname(state$domains), what)))

# The pairs of levels found to differ, in words.
resolved_pairs <- function(res, variable, labels, alpha = 0.05)
  if (!isTRUE(res$latent$admissible)) not_tested_words(res) else domain_separations(res$dom, variable, labels, est = "Latent", wald = res$wald, alpha = alpha)

# The pairs as a table: which group is higher, and whether the data tell them apart.
pair_rows <- function(res, labels) transmute(res$pairs,
  Factor = factor_label(factor, labels), `Group A` = a, `Group B` = b, Difference = delta,
  `p (adjusted)` = p_adj, Resolved = coalesce(p_adj < 0.05, FALSE) & !undetermined,
  Higher = case_when(!Resolved ~ "", delta > 0 ~ a, TRUE ~ b))

# The group means side by side, latent first. estimator_label is the design's
#   word for the weighted means (cfg_design_words()).
group_mean_rows <- function(res, labels, estimator_label = "Design-based") res$dom |>
  select(factor, level, n, estimator, shown) |>
  pivot_wider(names_from = estimator, values_from = shown) |>
  transmute(Factor = factor_label(factor, labels), Group = level, Interviews = format(n, big.mark = ","),
            Latent, !!estimator_label := `Design-based`, Unweighted)

# pair_rows() as printed. A difference that involves a mean the data do not
#   determine is not printed as a number, and neither is its test.
pair_table <- function(res, labels) {
  off = res$pairs$undetermined
  p = pair_rows(res, labels)
  mutate(p,
    Difference = if_else(off | !is.finite(Difference), "not determined", signed2(Difference)),
    `p (adjusted)` = if_else(off & !is.na(`p (adjusted)`), "not determined", p_words(`p (adjusted)`)), Resolved = case_when(is.na(res$pairs$p_adj) ~ "not tested", Resolved ~ "yes", TRUE ~ "no"))
}

p_words <- function(p) case_when(is.na(p) ~ "not tested", p < 0.001 ~ "below 0.001", TRUE ~ sprintf("%.3f", p))

# The mean answer on each factor's strongest item, in the questionnaire's units.
anchor_rows <- function(res, labels, dictionary = NULL) transmute(res$anchor,
  Factor = factor_label(factor, labels), `Strongest item` = item, Question = question_of(item, dictionary),
  Group = level,
  `Mean answer` = if_else(is.finite(lo) & is.finite(hi), sprintf("%.2f [%.2f, %.2f]", mean, lo, hi), "not determined"),
  `Runs with the factor` = if_else(loading < 0, "no, a higher answer means lower on it", "yes"))

# What to be told about one comparison, in sentences.
comparison_cautions <- function(res, labels) {
  L = res$latent
  und = filter(res$dom, estimator == "Latent", undetermined)
  c(if (nrow(und)) paste0("The data do not determine: ",
      paste(factor_label(und$factor, labels), "in", und$level, collapse = "; "), "."),
    res$note,
    if (!L$admissible) paste0(capital_first(groups_model_words(res)), ", so the group means estimated inside the model ",
                              "are not reported and no pair is tested."),
    if (isTRUE(res$centred_on_compared)) paste("Zero is the average of the people compared, not of the whole population,",
      "because some people are left out of this comparison."),
    if (L$failed > 0) paste0(L$failed, " of ", L$replicates, " refits gave no answer and were left out",
      if (isTRUE(L$warn_failed)) ", more than this tool is comfortable with: treat the intervals with caution." else "."),
    if (L$n_wild > 0) paste0("In ", L$n_wild, " of ", L$replicates,
      " refits the group means settled somewhere very different. The intervals include it."),
    if (res$not_stated_left_out > 0) paste0(n_verb(res$not_stated_left_out, "respondent in the analysis who gave no answer to this question is",
      "respondents in the analysis who gave no answer to this question are"), " too few to estimate as a group, and left out of the comparison."),
    if (NROW(res$merged)) paste0("Some answers were counted together for this comparison, for: ",
                                 paste(unique(res$merged$item), collapse = ", "), "."))
}


# Section 3 says it in words, for the writing requests, the chat and the report.
#______________________________________________________________________________

# The request for one comparison's reading, and the chat's facts for it.
domain_prompt <- function(state, v) {
  d = state$domains[[v]]
  labs = factor_labels(state)
  # Without a possible solution inside the model there are no latent means to
  #   read, so the reading rests on the weighted score means and says so.
  ok = isTRUE(d$latent$admissible)
  # The writing request never sees the number of a mean the data do not determine.
  d$dom = mutate(d$dom, across(c(est, lo, hi), function(z) if_else(undetermined, NA_real_, z)))
  p = as.character(prompt_domain_read(d$dom, filter(d$marg, level %in% d$dom$level), v, labels = labs,
                                      context = state$context, values_header = d$values_header,
                                      est = if (ok) "Latent" else "Design-based",
                                      wald = if (ok) d$wald, tested = ok, var_label = aux_label(state, v)))
  high = state$labels$High_end %||% character(0)
  add = c(if (any(nzchar(high))) c("WHAT A HIGH POSITION MEANS",
            paste0("  ", state$labels$Label, ": ", high)[nzchar(high)], ""),
          if (length(cau <- comparison_cautions(d, labs))) c("CAUTIONS", paste0("  ", cau), ""))
  if (!length(add)) return(p)
  estimator_words(sub("\nTASK\n", paste0("\n", gsub("\\", "\\\\", paste(add, collapse = "\n"), fixed = TRUE), "\nTASK\n"), p),
                  cfg_design_words(state))
}

# The evidence travels with the text, so an edit can be number-checked against
#   the same figures.
read_domain <- function(state, v) {
  prompt = domain_prompt(state, v)
  res = llm_write(prompt, c("finding", "caution"))
  res$evidence = paste(ai_reflexes_prompt(), prompt)
  c(res, list(drafted = res$finding, key = reading_key(state, v)))
}

# What a drafted text rests on: the request it is written from, as a hash. A text
#   whose request would now be a different one is out of date, whatever changed.
reading_key <- function(state, v) digest::digest(domain_prompt(state, v))
reading_outdated <- function(state, v) {
  r = state$domain_reads[[v]]
  !is.null(r$key) && !identical(r$key, reading_key(state, v))
}
# With the readings as first drafted: the analyst's own edit of a reading does not
#   throw away a summary they may have edited too.
summary_key <- function(state) digest::digest(as.character(prompt_report_summary(state, as_drafted = TRUE)))
summary_outdated <- function(state)
  !is.null(state$report_summary) && !identical(state$report_summary_for, summary_key(state))
# The summary (or what it does not answer) for a report, only while it is of these results.
current_prose <- function(state, slot) if (!summary_outdated(state)) state[[slot]]

# Drafted prose the analyst has not confirmed on the review step says so in
#   the report. key is "summary", "not_answered" or "<variable>|<field>".
prose <- function(state, key, text)
  if (isTRUE(state$prose_reviewed[[key]])) text else
    paste(text, "[Drafted by AI, not reviewed.]")

# A report is a document somebody publishes from, and "1 contribute little" or
#   "2 round(s)" is the kind of thing a reader notices before the finding.
n_verb <- function(n, singular, plural)
  paste0(n, " ", if (n == 1L) singular else plural)
n_interviews <- function(n) paste(n, if_else(n == 1L, "interview", "interviews"))

# How well the model describes the answers, in sentences.
fit_sentences <- function(m, measure, check) {
  f = check$fit
  num = function(x) if (is.finite(x)) sprintf("%.3f", x) else "not available"
  om = if (!is.null(measure)) filter(reliability_rows(measure), measure == "omega", score == "total")
  pairs = if (!is.null(measure)) sum(residual_rows(measure)$clear)
  c(if (isTRUE(f$df == 0)) "The model has as many unknowns as there are correlations, so its fit indices say nothing."
    else paste0("Fit indices: CFI ", num(f$cfi), ", RMSEA ", num(f$rmsea), ", SRMR ", num(f$srmr),
                ". ", design_misses(check$design_kind)$fit),
    if (NROW(om)) paste0("Reliability of a score summed over all the items: ", om$shown, " (0 to 1)."),
    if (!is.null(pairs)) paste0(n_verb(pairs, "pair of items is", "pairs of items are"),
      " more or less alike than the model says, by a test that uses ", design_misses(check$design_kind)$test, "."))
}

# Everything the analysis produced, as the report's writer reads it. The
#   writer's numbers are checked against this.
model_evidence <- function(state) {
  m = state$model
  dict = state$analysis$dictionary
  labs = factor_labels(state)
  dw = cfg_design_words(state)
  block = function(title, ...) c("", title, ...)
  L = loading_rows(m, state$measure, dict)
  one = function(f) {
    i = match(f, state$labels$factor)
    x = arrange(filter(L, factor == f), desc(abs(loading)))
    c(paste0("  ", labs[[f]], ". ", state$labels$Description[i]),
      if (nzchar(state$labels$High_end[i])) paste0("     High means: ", state$labels$High_end[i]),
      paste0("     ", x$item, ": ", x$shown))
  }
  ratio = design_width_ratio(domain_rows(state, "dom"))
  paste(c(
    "THE SURVEY DESIGN",
    sprintf("  Every interval is from a %s with %d replicates and %d design degrees of freedom.",
            dw$name, state$analysis$replicates, state$analysis$degf),
    if (is.finite(ratio)) sprintf(paste("  Across the group means of the scores, %s intervals are a median %.2f",
                                        "times as wide as unweighted ones."), dw$estimator, ratio),
    block("THE BATTERY (variable: question)", paste0("  ", dict$item, ": ", dict$question)),
    block("HOW MANY FACTORS THE ANSWERS SUGGEST", paste0("  ", search_sentences(state$search))),
    block("THE STRUCTURE, CHOSEN BY THE ANALYST", paste0("  ", spec_words(state$spec, labs)),
          paste0("  ", fit_sentences(m, state$measure, state$model_check)),
          if (NROW(state$specs_tried) > 1) paste0("  Structures fitted before settling on it: ", NROW(state$specs_tried) - 1L, ".")),
    block("THE FACTORS (names written or approved by the analyst; loadings with 95 percent intervals)",
          unlist(map(names(labs), one))),
    if (NROW(cr <- correlation_rows(state$measure))) block("CORRELATIONS",
      paste0("  ", factor_label(cr$a, labs), " with ", factor_label(cr$b, labs), ": ", cr$shown)),
    block("RELIABILITY", local({ r = reliability_rows(state$measure)
      paste0("  ", r$what, ", ", if_else(r$score == "total", "all items", factor_label(r$score, labs)), ": ", r$shown) })),
    # Counts as a writer writes them, with the comma: the number check reads 1,604 as 1 and 604.
    block("WHO IS IN THE ANALYSIS", paste0("  ", state$coverage$group, ": ", meas_n(state$coverage$n), " (", state$coverage$percent, "%)")),
    block("LIMITS THE REPORT ALREADY STATES", paste0("  - ", report_caveats(state)))),
    collapse = "\n")
}

# The parts of the report the adviser writes a brief on, for its first page.
REPORT_BRIEFS <- c(design = "The survey and its design", structure = "How many factors",
                   model = "The model", groups = "How groups compare")
# What the adviser's reply must carry: the summary, what it does not answer, and the briefs.
SUMMARY_FIELDS <- c("summary", "not_answered", paste0("brief_", names(REPORT_BRIEFS)))
# Six passages in one reply, and the model's thinking counts against the same ceiling: the
#   usual one cut two replies in three short.
SUMMARY_MAX_TOKENS <- 8000L

# as_drafted: with each reading as the model wrote it, before any edit (summary_key()).
#   With no comparison made, the summary is of the measurement alone. With comparisons made
#   and none read, there is nothing to draw on for them, and the page does not ask.
prompt_report_summary <- function(state, as_drafted = FALSE) {
  reads = imap_chr(state$domain_reads %||% list(), function(r, v)
    paste0(aux_label(state, v), ": ", (if (as_drafted) r$drafted) %||% r$finding))
  q = state$question %||% ""
  # With nothing to summarise, a model summarises whatever else it was handed.
  if (!length(reads) && length(state$domains))
    return(str_glue(
      "No comparison has been read yet, so there are no findings to summarise.\n\n",
      "Return only this JSON, no prose and no markdown fences:\n",
      '{{"summary": "No comparison has been written up yet, so there is ',
      'nothing to summarise. Read the comparisons, then rebuild the report.", "not_answered": "", ',
      '"brief_design": "", "brief_structure": "", "brief_model": "", "brief_groups": ""}}'))
  found = if (length(reads)) paste(reads, collapse = "\n") else "No groups were compared in this analysis."
  str_glue(
    "ANALYST CONTEXT\n{state$context %||% ''}\n\n",
    "{if (nzchar(q)) paste0('RESEARCH QUESTION\\n  ', q, '\\n\\n') else ''}",
    "{model_evidence(state)}\n\n",
    "FINDINGS ALREADY WRITTEN FOR EACH COMPARISON\n{found}\n\n",
    "TASK\nWrite three things for an analyst who will use this to write for policymakers.\n\n",
    "First, a summary of at most 150 words: what was measured, how well the questions measure it,",
    " and which findings are worth their attention. ",
    "{if (nzchar(q)) 'Lead with whatever bears on the research question. ' else ''}",
    "\n\nSecond, at most three sentences on what this analysis structurally cannot answer",
    "{if (nzchar(q)) ' -- in particular, which parts of the research question the data do not speak to' else ''}",
    ". Name a comparison across time or place the data do not contain, a causal claim, or a quantity",
    " no model here estimates. Do not name anything that could be computed from the figures above, and",
    " do not give a general caution.\n\n",
    "Third, four briefs for the first page of the report, each one or two plain sentences of at most 40 words,",
    " saying what a reader most needs from that part: brief_design on the survey, its design and who is in the",
    " analysis; brief_structure on how many factors the answers suggest; brief_model on the structure chosen,",
    " its fit and its reliability; brief_groups on how the groups compare",
    "{if (length(reads)) '' else ', which here says only that no groups were compared'}",
    ". A brief does not repeat the summary word for word.\n\n",
    "Draw only on what is above. Do not add a finding that is not in the list, do not use causal",
    " language, do not give a value for anything marked not determined, and do not describe anything",
    " as significant. Do not give a reason for a choice the analyst made, and do not say what the survey",
    " file does or does not hold beyond the questions listed above.\n\n",
    "Return only valid JSON, no prose and no markdown fences:\n",
    '{{"summary": "...", "not_answered": "...", "brief_design": "...", "brief_structure": "...", ',
    '"brief_model": "...", "brief_groups": "..."}}')
}

# How much the design changed the width of an interval, measured on this run.
#   The two rows compared use the same scores, so the design (weights,
#   clustering, strata and the critical value) is the only difference. It is a
#   ratio of widths and not a design effect.
design_width_ratio <- function(dom) {
  if (is.null(dom) || !nrow(dom)) return(NA_real_)
  w = function(e) dom |> filter(estimator == e) |> transmute(variable, factor, level, w = hi - lo)
  j = inner_join(w("Unweighted"), w("Design-based"), by = c("variable", "factor", "level"))
  r = j$w.y / j$w.x
  r = r[is.finite(r) & r > 0]
  if (!length(r)) NA_real_ else stats::median(r)
}

# The limits, from what happened in this run: one that does not apply is absent.
report_caveats <- function(state) {
  dw = cfg_design_words(state)
  n_round = iteration_count(state)
  n_tried = NROW(state$specs_tried)
  c(if (nzchar(dw$caveat)) dw$caveat,
    if (n_round > 0) paste0("Items were removed from the battery ", n_verb(n_round, "time", "times"),
      " after seeing results, so the fit and reliability reported are optimistic."),
    if (n_tried > 1) paste0(n_tried, " structures were fitted to these answers before this one was accepted. ",
      "A structure chosen on the data it is then judged by looks better than it would on new data."),
    if (state$model_check$ok) model_cautions(state$model, state$measure, state$model_check, state$analysis$merged,
                                              factor_labels(state)),
    unlist(imap(state$domains %||% list(), function(d, v)
      if (length(x <- comparison_cautions(d, factor_labels(state)))) paste0(aux_label(state, v), ": ", paste(x, collapse = " ")))),
    if (isFALSE(state$labels_edited)) paste("Every drafted name was accepted without editing. Nothing computed",
      "depends on the names, but they are drafts."),
    if (isTRUE(state$cfg$ordered)) paste("Only respondents who answered every item are in the analysis. If those who",
      "skipped a question differ, the results describe the population less well."),
    paste0("The fit indices say how the model fits overall. ", design_misses(state$cfg$design_kind)$fit,
           " The leftover correlations between items are tested with ", design_misses(state$cfg$design_kind)$test,
           ", and are the better guide to where the model misses."),
    paste("Where two groups are not reported as differing, the data do not tell them apart. That is not the same as",
          "saying they are alike."),
    paste("Comparing groups assumes each question works the same way in all of them. That was not tested. If an item",
          "means something different to one group, a difference reported here may be about the question rather than",
          "about what it measures."))
}


# Section 4: pieces the report uses that hold no result of their own.
#______________________________________________________________________________

# The questions behind the codes. Answers are those fitted, merged ones together.
#   When the analyst has renamed variables for the report, the name is beside its code.
dictionary_table <- function(state) {
  nm = report_names(state)
  d = transmute(
    state$analysis$dictionary %||% state$item_frame$dictionary,
    Code = variable, `Name in this report` = coalesce(unname(nm[variable]), variable), Question = question,
    Answers = map_chr(responses, function(r) paste(seq_along(r), r, sep = " = ", collapse = "; ")))
  if (length(nm)) d else select(d, -`Name in this report`)
}

# ---- the analyst's names for variables, in the report ------------------------------
# The file's variable names stay what the tool works with and shows on screen. The
#   report can call them something a reader will know: state$item_names, a named
#   vector from the file's name to the report's, set beside the Download button.

ITEM_NAME_MAX <- 40L

# The names in use: those of the items now in the battery that differ from the file's.
report_names <- function(state) {
  nm = unlist(isolate(state$item_names))
  items = isolate(state$cfg$items) %||% character(0)
  nm = nm[names(nm) %in% items]
  nm[nzchar(nm) & nm != names(nm)]
}

# What is wrong with a set of names (the file's name to the report's, one for every
#   item), or NULL. An empty name means the file's own.
check_item_names <- function(value, items) {
  v = trimws(as.character(unlist(value)))
  final = if_else(nzchar(v), v, names(value))
  if (!setequal(names(value), items)) return("Give a name for each item in the battery, and no other.")
  if (any(nchar(final) > ITEM_NAME_MAX)) return(paste0("Keep each name to ", ITEM_NAME_MAX, " characters or fewer."))
  if (any(str_detect(final, "[<>&\"\r\n]"))) return("A name cannot contain <, >, & or a quotation mark.")
  if (anyDuplicated(tolower(final))) return("No two variables can have the same name, and a new name cannot be the name another variable keeps.")
  NULL
}

# Each of the file's names, wherever it stands as a word of its own, becomes the
#   report's. One pass, so two names can be swapped.
rename_text <- function(x, nm) {
  if (!length(nm) || !length(x)) return(x)
  codes = names(nm)[order(-nchar(names(nm)))]
  pattern = paste0("(?<![\\p{L}\\p{N}_.])(", paste(str_replace_all(codes, "([^\\p{L}\\p{N}_])", "\\\\\\1"), collapse = "|"),
                   ")(?![\\p{L}\\p{N}_])")
  out = str_replace_all(x, pattern, function(m) unname(nm[m]))
  attributes(out) = attributes(x)
  out
}

# The same in a piece of the report: in its words only, never inside a tag, a figure,
#   a script or a style.
rename_html <- function(body, nm) {
  if (!length(nm)) return(body)
  html = as.character(tagList(body))
  parts = str_extract_all(html, "(?s)<(script|style)\\b.*?</\\1>|<[^>]*>|[^<]+")[[1]]
  words = !startsWith(parts, "<")
  parts[words] = rename_text(parts[words], nm)
  HTML(paste(parts, collapse = ""))
}

# And in the tables the report lets a reader save: every column of text, and a factor's levels.
rename_tables <- function(tables, nm) {
  if (!length(nm)) return(tables)
  map(tables, function(d) mutate(as_tibble(d), across(where(is.character), function(x) rename_text(x, nm)),
                                 across(where(is.factor), function(x) fct_relabel_plain(x, nm))))
}
fct_relabel_plain <- function(x, nm) { levels(x) = rename_text(levels(x), nm); x }

# The rows a figure is drawn from, with the report's names. A renamed item drops its
#   question from the diagram, where the name now says what it is.
rename_rows <- function(rows, nm) {
  if (!length(nm)) return(rows)
  mutate(rows, question = if ("question" %in% names(rows)) if_else(item %in% names(nm), "", question),
         item = coalesce(unname(nm[item]), item))
}

# A comparison's recode as the report prints it: each new group with the values it
#   took, then the excluded values and Not stated, with their interviews.
recode_table <- function(e) {
  m = e$map[!is.na(e$map)]
  ns = sum(e$marg$n[e$marg$level == NOT_STATED])
  # The comparison rests on the people in the analysis, fewer than in the file.
  ns_in = sum(e$marg$n_scored[e$marg$level == NOT_STATED])
  dplyr::bind_rows(
    tibble::tibble(Group = unique(m), `Values in the file` = purrr::map_chr(unique(m), function(g) {
      v = names(m)[m == g]   # in code order, so a cut's group is first to last
      if (isTRUE(e$cut)) paste(unique(v[c(1, length(v))]), collapse = " to ") else paste(v, collapse = "; ")
    })),
    if (NROW(e$excluded)) tibble::tibble(Group = "Excluded from this comparison",
      `Values in the file` = paste0(e$excluded$value, " (", n_interviews(e$excluded$n), ")", collapse = "; ")),
    if (ns > 0) tibble::tibble(Group = NOT_STATED, `Values in the file` = paste0(
      "Don't know, refused and no answer (", n_interviews(ns), " in the file, ", ns_in, " of them in the analysis; ", if (isTRUE(e$not_stated_left_out > 0)) "too few to estimate" else "shown, not tested", ")")))
}

marginal_table <- function(marg, variable) {
  marg |>
    dplyr::filter(variable == !!variable) |>
    dplyr::transmute(Level = level,
                     Respondents = format(n, big.mark = ","),
                     `Share of population` = sprintf("%.1f%%", 100 * weighted))
}

# ggsave() draws with ragg when it is installed and otherwise with
#   grDevices::png(), whose type defaults to options("bitmapType"), set to
#   cairo in app.R. Neither needs X11. Passing type = "cairo" here as well was
#   ignored by ragg with a warning on every figure. The PNG is only a carrier
#   for the data URI, so it is removed once read.
plot_data_uri <- function(g, width, height, res = 150, bg = "white") {
  f = tempfile(fileext = ".png")
  on.exit(unlink(f), add = TRUE)
  ggplot2::ggsave(f, g, width = width, height = height, dpi = res, bg = bg,
                  device = "png")
  paste0("data:image/png;base64,", base64enc::base64encode(f))
}


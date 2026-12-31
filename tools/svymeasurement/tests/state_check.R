# state_check.R: the fields, the interview's steps and the computing, driven the
#   way the page drives them, with no page and no model call.
# Run from inside svymeasurement/:
#   Rscript --no-init-file tests/state_check.R
# Each stage's fields are set as proposals, shown and approved through the
#   shared field engine (field_approve()), and the stage's step is then run by
#   meas_approved(), as R/chat.R does. The language model is replaced by canned
#   replies; a request that reached the real one would stop the test.
# The demonstration survey, six items. A few minutes.

suppressMessages(source("app.R"))
began <- Sys.time()
section <- function(txt) cat(sprintf("\n[%4.0f s] %s\n", as.numeric(difftime(Sys.time(), began, units = "secs")), txt))
took <- function(expr) as.numeric(system.time(expr)["elapsed"])
MEAS_FIXED$n_pa <- 20L

# ---- the language model, replaced ---------------------------------------------
asked <- character(0)
llm_api_key <- function() "not a key"
llm_complete <- function(...) stop("A live call was attempted.")
meas_llm_complete <- function(model, system_prompt, user, ...) {
  asked <<- c(asked, user)
  factor = str_match(user, "\nFACTOR ([A-Za-z0-9_]+), items")[, 2]
  reply = if (str_detect(user, "DRAFT LABELS FOR THE FACTORS"))
    '[{"factor": "support", "label": "Support for the system"}, {"factor": "trust", "label": "Institutional trust"}]'
  else if (str_detect(user, "DIFFERENCES THE ANALYSIS RESOLVED"))
    '{"finding": "The groups are close.", "caution": "The design changed little."}'
  else paste0('```json\n{"label": "Trust in ', if (factor == "trust") "politics" else "the politics",
              '", "description": "What the items share.", "high_end": "More of it"}\n```')
  structure(reply, provider = "stub", finish = "end_turn")
}

# ---- driving the fields ---------------------------------------------------------
with_state <- function(f) shiny::isolate(f())
put <- function(state, ...) iwalk(list(...), function(v, id) {
  p = field_set(state, APP_FIELDS, id, v, by = "analyst")
  if (length(p)) stop(id, ": ", paste(p, collapse = " "), call. = FALSE)
})
refusal <- function(state, id, v, by = "analyst") paste(field_set(state, APP_FIELDS, id, v, by = by), collapse = " ")
approve <- function(state, stage, quiet = FALSE) {
  rows = approval_rows(APP_FIELDS, state, stage, meas_summary)
  approval_shown(state, stage, rows)
  p = field_approve(state, APP_FIELDS, stage, meas_summary)
  if (length(p)) stop("Approve of ", stage, " was refused: ", paste(p, collapse = " "), call. = FALSE)
  line = meas_approved(stage, state)
  approval_keep(state, APP_FIELDS, stage)
  if (!quiet) cat(paste0("  ", stage, " | ", rows$label, ": ", str_trunc(rows$value, 300)), paste0("  -> ", line), sep = "\n")
  line
}
new_run <- function() { state = new_state(); .wise$work_dir <- NULL; state }

demo <- fs::path_file(demo_survey_path())
items <- c("b3", "b4", "b6", "b13", "b21", "b31")
documented <- list(kind = "documented", quota = "no", id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
weight_only <- list(kind = "groups", quota = "no", id = "idnum", weight = "wt")
setup <- function(state, design) {
  put(state, data = demo, survey = "AmericasBarometer 2023", population = "Adults in Ecuador",
      topic = "Trust in institutions", question = "Who trusts institutions?", design = design)
  approve(state, "design")
  codes = detect_na_codes(meas_raw(state), items)$code
  put(state, battery = list(items = items, na_codes = codes, complete = "yes"), k_range = list(from = "1", to = "4"))
  approve(state, "survey")
}
correlated <- list(.type = "correlated", support = c("b3", "b4", "b6"), trust = c("b13", "b21", "b31"))
# b31 on the general factor alone: with every item on one of two factors of three, no data
#   could settle a bifactor model.
bifactor <- list(.type = "bifactor", .general = "g", support = c("b3", "b4", "b6"), trust = c("b13", "b21"))
unsettled <- modifyList(bifactor, list(trust = c("b13", "b21", "b31")))
# A split that puts one thing on two factors: their correlation passes one.
impossible <- list(.type = "correlated", s = c("b3", "b13", "b4"), t = c("b6", "b21", "b31"))

section("The structure as a field value")
spec0 <- list(type = "bifactor", factors = list(a = items[1:3], b = items[4:6]), general = "g", free = c("b3 ~~ b13", "a =~ b21"))
moved <- list(.type = "correlated", support = c("b3", "b4"), trust = c("b6", "b13", "b21", "b31"))
stopifnot(
  "a specification survives the round trip" = identical(spec_parts(spec_value(spec0))$spec[names(spec0)], spec0),
  "items written as text are read" = identical(
    spec_parts(list(.type = "one", f = "b3, b4 b6"))$spec$factors$f, c("b3", "b4", "b6")),
  "nesting is refused" = length(spec_parts(list(.type = "one", factors = list(a = items[1:3], b = items[4:6])))$problems) == 1,
  "moving an item to the next factor is a different value" = format_value(correlated) != format_value(moved),
  "six items hold three factors at most" = max_explorable(6) == 3 && identical(explorable_range(1:4, 6), 1:3))

section("Sampling units numbered within strata")
local({
  d = tibble(id = 1:2000, strata = rep(1:50, each = 40), psu = rep(rep(1:2, each = 20), 50), wt = runif(2000, .5, 1.5))
  fr = build_design_frame(d, c(id = "id", strata = "strata", psu = "psu", weight = "wt"))
  chk = design_checks(fr)
  val = function(k) chk$value[chk$check == k]
  st = list(cfg = list(design_kind = "documented"), design_dat = fr)
  stopifnot("50 strata of units coded 1 and 2 are 100 units" = n_psus(fr) == 100L && val("PSUs") == "100",
            "of 20 interviews each" = all(psu_load(fr) == 20) && val("Mean PSU size") == "20",
            "as many as the replicates" = ncol(weights(build_rep_design(fr, list(strata = "strata", psu = "psu", weight = "wt"))$rep_des,
                                                       "analysis")) == 100L,
            "in the words of the page and the report" = str_detect(cfg_design_words(st)$drawn, "from 100 sampling units"))
})

section("Documented design: design, battery, search")
state <- with_state(new_run)
t_search <- took(with_state(function() setup(state, documented)))
with_state(function() stopifnot(
  "the first six items are ordinal by recommendation" = state$scale == "ordinal" && state$cfg$ordered,
  "the counts are cut to what six items support" = identical(state$cfg$k_range, 1:3),
  "one row per respondent in use" = nrow(state$analysis$dat) == sum(state$analysis$keep) &&
    length(state$analysis$keep) == nrow(state$raw),
  "the design keeps its degrees of freedom" = state$analysis$degf == 81L && state$analysis$replicates == 84L,
  "the search is current" = search_current(state),
  "the answers are the questionnaire's codes" = all(unlist(state$analysis$answers) %in% 1:7)))
cat(with_state(function() tool_facts(state)) |> str_trunc(3500), "\n")

section("Structures that are refused before anything is fitted")
with_state(function() {
  r = c(missing_item = refusal(state, "model", modifyList(correlated, list(trust = c("b13", "b21")))),
        stranger = refusal(state, "model", modifyList(correlated, list(trust = c("b13", "b21", "b31", "q2")))),
        syntax = refusal(state, "model", c(correlated, list(.free = "b3 ~ b13"))),
        code = refusal(state, "model", list(.type = "one", "f; stop()" = items)),
        no_type = refusal(state, "model", correlated[-1], by = "chat"),
        nested = refusal(state, "model", list(.type = "correlated", factors = correlated[-1])),
        unsettled = refusal(state, "model", unsettled),
        few = refusal(state, "model", modifyList(correlated, list(.type = "second_order", .general = "g"))))
  print(r)
  stopifnot("every bad structure is refused in words" = all(nzchar(r)),
            "and nothing was set" = is.null(field_slot(state, "model")$value), "or fitted" = is.null(state$model))
})

section("Correlated factors: fit, intervals, accept")
t_model <- took(with_state(function() { put(state, model = correlated); approve(state, "model") }))
with_state(function() {
  L = loading_rows(state$model, state$measure, state$analysis$dictionary)
  print(as.data.frame(select(L, factor, item, role, shown, undetermined)))
  cat(model_facts(state), sep = "\n")
  stopifnot(
    "every loading has an interval" = all(is.finite(L$lo) & is.finite(L$hi)) && nrow(L) == 6,
    "all replicates are used" = state$measure$replicates == 84 && state$measure$failed == 0,
    "the model may be accepted" = isTRUE(state$model_check$ok),
    "one structure tried" = nrow(state$specs_tried) == 1,
    "no standard error in what the chat reads" = !str_detect(tool_facts(state), "se_model|std[.]? ?err|standard error"))
  put(state, keep_items = items)
  approve(state, "items")
  stopifnot(isTRUE(state$model_accepted))
})

section("Names: drafted by the stub, one edited")
with_state(function() {
  draft = draft_names(state)
  print(as.data.frame(draft))
  stopifnot("one call per factor and one to tell them apart" = length(asked) == 3,
            "no loading's interval or error is sent" = !any(str_detect(asked, "standard error|\\[0[.]")),
            "the collision was settled" = !labels_collide(draft$Label),
            "a saved file is read back only for its own model" = {
              write_labels(draft, state$model_key)
              identical(read_labels(state$model_key, draft$factor)$High_end, draft$High_end) &&
                is.null(read_labels("another", draft$factor))
            })
  state$names_draft <- list(labels = draft, source = "drafted")
  v = names_value(draft)
  v$trust[3] = "More trust"
  stopifnot("a missing factor is refused" = nzchar(refusal(state, "names", v[1])),
            "two names the same are refused" = nzchar(refusal(state, "names", list(support = "A", trust = "a"))))
  put(state, names = v, classification = "UNCLASSIFIED")
  approve(state, "groups")
  stopifnot("the high end is kept" = state$labels$High_end[state$labels$factor == "trust"] == "More trust",
            "the edit is on record" = isTRUE(state$labels_edited),
            "everyone in the analysis is scored" = nrow(state$scored) == sum(state$analysis$keep) && !anyNA(state$scored),
            "coverage adds up" = state$coverage$n[1] == sum(state$coverage$n[-1]))
  print(as.data.frame(state$coverage))
})

section("One comparison")
t_compare <- took(with_state(function() {
  put(state, domain = "q1tc_r", hypothesis = "Women trust less.")
  apply_fields(state)
  vals = filter(state$domain_draft$values, !nonresponse)
  print(as.data.frame(state$domain_draft$values))
  # The chat reads the values whatever card was clicked last, or it cannot set the recode.
  stopifnot("the values being recoded reach the chat from any card" = all(map_lgl(c("names", "model", "groups"), function(card) {
    state$open_card <- card
    str_detect(tool_facts(state), fixed("ITS VALUES (interviews in the file)"))
  })))
  map_to = set_names(as.list(vals$value), vals$value)
  map_to[vals$n < RECODE_MIN_N] = MEAS_EXCLUDED
  stopifnot("one group is no comparison" = nzchar(refusal(state, "recode",
    set_names(as.list(c(vals$value[1], rep(MEAS_EXCLUDED, nrow(vals) - 1))), vals$value))))
  put(state, recode = map_to)
  approve(state, "groups")
}))
with_state(function() {
  d = state$domains$q1tc_r
  labs = factor_labels(state)
  print(as.data.frame(select(d$dom, factor, level, estimator, shown, undetermined, n)))
  print(as.data.frame(pair_rows(d, labs)))
  print(as.data.frame(d$marg)); print(as.data.frame(d$anchor)); print(as.data.frame(recode_table(d)))
  read = read_domain(state, "q1tc_r")
  has_left = any(d$excluded$n > 0) || d$not_stated_left_out > 0
  stopifnot("zero is said to be the average of those compared when some are left out" =
              identical(d$centred_on_compared, has_left) && str_detect(d$values_header, "people compared") == has_left &&
              str_detect(domain_prompt(state, "q1tc_r"), "Zero is the mean of the people compared") == has_left)
  state$domain_reads <- list(q1tc_r = read)
  state$open_card <- "groups"; state$open_domain <- "q1tc_r"
  facts = tool_facts(state)
  cat(sub("\nVARIABLES GROUPS CAN.*", "", facts), "\n\n")
  # Asked from another card, with no comparison open, the chat still reads the last one's figures.
  state$open_card <- "model"; state$open_domain <- character(0)
  stopifnot("a comparison's figures reach the chat from any card" =
              str_detect(tool_facts(state), fixed("those of the one added last")) && str_detect(tool_facts(state), fixed("Women trust less.")))
  state$open_card <- "groups"; state$open_domain <- "q1tc_r"
  ev = model_evidence(state)
  cat(ev, "\n")
  stopifnot("three estimators for each factor and group" = nrow(d$dom) == 3 * 2 * 2,
            "Not stated is never tested" = !NOT_STATED %in% c(d$pairs$a, d$pairs$b),
            "the fields are emptied for the next one" = is.null(field_value(state, "domain")),
            "the facts carry the names and the high end" = str_detect(facts, "Support for the system") && str_detect(facts, "More trust"),
            "the summary request has its evidence" = str_detect(prompt_report_summary(state), "The groups are close"),
            "design ratio is a number" = is.finite(design_width_ratio(d$dom)))
})

section("A written summary goes when what it describes changes")
with_state(function() {
  e = state$domains$q1tc_r
  write_summary = function() {
    state$domain_reads <- list(q1tc_r = read_domain(state, "q1tc_r"))
    state$report_summary <- "A summary."; state$report_not_answered <- "A limit."; state$report_evidence <- "Figures."
    state$report_briefs <- list(model = "A brief.")
    state$report_summary_for <- summary_key(state)
    state$prose_reviewed <- list(summary = TRUE, not_answered = TRUE, brief_model = TRUE, `q1tc_r|finding` = TRUE)
  }
  gone = function() is.null(state$report_summary) && is.null(state$report_not_answered) && is.null(state$report_evidence) &&
    is.null(state$prose_reviewed$summary) && is.null(state$prose_reviewed$not_answered) &&
    is.null(state$report_briefs) && is.null(state$prose_reviewed$brief_model)
  write_summary()
  stopifnot("a summary of these results is current" = !summary_outdated(state) && current_prose(state, "report_summary") == "A summary.",
            "its briefs are current with it, and are in the review" = identical(current_prose(state, "report_briefs"), list(model = "A brief.")) &&
              "brief_model" %in% map_chr(prose_items(state), "key"),
            "the request asks for a brief on each part" = all(str_detect(prompt_report_summary(state), paste0("brief_", names(REPORT_BRIEFS)))))
  reads = state$domain_reads
  reads$q1tc_r$finding = "The groups are close, in other words."
  state$domain_reads <- reads
  put_domains(state, state$domains)
  stopifnot("the analyst's edit of a reading does not throw it away" = !summary_outdated(state) && !gone())
  was = state$context
  state$context <- "Another survey."
  stopifnot("other survey details make it out of date, and the reading too" = summary_outdated(state) && reading_outdated(state, "q1tc_r") &&
              is.null(current_prose(state, "report_summary")))
  state$context <- was
  # The same variable with another recode: same name, other numbers.
  other = e
  other$dom$est = other$dom$est / 2
  put_domains(state, list(q1tc_r = other))
  stopifnot("the same variable compared again empties the summary, the reading and their marks" =
              gone() && !length(state$domain_reads) && is.null(state$prose_reviewed[["q1tc_r|finding"]]))
  put_domains(state, list(q1tc_r = e)); write_summary()
  put_domains(state, list())
  stopifnot("removing every comparison leaves no summary" = gone() && is.null(state$domains) && !length(state$domain_reads))
  put_domains(state, list(q1tc_r = e)); write_summary()
  v = names_value(state$labels); v$trust[1] = "Confidence in institutions"
  put(state, names = v); apply_fields(state)
  stopifnot("so does a renaming, which keeps the comparison and its reading, marked out of date" =
              gone() && !is.null(state$domains) && reading_outdated(state, "q1tc_r"))
  write_summary()
})

section("A comparison in which Not stated is a group of its own")
# Drawn here, because this file has no demographic with enough nonresponse.
ns_run <- with_state(function() {
  x = as.character(haven::as_factor(state$raw$q1tc_r))
  g = factor(if_else(seq_along(x) %% 9 == 0, NOT_STATED, if_else(seq_along(x) %% 2 == 0, "Even", "Odd")), c("Even", "Odd", NOT_STATED))
  thin = replace(g, which(g == NOT_STATED)[-(1:20)], "Odd")
  one = list(type = "one", factors = list(f = items[4:6]))
  an = state$analysis
  m = fit_cfa(an$dat, an$w, one, items[4:6])
  few = function(x) estimate_comparison(m, an, bind_cols(row = which(an$keep), score_factors(m)), x, "g")
  list(full = few(g), thin = few(thin))
})
print(as.data.frame(filter(ns_run$full$dom, estimator == "Latent") |> select(level, shown, n)))
stopifnot("shown but not tested" = NOT_STATED %in% ns_run$full$dom$level && nrow(ns_run$full$pairs) == 1,
          "too few are left out and counted" = !NOT_STATED %in% ns_run$thin$dom$level && ns_run$thin$not_stated_left_out > 0,
          "zero is then the average of those compared, and is said to be" = ns_run$thin$centred_on_compared &&
            identical(ns_run$thin$values_header, POSITION_HEADER_COMPARED) && !ns_run$full$centred_on_compared &&
            any(str_detect(comparison_cautions(ns_run$thin, NULL), "average of the people compared")),
          "the caution says so" = any(str_detect(comparison_cautions(ns_run$thin, NULL), "too few to estimate")))

section("What a comparison may not claim")
with_state(function() {
  keep_domains = state$domains
  state$domains <- NULL
  # A pair whose test clears, on a mean the data do not determine.
  e = ns_run$full
  e$pairs = mutate(e$pairs, delta = 0.5, p_adj = 0.001, undetermined = TRUE)
  e$dom = mutate(e$dom, undetermined = undetermined | (estimator == "Latent" & level == "Even"))
  e$wald$est = c(1, 0); e$wald$V = diag(1e-4, 2)
  open = e
  open$pairs$undetermined = FALSE; open$dom$undetermined = FALSE
  said = function(z) domain_separations(z$dom, "g", NULL, wald = z$wald)
  stopifnot("the test would clear" = str_detect(said(open), "Even differs from Odd") && pair_rows(open, NULL)$Resolved,
            "a pair with a mean not determined is not resolved" = !pair_rows(e, NULL)$Resolved && pair_table(e, NULL)$Resolved == "no" &&
              pair_table(e, NULL)$`p (adjusted)` == "not determined",
            "and is not named in the request" = str_detect(said(e), "None: no pair"))
  # The model with the groups in it cannot be settled: nothing inside it is reported or tested.
  ratio = identification_ratio
  identification_ratio <<- function(fit) 0
  an = state$analysis
  m1 = suppressWarnings(fit_cfa(an$dat, an$w, list(type = "one", factors = list(f = items[4:6])), items[4:6]))
  far = as.character(haven::as_factor(state$raw$q1tc_r))
  x = factor(if_else(seq_along(far) %% 9 == 0, NOT_STATED, if_else(state$raw$b13 %in% 1:3, "Low", "High")), c("Low", "High", NOT_STATED))
  bad = estimate_comparison(m1, an, bind_cols(row = which(an$keep), score_factors(m1)), x, "g")
  identification_ratio <<- ratio
  latent = filter(bad$dom, estimator == "Latent")
  stopifnot("not settled with the groups in it is treated as impossible" = !bad$latent$admissible && isFALSE(bad$latent$identified) &&
              all(latent$undetermined) && all(is.na(bad$pairs$p_adj)),
            "in its own words" = any(str_detect(comparison_cautions(bad, NULL), "cannot settle the model once these groups are in it")))
  state$domains <- list(g = bad)
  p = domain_prompt(state, "g")
  found = str_match(p, "(?s)DIFFERENCES THE ANALYSIS RESOLVED\n(.*?)\n\n")[, 2]
  cat(found, "\n")
  stopifnot("the score intervals do miss each other" = str_detect(domain_separations(bad$dom, "g", NULL, est = "Design-based"), "differs from"),
            "and the request still says none was tested" = str_detect(found, "None tested") && !str_detect(p, "differs from"),
            "as its cautions do" = str_detect(p, "no pair is tested"))
  state$domains <- keep_domains
})

section("An impossible model is shown and cannot be accepted")
with_state(function() {
  put(state, model = impossible)
  stopifnot("a proposal takes the old model out of use" = is.null(field_value(state, "model")))
  line = approve(state, "model")
  stopifnot("it is there, flagged" = !is.null(state$model) && !state$model_check$ok && is.null(state$measure),
            "what followed from the old model is gone" = is.null(state$labels) && is.null(state$scored) && is.null(state$domains) &&
              !length(state$domain_reads) && is.null(state$names_draft) && is.null(state$report_summary),
            "the line says so" = str_detect(line, "cannot be accepted"),
            "loadings show without intervals" = all(str_detect(loading_rows(state$model)$shown, "no interval")))
  why = refusal(state, "keep_items", items)
  cat("  keep every item:", why, "\n")
  stopifnot("keeping it is refused" = str_detect(why, "cannot be accepted"), "not accepted" = is.null(state$model_accepted),
            "the items can still be ranked, so one can be removed" = nrow(item_rows(state$model, NULL)) == 6,
            "and the chat's facts can still be written" = str_detect(tool_facts(state), "CAN IT BE ACCEPTED: no"))
})

section("Bifactor: fit, intervals, what is not determined")
t_bi <- took(with_state(function() { put(state, model = bifactor); approve(state, "model") }))
with_state(function() {
  print(as.data.frame(select(loading_rows(state$model, state$measure), factor, item, role, shown)))
  print(as.data.frame(select(reliability_rows(state$measure), what, score, shown, undetermined)))
  # The same model with intervals that cover everything, as a wild replicate gives.
  wild = state$measure
  hit = wild$quantities$kind == "loading" & wild$quantities$a == "trust"
  wild$quantities$lo[hit] = -1; wild$quantities$hi[hit] = 1; wild$n_wild = 3L
  shown = loading_rows(state$model, wild)
  cat(model_cautions(state$model, wild, state$model_check), sep = "\n")
  stopifnot("the general and both specific factors" = setequal(unique(loading_rows(state$model)$factor), c("g", "support", "trust")),
            "three structures on record" = nrow(state$specs_tried) == 3,
            "a loading the data do not settle is not printed" = all(shown$shown[shown$factor == "trust"] == "not determined"),
            "and the cautions name it" = any(str_detect(model_cautions(state$model, wild, state$model_check), "do not determine: .*b13 on trust")))
  put(state, model = correlated)
  cat("  going back to the first structure:", took(approve(state, "model", quiet = TRUE)), "seconds (kept from before)\n")
  stopifnot(nrow(state$specs_tried) == 3)
})

section("Dropping an item, once")
with_state(function() {
  stopifnot("a reason is needed" = str_detect(refusal(state, "keep_items", setdiff(items, "b3")), "reason"))
  put(state, drop_reason = "Asks about rights, not support.")
  put(state, keep_items = setdiff(items, "b3"))
  approve(state, "items")
  stopifnot("the fit, the search and the acceptance are gone" =
              all(map_lgl(c("model", "measure", "spec", "search", "model_accepted"), function(s) is.null(state[[s]]))),
            "the battery lost the item" = !"b3" %in% field_value(state, "battery")$items && !"b3" %in% state$cfg$items,
            "the round is on record" = nrow(state$item_drops) == 1 && iteration_count(state) == 1L,
            "the old structure no longer passes" = nzchar(refusal(state, "model", correlated)))
  approve(state, "survey")
  put(state, model = list(.type = "correlated", support = c("b4", "b6"), trust = c("b13", "b21", "b31")))
  approve(state, "model")
  stopifnot("the second round is refused" = str_detect(refusal(state, "keep_items", c("b4", "b13", "b21", "b31")), "one round"))
  # Another file, for the function that owns the count: the log keeps the old round, the count does not.
  apply_keep(state, NULL)
  stopifnot("the round stays used with the same file" = iteration_count(state) == 1L)
  data_was = state$fields$data
  state$fields$data$value <- "another_file.sav"
  apply_keep(state, NULL)
  state$fields$data <- data_was
  log_was = read_decisions("iterations")
  stopifnot("the log still has the round" = str_detect(log_was, "Round 1"), "a new file starts with none used" = iteration_count(state) == 0L,
            "so its round is not refused" = !str_detect(refusal(state, "keep_items", c("b4", "b13", "b21", "b31")), "one round"))
})

section("A changed design runs the search again")
with_state(function() {
  key = state$search_key
  put(state, design = weight_only)
  stopifnot("the proposal empties the search" = { apply_fields(state); is.null(state$search) })
  approve(state, "design")
  stopifnot("the new design is searched at once" = search_current(state) && !identical(state$search_key, key),
            "with its own replicates" = state$analysis$degf == 49L, "and the model waits" = is.null(state$model))
})

section("Start over")
with_state(function() {
  fields_restart(state, APP_FIELDS)
  meas_restarted(state)
  left = c("cfg", "analysis", "search", "spec", "model", "measure", "model_check", "labels", "scored", "domains", "design_dat", "item_frame")
  stopifnot("nothing computed is left" = all(map_lgl(left, function(s) is.null(state[[s]]))),
            "the old search is kept as text" = is.character(state$before_restart$cards$c1))
})

section("Weights only: a random-group design, both structures to a name")
state2 <- with_state(new_run)
with_state(function() {
  setup(state2, weight_only)
  put(state2, model = correlated)
  approve(state2, "model")
  put(state2, keep_items = items)
  approve(state2, "items", quiet = TRUE)
  put(state2, names = list(support = c("Support", "", ""), trust = c("Trust", "", "")), classification = "UNCLASSIFIED")
  approve(state2, "groups", quiet = TRUE)
  print(as.data.frame(select(loading_rows(state2$model, state2$measure), factor, item, shown)))
  stopifnot("fifty groups" = state2$analysis$replicates == 50L && state2$analysis$degf == 49L,
            "accepted and scored" = isTRUE(state2$model_accepted) && !is.null(state2$scored),
            "the names are the analyst's" = identical(state2$labels_source, "analyst"),
            "what the intervals reflect is said" = str_detect(paste(report_caveats(state2), collapse = " "), "random|weights only"))
})

section("Continuous answers, with gaps")
with_state(function() {
  v = list(items = items, na_codes = detect_na_codes(meas_raw(state2), items)$code, scale = "continuous", complete = "no")
  put(state2, battery = v)
  approve(state2, "survey")
  put(state2, model = correlated)
  approve(state2, "model", quiet = TRUE)
  stopifnot("more respondents than complete cases" = nrow(state2$analysis$dat) > sum(complete.cases(state2$analysis$dat[items])),
            "fitted as continuous" = !state2$model$ordered && state2$model$converged,
            "bad scale is refused" = nzchar(refusal(state2, "battery", modifyList(v, list(scale = "nominal")))))
})

stopifnot("no request left the machine but the stub's" = length(asked) == 8)  # 3 names, 1 reading, 4 in the summary section
cat(sprintf("\nSeconds: design and search %.0f, correlated %.0f, bifactor %.0f, comparison (2 groups) %.0f\n",
            t_search, t_model, t_bi, t_compare))
section("All checks passed")

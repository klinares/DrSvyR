# Smoke test for svysegment. Not deployed (tests/ is in .rscignore).
# Run from inside svysegment/, without the user profile so it is closer to Connect:
#   Rscript --no-init-file tests/smoke.R

app = source("app.R")$value
stopifnot(inherits(app, "shiny.appobj"))
cat("app.R sources and returns a shiny.appobj\n")

path = demo_survey_path()
stopifnot(!is.null(path))
cat("demo data:", basename(path), "\n")

items = c("pol1", "anestg", "soct2", "idio2", "sd2new2", "sd5new2")

dat = haven::read_sav(path) |>
  haven::zap_labels() |>
  dplyr::select(dplyr::all_of(c(items, "wt"))) |>
  tidyr::drop_na()

cats = purrr::map_int(items, function(it) as.integer(max(dat[[it]])))

# make_inputs() indexes by the response value, so codes must run 1..C.
stopifnot(purrr::every(items, function(it) min(dat[[it]]) >= 1))
cat("n complete cases:", nrow(dat), "  cats:", paste(cats, collapse = " "), "\n")

cfg = list(seed = WISE_FIXED$seed, n_starts = 40L, n_short = 30L,
           n_keep = 8L, items = items, cats = cats, K_range = 2:4)

t_small = system.time(res <- search_sizes(cfg, dat))
print(as.data.frame(dplyr::select(res$stats, K, loglik, BIC, AIC)))
cat(sprintf("small search (40 starts, K 2:4): %.1f s\n", t_small[["elapsed"]]))

# ---- Phase 1: design kinds (no model calls) --------------------------------
# The same calls as tests/reference_phase1_make.R, which saved the reference
#   from the code before Phase 1.

raw = read_survey(path)
fr = build_item_frame(raw, rlang::set_names(items, items),
                      na_codes = detect_na_codes(raw, items)$code)
cfg1 = list(items = fr$items, cats = fr$cats, strata = "strata", psu = "psu",
            weight = "wt", id = "id", seed = WISE_FIXED$seed, n_starts = 40L,
            n_short = 30L, n_keep = 8L, K_range = 3L, min_items = fr$min_items)

# Design frame, checks, replicate design and small-fit intervals for one kind.
phase1 = function(raw, map, kind, fit = NULL) {
  dd = build_design_frame(raw, map, kind)
  full = dplyr::bind_cols(dd, fr$item_dat)
  dat = full[fr$in_analysis, ]
  if (is.null(fit)) fit = search_sizes(cfg1, dat)$fits[["3"]]
  des = build_rep_design(full, cfg1)
  list(design_frame = dd, design_checks = design_checks(dd, kind),
       degf = survey::degf(des$rep_des), scale = des$rep_des$scale,
       rscales = des$rep_des$rscales,
       measure = measurement_se(cfg1, dat, fit, des$rep_des, fr$in_analysis),
       replicates = ncol(weights(des$rep_des, type = "analysis")), fit = fit)
}

# 1. documented: identical to the reference.
ref = readRDS("tests/reference_phase1.rds")
doc = phase1(raw, c(id = "idnum", strata = "estratopri", psu = "upm",
                    weight = "wt"), "documented")
same = purrr::imap_lgl(ref, function(v, nm) identical(v, doc[[nm]]))
print(same)
stopifnot(all(same))
cat("1. documented: design frame, checks, degf, scales and intervals identical",
    "to the reference\n")

# 2. interviewer, with the demo's sampling unit standing in for the interviewer.
#   The fit does not use the design, so the documented fit is reused.
int = phase1(raw, c(id = "idnum", interviewer = "upm", weight = "wt"),
             "interviewer", fit = doc$fit)
n_int = dplyr::n_distinct(int$design_frame$psu)
ends = c(int$measure$shares$lo, int$measure$shares$hi,
         int$measure$profile$lo, int$measure$profile$hi)
stopifnot(int$replicates == n_int, int$degf == n_int - 1, all(is.finite(ends)))
cat(sprintf("2. interviewer: %d interviewers, %d replicates, %d df; intervals finite\n",
            n_int, int$replicates, int$degf))
print(as.data.frame(int$design_checks[, c("check", "value", "status")]))

# 3. groups: 50 replicates, 49 df, and each respondent's group survives a shuffle.
grp = phase1(raw, c(id = "idnum", weight = "wt"), "groups", fit = doc$fit)
shuffled = raw[sample(nrow(raw)), ]
g2 = build_design_frame(shuffled, c(id = "idnum", weight = "wt"), "groups")
g1 = dplyr::arrange(grp$design_frame[c("id", "psu")], id, psu)
stopifnot(grp$replicates == 50L, grp$degf == 49L,
          identical(g1, dplyr::arrange(g2[c("id", "psu")], id, psu)))
cat(sprintf("3. groups: %d replicates, %d df; groups unchanged after shuffling rows\n",
            grp$replicates, grp$degf))

# 4. A missing interviewer ID stops, and assert_design_ok() refuses it.
holes = raw
holes$upm[1:3] = NA
chk = design_checks(build_design_frame(holes, c(id = "idnum", interviewer = "upm",
                                                weight = "wt"), "interviewer"),
                    "interviewer")
stop_row = dplyr::filter(chk, check == "Missing interviewer IDs")
refused = inherits(try(assert_design_ok(chk), silent = TRUE), "try-error")
stopifnot(stop_row$status == "stop", stop_row$value == "3", refused)
cat("4. missing interviewer ID: stop row (3 missing) and assert_design_ok() refuses\n")

# 5. design_words(): the three methods, today's wording for documented, and no
#   "margin of error" under a quota.
methods = purrr::map_chr(names(DESIGN_KINDS), function(k)
  design_words(k, FALSE, 84, 3)$method)
stopifnot(identical(methods, c(
  "a stratified jackknife over 84 sampling units in 3 strata",
  "a delete-one-interviewer jackknife over 84 interviewers",
  "a delete-one-group jackknife over 84 random groups of respondents")))
today = design_words("documented", FALSE, 84, 3)
stopifnot(identical(today$drawn, paste0(
  "Respondents were not selected one at a time. They were drawn in clusters ",
  "within 3 strata, from 84 sampling units, and weighted so ",
  "the figures describe the population rather than the people who happened ",
  "to answer. Every margin of error here is calculated from that design.")),
  identical(today$caveat, ""))
quota_text = unlist(purrr::map(names(DESIGN_KINDS), function(k)
  purrr::keep(design_words(k, TRUE, 84, 3), is.character)))
stopifnot(!any(grepl("margin of error", quota_text, ignore.case = TRUE)))
cat("5. design_words(): three methods as specified; quota text has no",
    "'margin of error'\n")

uri = plot_data_uri(ggplot2::ggplot(dat, ggplot2::aes(x = factor(pol1))) +
                      ggplot2::geom_bar(), width = 4, height = 3)
stopifnot(is.character(uri), startsWith(uri, "data:image/png;base64,"))
cat("plot_data_uri returns a PNG data URI,", nchar(uri), "chars\n")

# ---- Phase 2: the Workspace (no model calls) --------------------------------
# tests/reference_phase2.rds was saved from the code at the end of Phase 1 by
#   tests/reference_phase2_make.R. Here the same objects come from the
#   functions the Workspace cards call.

open_session_folder()
ref2 = readRDS("tests/reference_phase2.rds")
na = detect_na_codes(raw, items)$code
doc_map = c(id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
dd = build_design_frame(raw, doc_map)
cfg2 = list(items = fr$items, cats = fr$cats, strata = "strata", psu = "psu",
            weight = "wt", id = "id", seed = WISE_FIXED$seed, n_starts = 40L,
            n_short = 30L, n_keep = 8L, K_range = 2:4, min_items = fr$min_items)
in_dat = function(dd) dplyr::bind_cols(dd, fr$item_dat)[fr$in_analysis, ]
labels3 = tibble::tibble(target = as.character(1:3), Label = paste("Group", 1:3),
                         Description = "")

# Card 1: Fit, then Use at 3.
search2 = search_sizes(cfg2, in_dat(dd))
key2 = model_key(cfg2, cfg2$items, 0L, in_dat(dd))
t_use = system.time(used <- use_count(cfg2, dd, fr, search2, key2, 3L))
st = list(cfg = c(cfg2, design_kind = "documented", design_quota = FALSE),
          item_frame = fr, design_dat = dd, model = used$model,
          measure = used$measure, dimension = 3L, labels = labels3)
# Card 3: names accepted, so scoring runs.
sc = score_all(st)
st$scored = sc$scored; st$score_design = sc$design

# Card 4: two domains, recoded through check_map() and applied one at a time.
rep_w = weights(sc$design$rep_des, type = "analysis") * sc$design$keep
vt = value_table(raw$estratosec, dd$wt, na)
maps = list(estratosec = rlang::set_names(vt$value[!vt$nonresponse], vt$value[!vt$nonresponse]),
            q2 = cut_map(raw$q2, c(-Inf, 29, 44, 59, Inf),
                         c("16-29", "30-44", "45-59", "60+"), na))
stopifnot(purrr::every(names(maps), function(v)
  length(check_map(maps[[v]], raw[[v]], na, dd$wt, rep_w, ordered = v == "q2",
                   keep = sc$design$keep)) == 0))
xs = purrr::imap(maps, function(m, v) build_demo_frame(
  raw, rlang::set_names(list(list(source = v, kind = "map", map = m)), v), na)[[v]])
t_dom = system.time(doms <- purrr::imap(xs, function(x, v)
  estimate_domain(sc$scored, sc$design, x, v, 3L, "wt")))

# Applied jointly the refactored domain_estimates() is the old one exactly;
#   applied one domain at a time, as card 4 does, it agrees to rounding.
joint_sc = dplyr::bind_cols(sc$scored, tibble::as_tibble(xs))
joint_des = sc$design$rep_des
joint_des$variables = dplyr::bind_cols(joint_des$variables, tibble::as_tibble(xs))
joint = domain_estimates(joint_sc, names(xs), joint_des, sc$design$keep, 3L, "wt")
# Card 4 binds one domain at a time, so its rows are grouped by variable first.
sort_dom = function(d) dplyr::arrange(d, estimator, variable, level, segment)
per_wald = purrr::imap_lgl(doms, function(d, v) {
  mj = dplyr::filter(ref2$wald$meta, variable == v)
  mp = d$wald$meta
  isTRUE(all.equal(d$wald$est[mp$idx], ref2$wald$est[mj$idx], tolerance = 1e-10)) &&
    isTRUE(all.equal(d$wald$V[mp$idx, mp$idx], ref2$wald$V[mj$idx, mj$idx],
                     tolerance = 1e-10))
})
same2 = c(
  search_stats = identical(search2$stats, ref2$search_stats),
  fit = identical(used$model$fit[c("pi", "rho", "ll")], ref2$fit),
  measure = identical(used$measure, ref2$measure),
  evidence = identical(purrr::map(1:3, function(k) segment_evidence(st, k)), ref2$evidence),
  coverage = identical(score_coverage(sc$scored), ref2$coverage),
  joint_dom = identical(joint$dom, ref2$dom),
  joint_wald = identical(joint$wald, ref2$wald),
  per_dom = isTRUE(all.equal(sort_dom(purrr::list_rbind(purrr::map(unname(doms), "dom"))),
                             sort_dom(ref2$dom), tolerance = 1e-10)),
  per_wald = all(per_wald),
  per_marg = isTRUE(all.equal(purrr::list_rbind(purrr::map(unname(doms), "marg")),
                              ref2$marg, tolerance = 1e-10)))
print(same2)
stopifnot(all(same2))
cat("P2-2. reference reproduced: search, fit, intervals, evidence, coverage;",
    "domains identical jointly and equal to 1e-10 one at a time\n")

# 3. check_map(): one passing map and one failing map per rule.
x = haven::labelled_spss(rep(c(1, 2, 3, 4, 88), times = c(100, 100, 100, 10, 20)),
                         labels = c(Low = 1, Mid = 2, High = 3, Top = 4, `No sabe` = 88),
                         na_values = 88)
w = rep(c(1, 2), length.out = length(x))
rw = matrix(w, length(x), 4)
ok = c(Low = "Lower", Mid = "Lower", High = "Upper", Top = "Upper")
cases = list(
  `1` = ok[-4],
  `2` = c(ok, `No sabe` = "Unsure"),
  `3` = c(Low = "A", Mid = "B", High = "A", Top = "B"),
  `4` = c(Low = "Lower", Mid = "Lower", High = "", Top = "Upper"),
  `5` = c(Low = "Lower", Mid = "Lower", High = "", Top = "Upper"),
  `6` = c(Low = "Lower", Mid = "Lower", High = "Upper", Top = "Top"))
stopifnot(length(check_map(ok, x, numeric(0), w, rw, ordered = TRUE)) == 0)
fails = purrr::imap(cases, function(m, rule) check_map(m, x, numeric(0), w, rw, ordered = TRUE))
named = purrr::imap_lgl(fails, function(f, rule) any(startsWith(f, paste0("Rule ", rule, ":"))))
rw_empty = rw
rw_empty[as.numeric(x) %in% c(3, 4), 2] = 0
empty = check_map(ok, x, numeric(0), w, rw_empty, ordered = TRUE)
print(named)
stopifnot(all(named), any(grepl("^Rule 6: empty in at least one replicate", empty)))
cat("P2-3. check_map(): passing map passes; each rule's failing map names its rule",
    "(rule 6 also for an empty replicate)\n")
purrr::iwalk(fails, function(f, rule) cat("   ", rule, ":", f[startsWith(f, paste0("Rule ", rule))][1], "\n"))

# 4. model_key(): ignores the design columns, follows items, range and data.
int_dd = build_design_frame(raw, c(id = "idnum", interviewer = "upm", weight = "wt"),
                            "interviewer")
psu_dd = build_design_frame(raw, c(id = "idnum", strata = "estratopri",
                                   psu = "estratosec", weight = "wt"))
fr5 = build_item_frame(raw, rlang::set_names(items[-1], items[-1]), na_codes = na)
wave2 = raw[sample(nrow(raw), replace = TRUE), ]
fr_w2 = build_item_frame(wave2, rlang::set_names(items, items), na_codes = na)
key_of = function(cfg, fr, dd) model_key(cfg, cfg$items, 0L,
  dplyr::bind_cols(dd, fr$item_dat)[fr$in_analysis, ])
k = c(
  psu = identical(key_of(cfg2, fr, psu_dd), key2),
  kind = identical(key_of(cfg2, fr, int_dd), key2),
  item = !identical(key_of(purrr::list_modify(cfg2, items = fr5$items, cats = fr5$cats),
                           fr5, dd), key2),
  range = !identical(key_of(purrr::list_modify(cfg2, K_range = 2:5), fr, dd), key2),
  wave = !identical(key_of(cfg2, fr_w2, build_design_frame(wave2, doc_map)), key2))
print(k)
stopifnot(all(k))
cat("P2-4. model_key(): same after a PSU or kind change; differs after an item,",
    "the range or a second file\n")

# 5. Adding a domain leaves the model, the intervals and the names untouched.
before = list(model = st$model, measure = st$measure, labels = st$labels, key = key2)
invisible(estimate_domain(st$scored, st$score_design, xs$q2, "q2", 3L, "wt"))
after = list(model = st$model, measure = st$measure, labels = st$labels,
             key = model_key(cfg2, cfg2$items, 0L, in_dat(dd)))
stopifnot(identical(before, after))
cat("P2-5. adding a domain leaves model, intervals, names and search key identical\n")

# 6. No domains: the configuration and the report build.
# The new values REPLACE st's. c(st, list(...)) left two elements called
#   design_dat and two called measure, and $ reads the first: until Phase 4c
#   every "interviewer" report below was built from the documented design's
#   frame and intervals, which is where a report with 81 degrees of freedom
#   for 84 interviewers came from.
full_state = function(dd, kind, measure) {
  new = list(
    raw = raw, data_file = path, design_map = doc_map, design_kind = kind,
    design_quota = FALSE, design_dat = dd, design_checks = design_checks(dd, kind),
    na_codes = na, measure = measure, coverage = sc$coverage, quality = sc$quality,
    work_dir = work_dir(), domains = NULL)
  c(st[setdiff(names(st), names(new))], new)
}
s6 = full_state(dd, "documented", used$measure)
s6$cfg = build_cfg(s6)
s6$cfg$design_kind = "documented"
summ = config_summary(s6, s6$cfg)
html6 = readLines(build_report_html(s6), warn = FALSE)
stopifnot(is.null(s6$cfg$aux), !any(summ$Stage == "Domains"),
          any(grepl("No groups were compared", html6)))
cat("P2-6. no domains: configuration and report build\n")

# 7. The interviewer kind's report names its jackknife and offers no scored file.
s7 = full_state(int_dd, "interviewer", NULL)
t_use_int = system.time(u7 <- use_count(cfg2, int_dd, fr, search2, key2, 3L))
s7$measure = u7$measure
s7$cfg$design_kind = "interviewer"
# Its domain comes from its own scoring design, not the documented one.
sc7 = score_all(s7)
doms7 = list(q2 = estimate_domain(sc7$scored, sc7$design, xs$q2, "q2", 3L, "wt"))
s7$domains = doms7
html7 = paste(readLines(build_report_html(s7), warn = FALSE), collapse = "\n")
stopifnot(grepl("delete-one-interviewer jackknife", html7),
          !grepl("segments added|survey with segments|_wise[.]", html7))
cat("P2-7. interviewer report names the delete-one-interviewer jackknife and",
    "offers no scored file\n")

grp_dd = build_design_frame(raw, c(id = "idnum", weight = "wt"), "groups")
t_use_grp = system.time(u_grp <- use_count(cfg2, grp_dd, fr, search2, key2, 3L))
cat(sprintf("Use at 3 segments: documented %.1f s, interviewer %.1f s, groups %.1f s\n",
            t_use[["elapsed"]], t_use_int[["elapsed"]], t_use_grp[["elapsed"]]))
cat(sprintf("Apply for two domains, one at a time: %.1f s\n", t_dom[["elapsed"]]))

# ---- Phase 2b ---------------------------------------------------------------

# 2b-1. Exclusion is an explicit NA, never a blank; rules 1 and 5 accept it.
excl = c(Low = "Lower", Mid = "Lower", High = "Upper", Top = NA)
blank_top = c(Low = "Lower", Mid = "Lower", High = "Upper", Top = "")
stopifnot(length(check_map(excl, x, numeric(0), w, rw, ordered = TRUE)) == 0,
          any(startsWith(check_map(blank_top, x, numeric(0), w, rw, ordered = TRUE), "Rule 4:")))
# Excluded respondents are carried as missing: same rows, same design, same df.
lv_e = vt$value[!vt$nonresponse]
m_ex = rlang::set_names(c(lv_e[-length(lv_e)], NA), lv_e)
stopifnot(length(check_map(m_ex, raw$estratosec, na, dd$wt, rep_w, keep = sc$design$keep)) == 0)
x_ex = build_demo_frame(raw, list(estratosec = list(source = "estratosec", kind = "map",
                                                    map = m_ex)), na)$estratosec
d_ex = estimate_domain(sc$scored, sc$design, x_ex, "estratosec", 3L, "wt")
gone = as.character(haven::as_factor(raw$estratosec)) == lv_e[length(lv_e)]
stopifnot(length(x_ex) == nrow(sc$scored), all(is.na(x_ex[gone])), !anyNA(x_ex[!gone]),
          d_ex$degf == survey::degf(sc$design$rep_des),
          !lv_e[length(lv_e)] %in% d_ex$dom$level,
          sum(d_ex$marg$n) == sum(!gone))
cat("2b-1. exclusion: explicit NA passes rules 1 and 5, a blank fails rule 4; excluded",
    "respondents stay in the data and the design (carried as missing), df unchanged\n")

# 2b-2. RECODE_MIN_N counts scored respondents only: High has 100 interviews,
#   none scored, so Upper holds only Top's 10 scored interviews.
few = rep(TRUE, length(x))
few[201:300] = FALSE
f2 = check_map(c(ok[1:2], High = "Upper", Top = "Upper"), x, numeric(0), w, rw,
               ordered = TRUE, keep = few)
stopifnot(any(startsWith(f2, "Rule 6: fewer than 30 scored interviews")),
          length(check_map(ok, x, numeric(0), w, rw, ordered = TRUE)) == 0)
cat("2b-2. RECODE_MIN_N counts scored respondents only\n")

# 2b-3. No data dictionary; ranks not verdicts; quota wording in the report.
s9 = full_state(int_dd, "interviewer", u7$measure)
s9$cfg$design_kind = "interviewer"
s9$cfg$design_quota = TRUE
s9$domains = doms7
html9 = paste(readLines(build_report_html(s9), warn = FALSE), collapse = "\n")
stopifnot(!exists("write_data_dict"), !"flag" %in% names(used$model$diag$discrimination),
          !grepl("contributes? little", html7), grepl("Ranked by how far", html7),
          grepl("model-based Wald test", html9),
          grepl(">Model-based</button>", html9, fixed = TRUE),
          !grepl(">Design-based</button>", html9, fixed = TRUE),
          grepl("data-est=\"Design-based\"", html9, fixed = TRUE),
          grepl("tested on the model-based column", html9, fixed = TRUE),
          grepl("keeps its name, Design-based", html9), !grepl("keeps its name", html7))
cat("2b-3. no data dictionary or discrimination flag; ranks only; the quota report",
    "says model-based in the boxes, toggle label and what-was-tested (key unchanged)\n")

# 2b-4. Drafted prose: edits number-checked; unreviewed paragraphs marked.
s9$report_summary = "Two of the three segments differ by age."
s9$report_not_answered = "Nothing about change over time."
s9$report_evidence = "three segments"
s9$domain_reads = list(q2 = list(finding = "Segment 1 is commoner at 60 and over.",
                                 caution = "Little changed.", evidence = "60"))
s9$prose_reviewed = list(summary = TRUE)
html10 = paste(readLines(build_report_html(s9, s9$report_summary, s9$report_not_answered),
                         warn = FALSE), collapse = "\n")
stopifnot(length(prose_items(s9)) == 4,
          identical(unknown_numbers("Segment 1 is commoner at 60 and over.", "60"), "1"),
          length(unknown_numbers("Segment 3 holds 60%.", "segment 3 at 0.6")) == 0,
          grepl("differ by age.</p>", html10, fixed = TRUE),
          grepl("over time. [Drafted by AI, not reviewed.]", html10, fixed = TRUE),
          grepl("60 and over. [Drafted by AI, not reviewed.]", html10, fixed = TRUE))
cat("2b-4. drafted prose: edits number-checked; unreviewed paragraphs marked in the report\n")

# 2b-5. The report is a dashboard: tiles and briefs on the first page, every section under
#   a tab, the adviser's briefs marked until reviewed and used only beside its summary.
count10 = function(what, html = html10) lengths(regmatches(html, gregexpr(what, html, fixed = TRUE)))
h2s = gsub("</?h2>", "", regmatches(html10, gregexpr("<h2>[^<]*</h2>", html10))[[1]])
go10 = gsub("data-go=\"|\"", "", regmatches(html10, gregexpr("data-go=\"[^\"]*\"", html10))[[1]])
s9$report_briefs = list(segments = "Three segments were found.", trust = "")
html11 = paste(readLines(build_report_html(s9, s9$report_summary, s9$report_not_answered), warn = FALSE), collapse = "\n")
html12 = paste(readLines(build_report_html(s9), warn = FALSE), collapse = "\n")
stopifnot(count10("class=\"tile\"") == 6, count10("class=\"brief\"") == 5,
          grepl("const TABS = ", html10, fixed = TRUE), h2s[1] == "Summary",
          all(h2s %in% unlist(REPORT_TABS)),
          all(setdiff(unlist(REPORT_TABS), "Changes to the battery") %in% h2s),
          length(go10) == 5, all(go10 %in% names(REPORT_TABS)),
          count10("<h2>Summary</h2>") == 1, count10("What this does not answer") == 1,
          grepl("Ranked by how far", html10),
          grepl("Three segments were found. [Drafted by AI, not reviewed.]", html11, fixed = TRUE),
          length(prose_items(s9)) == 5,
          !grepl("Three segments were found", html12), grepl("In short", html12),
          all(names(REPORT_BRIEFS) %in% names(report_briefs_default(s9))),
          all(SUMMARY_FIELDS %in% c("summary", "not_answered", paste0("brief_", names(REPORT_BRIEFS)))),
          grepl("brief_groups", paste(deparse(body(prompt_report_summary)), collapse = " "), fixed = TRUE))
s9$report_briefs = NULL
cat("2b-5. the report is a dashboard: 6 tiles, 5 briefs, every section under a tab;",
    "the adviser's briefs are marked until reviewed and used only beside its summary\n")

# ---- Phase 3: the chat (no model calls) -------------------------------------

# P3-2. card_facts() for each card and the recode step: no standard error, and
#   no more rows than counts, items, segments or groups.
s10 = c(st, list(search = search2, design_dat = dd, raw = raw, items_decided = TRUE,
                 domains = purrr::imap(doms, function(e, v) c(e, list(label = v, hypothesis = "H")))))
draft10 = list(variable = "estratosec", label = "Municipality size", values = vt, cut = FALSE)
f10 = list(c1 = card_facts(s10, "c1"), c2 = card_facts(s10, "c2"), c3 = card_facts(s10, "c3"),
           c4 = card_facts(s10, "c4", "q2"),
           recode = card_facts(c(s10, list(domain_draft = draft10)), "c4"))
rows = function(txt, pattern) sum(grepl(pattern, strsplit(txt, "\n")[[1]]))
stopifnot(!any(grepl("\\|\\s*se\\s*\\||standard error", f10, ignore.case = TRUE)),
          rows(f10$c1, "^\\|") - 2 == length(cfg2$K_range),
          rows(f10$c2, " ranks [0-9]+ of ") == length(cfg2$items),
          rows(f10$c2, " and ") <= 3, rows(f10$c2, "^\\|") - 2 == 1,
          rows(f10$c3, "^SEGMENT [0-9]+ ") == 3,
          rows(f10$c4, "^Group [0-9]+$") == 3, !grepl("TASK", f10$c4),
          rows(f10$recode, "\\(n = [0-9]+\\)") == nrow(vt),
          !grepl("segment|group", f10$recode, ignore.case = TRUE),
          card_facts(s10, "c4") == "No domain is open. Domains added: estratosec, q2",
          grepl("Count used: 3 segments", chat_decisions(s10)))
cat("P3-2. card_facts(): every card and the recode step; no standard error, rows bounded\n")

# P4e. The ceiling; ranks said one way; card 4's facts name the estimator
#   printed and the one tested, in the run's word, without the engine's hedge.
q10 = s10; q10$cfg$design_quota = TRUE
stopifnot(APP_LLM$max_tokens == 4000,
          grepl("rank 1 on BIC is the lowest BIC", f10$c1, fixed = TRUE),
          grepl("rank 1 separates them most, the last rank least", f10$c2, fixed = TRUE),
          grepl("above are the design-based estimates: each respondent counted in their most probable",
                f10$c4, fixed = TRUE),
          grepl("pairwise tests were run on the same design-based estimates", f10$c4, fixed = TRUE),
          !grepl("may come from a different estimator", f10$c4, fixed = TRUE),
          grepl("may come from a different estimator", domain_prompt(s10, "q2"), fixed = TRUE),
          grepl("run on the same model-based estimates", card_facts(q10, "c4", "q2"), fixed = TRUE),
          grepl("The first rank separates the segments most and the last rank least", chat_system_prompt(), fixed = TRUE))
cat("P4e. ceiling 4000; ranks said one way; card 4's facts name the estimator printed and tested\n")

# P4g. The middle Methodology card's heading; drafted names in English, labels quoted whole.
mp10 = as.character(method_page())
stopifnot(grepl("The sources of error it addresses", mp10, fixed = TRUE),
          grepl("What this tool is", mp10, fixed = TRUE), grepl("How it was tested", mp10, fixed = TRUE),
          grepl("Write the name and the description in English", ai_reflexes_prompt(), fixed = TRUE),
          grepl("Write the name and the description in English", chat_system_prompt(), fixed = TRUE))
cat("P4g. Methodology heading passed; drafted names in English with labels quoted whole\n")

# P3-3. The reflexes: svysegment's file is in the shared format with no digits
#   outside Source lines, the chat reads it after the interviewer's, and the
#   writing calls read it with the reporting style, which only they get.
rx_lines = readLines("www/reflexes/svysegment.md", encoding = "UTF-8")
rx_sent = gsub("(?s)<!--.*?-->", "", paste(rx_lines, collapse = "\n"), perl = TRUE)
rx_sent = grep("^- \\*\\*Source:", strsplit(rx_sent, "\n")[[1]], value = TRUE, invert = TRUE)
csp = chat_system_prompt()
wsp = ai_reflexes_prompt()
stopifnot(!file.exists("www/ai_reflexes.md"), !any(grepl("[0-9]", rx_sent)),
          grepl("one_field_at_a_time", csp, fixed = TRUE), grepl("rankings_stay_rankings", csp, fixed = TRUE),
          regexpr("one_field_at_a_time", csp) < regexpr("segment_names", csp),
          grepl("Write the name and the description in English", csp, fixed = TRUE),
          grepl("clears the intervals until the analyst confirms", csp, fixed = TRUE),
          !grepl("95%", csp, fixed = TRUE), !grepl("REPORTING STYLE", csp, fixed = TRUE),
          grepl("REPORTING STYLE", wsp, fixed = TRUE), grepl("(95% interval [lower]% to [upper]%)", wsp, fixed = TRUE),
          grepl("segment_names", wsp, fixed = TRUE), !grepl("REFLEXES v", wsp, fixed = TRUE),
          !grepl("one hundred and twenty words", paste(csp, wsp), fixed = TRUE))
cat("P3-3. reflexes: svysegment.md shared format, no digits; the chat reads it after the interviewer's;",
    "the reporting style goes only to the writing calls\n")

# P3-4. One settings block: APP_LLM (the shared R/llm.R) for every call.
stopifnot(!exists("WISE_LLM"), !exists("WISE_LLM_WORK"), !exists("llm_settings"), !exists("ws_chat_reply"),
          APP_LLM$model == "claude-sonnet-5-5", APP_LLM$max_tokens == 4000,
          llm_model("pm") == APP_LLM$model, llm_model("worker") == APP_LLM$model,
          inherits(try(llm_model("pm_fallback"), silent = TRUE), "try-error"))
cat("P3-4. one settings block, APP_LLM: Claude Sonnet 5.5 for both roles, no fallback\n")

# ---- Phase 4: the report, Start here (no model calls) -----------------------

# P4-2. Two domains (one with an exclusion, one proposed by the model), a third
#   examined and removed, one item dropped. Then the same with every drafted
#   paragraph unreviewed.
s12 = full_state(dd, "documented", used$measure)
s12$cfg = build_cfg(s12); s12$cfg$design_kind = "documented"
ex_row = dplyr::select(dplyr::filter(vt, value == lv_e[length(lv_e)]), value, n, weighted)
s12$domains = list(
  estratosec = c(d_ex, list(label = "Municipality size", hypothesis = "Small towns differ from cities.",
                            levels = levels(x_ex), map = m_ex, proposed_by = "analyst", excluded = ex_row)),
  q2 = c(doms$q2, list(label = "Age", hypothesis = "Older people sit in Group 3.", levels = levels(xs$q2),
                       map = maps$q2, cut = TRUE, proposed_by = "model, approved by the analyst",
                       excluded = ex_row[0, ])))
s12$domains_examined = 3L
s12$item_drops = tibble::tibble(items = "sd5new2", reason = "It repeats sd2new2.", count_before = 4L)
html12 = paste(readLines(build_report_html(s12), warn = FALSE), collapse = "\n")
s12$domain_reads = purrr::map(s12$domains, function(e) list(finding = "A finding.", caution = "A caution."))
html13 = paste(readLines(build_report_html(s12, "A summary.", "Not answered."), warn = FALSE),
               collapse = "\n")
p4 = c(
  hypotheses = grepl("Small towns differ from cities.", html12, fixed = TRUE) &&
               grepl("Older people sit in Group 3.", html12, fixed = TRUE),
  examined = grepl("3 variables examined", html12, fixed = TRUE) &&
             grepl("2 shown. Tests are adjusted for the pairs within a variable", html12, fixed = TRUE),
  exclusion = grepl(paste0("(", ex_row$n, " interviews)"), html12, fixed = TRUE),
  model = grepl("proposed by the model and approved by the analyst", html12, fixed = TRUE) &&
          grepl("written by the analyst", html12, fixed = TRUE),
  battery = grepl("<h2>Changes to the battery</h2>", html12, fixed = TRUE) &&
            grepl("It repeats sd2new2.", html12, fixed = TRUE) && grepl("> sd5new2 </td>", html12, fixed = TRUE),
  no_battery = !any(grepl("<h2>Changes to the battery</h2>", html6, fixed = TRUE)),
  cut_range = grepl(paste0("> ", paste(range(as.numeric(names(maps$q2)[maps$q2 == "16-29"])),
                                       collapse = " to "), " </td>"), html12, fixed = TRUE) &&
              !grepl("17; 18", html12, fixed = TRUE),
  unreviewed = lengths(regmatches(html13, gregexpr("[Drafted by AI, not reviewed.]", html13,
                                                   fixed = TRUE))) == 6)
print(p4)
# SMOKE_OUT names a folder: the report with two comparisons and drafted prose is left there to look at.
if (nzchar(Sys.getenv("SMOKE_OUT"))) writeLines(html13, file.path(Sys.getenv("SMOKE_OUT"), "svysegment_report.html"), useBytes = TRUE)
stopifnot(all(p4))
cat("P4-2. report: both hypotheses, variables examined, the exclusion with its count, who",
    "wrote each map, the dropped item and its reason; every unreviewed paragraph marked\n")

# P4-3. Interviewer kind with the quota box: workload facts, model-based, no
#   margin of error. (html9 is the report built in 2b-3.)
stopifnot(grepl("Number of interviewers", html9, fixed = TRUE),
          grepl("Fewest interviews in one", html9, fixed = TRUE),
          grepl("Most interviews in one", html9, fixed = TRUE),
          grepl("Degrees of freedom", html9, fixed = TRUE), grepl("model-based", html9, fixed = TRUE),
          !grepl("margin of error", html9, ignore.case = TRUE),
          !grepl("Number of interviewers", html12, fixed = TRUE))
cat("P4-3. interviewer report with the quota box: workload facts, model-based, no margin of error\n")

# P4-4. Start here is the shared start_page(): four cards, the tool's text in
#   its limits. Best practices moved to Methodology.
start_html = as.character(start_page(START_WHAT, START_STEPS_TEXT, mod_key_ui("key")))
stopifnot(all(purrr::map_lgl(START_HEADINGS, grepl, x = start_html, fixed = TRUE)),
          start_words(START_WHAT) <= START_WHAT_MAX_WORDS, length(START_STEPS_TEXT) == START_STEPS,
          grepl("No respondent record and no standard error reaches a model", start_html, fixed = TRUE),
          grepl("Best practices", as.character(method_page()), fixed = TRUE))
cat("P4-4. Start here is start_page() within its limits; best practices are on Methodology\n")

# P4b. DECISIONS carries the survey context, the research question and the 95
#   percent line, so "95%" passes the number check on every card.
dec14 = chat_decisions(c(s10, list(context = "Adults in Ecuador.",
                                   question = "Which groups distrust the courts?")))
stopifnot(grepl("Research question: Which groups distrust the courts?", dec14, fixed = TRUE),
          grepl("Survey context: Adults in Ecuador.", dec14, fixed = TRUE),
          grepl("Intervals are 95 percent intervals.", dec14, fixed = TRUE),
          !length(unknown_numbers("A 95% interval.", paste(f10$c3, dec14))),
          grepl("^Intervals are 95 percent intervals.$", chat_decisions(list())))
cat("P4b. DECISIONS carries the context, the research question and the 95 percent line\n")

# ---- Phase 4c: the degrees of freedom, from one place -------------------------

# P4c-1. Every screen's figure is survey::degf() of the replicate design
#   build_rep_design() makes: the Design screen (design_degf() and its row),
#   the intervals (use_count()), the domain stage and the report. Expected on
#   the demo: PSUs minus strata.
want = c(documented = 81L, interviewer = 83L, groups = 49L)
dds = list(documented = dd, interviewer = int_dd, groups = grp_dd)
row_df = function(dd, k) { ch = design_checks(dd, k); ch$value[ch$check == "Degrees of freedom"] }
df_cell = function(html) as.integer(sub(
  ".*Degrees of freedom the intervals use </td>\\s*<td[^>]*> *([0-9]+) </td>.*", "\\1", html))
s_grp = full_state(grp_dd, "groups", u_grp$measure); s_grp$cfg$design_kind = "groups"
html_grp = paste(readLines(build_report_html(s_grp), warn = FALSE), collapse = "\n")
p4c = c(
  screen = identical(purrr::map_int(dds, design_degf), want),
  rows = identical(c(row_df(int_dd, "interviewer"), row_df(grp_dd, "groups")), c("83", "49")) &&
         !length(row_df(dd, "documented")),
  replicate_design = identical(purrr::map_int(dds, function(d) as.integer(survey::degf(
    build_rep_design(dplyr::bind_cols(d, fr$item_dat), cfg2)$rep_des))), want),
  intervals = identical(c(used$measure$degf, u7$measure$degf, u_grp$measure$degf), unname(want)),
  domains = doms$q2$degf == 81L && doms$q2$wald$df == 81 && doms7$q2$degf == 83L &&
            doms7$q2$wald$df == 83,
  state = s9$measure$degf == 83L && dplyr::n_distinct(s9$design_dat$strata) == 1L &&
          !anyDuplicated(names(s9)),
  report = df_cell(html9) == 83L && df_cell(html_grp) == 49L,
  prompt = grepl("84 replicates and 83 design degrees of freedom", model_evidence(c(s9, list(search = search2))), fixed = TRUE))
print(p4c)
stopifnot(all(p4c))
cat("P4c-1. degrees of freedom agree on the Design screen, the intervals, the domains and the",
    "report: documented 81, interviewer 83, groups 49\n")

# ---- T2 Part A: the setup cards as fields ---------------------------------------
# The file, the survey details, the design and the battery set through
#   field_set() as the chat or the card's selectors do, applied by the setup
#   module, must leave exactly what the Project, Design, Items and Review
#   screens left: the same design frame, item frame and configuration.
demo_name = basename(path)
doc_value = c(list(kind = "documented", quota = "no"), as.list(doc_map))
bat_value = list(items = items, na_codes = na, complete = "yes")
shiny::testServer(mod_setup_server, args = list(state = shiny::isolate(new_state())), {
  stopifnot(identical(field_next(APP_FIELDS, state)$id, "data"))
  stopifnot(!length(field_set(state, APP_FIELDS, "data", demo_name, by = "chat")))
  session$flushReact()
  stopifnot(identical(dim(state$raw), dim(raw)), identical(state$data_file, demo_name),
            identical(field_next(APP_FIELDS, state)$id, "survey"))
  cat("T2a-1. the survey file set as a field is read, and the interview moves to the survey details\n")

  # The design: proposed, not applied until Confirm, then the same frame.
  stopifnot(grepl("Choose a column for: Stratum", field_set(state, APP_FIELDS, "design",
                                                          list(kind = "documented", id = "idnum", psu = "upm", weight = "wt"))),
            grepl("Not a column in the file: nonesuch", field_set(state, APP_FIELDS, "design",
                                                                 utils::modifyList(doc_value, list(psu = "nonesuch")))))
  # The chat may not set a design until the analyst has said how respondents were chosen.
  stopifnot(identical(field_set(state, APP_FIELDS, "design", doc_value, by = "chat"), QUOTA_REASON),
            identical(field_slot(state, "design")$status, "empty"))
  # A plain "No" to the chat's quota question counts as the analyst saying it (T8); a "No" to
  #   some other question does not.
  log0 = state$chat_log
  state$chat_log <- c(log0, list(list(who = "chat", text = "Was the sample drawn as a random sample?"), list(who = "you", text = "No.")))
  stopifnot(!quota_said(state))
  state$chat_log <- c(log0, list(list(who = "chat", text = "Were respondents chosen by quota?"), list(who = "you", text = "No.")))
  stopifnot(quota_said(state))
  state$chat_log <- log0
  cat("T8-10. an answer to the chat's quota question counts; an answer to another question does not\n")
  state$chat_log <- c(state$chat_log, list(list(who = "you", text = "It was a Probability sample: no quota.")))
  stopifnot(!length(field_set(state, APP_FIELDS, "design", doc_value, by = "chat")))
  session$flushReact()
  stopifnot(is.null(state$design_dat), identical(field_slot(state, "design")$status, "proposed"))
  stopifnot(!length(field_confirm(state, APP_FIELDS, "design")))
  session$flushReact()
  stopifnot(identical(state$design_dat, dd), identical(state$design_map, doc_map),
            identical(state$design_kind, "documented"), identical(state$design_quota, FALSE),
            identical(state$design_checks, design_checks(dd, "documented")))
  # The same design again changes nothing: nothing withdrawn, nothing logged.
  n_log = length(state$log)
  p_again = field_set(state, APP_FIELDS, "design", doc_value, by = "chat")
  session$flushReact()
  stopifnot(identical(attr(p_again, "note"), ALREADY_APPLIED), length(state$log) == n_log,
            identical(state$design_dat, dd), identical(field_slot(state, "design")$status, "confirmed"))
  cat("T2a-2. a design is refused by R with its reason; the chat's needs the analyst's word on quota;",
      "held until Confirm, then the same frame and checks; the same design again changes nothing\n")

  # The battery, then the configuration, as Review wrote it.
  stopifnot(!length(field_set(state, APP_FIELDS, "battery", bat_value)))
  session$flushReact()
  stopifnot(is.null(state$item_frame), is.null(state$cfg))
  stopifnot(!length(field_confirm(state, APP_FIELDS, "battery")))
  session$flushReact()
  old = shiny::isolate({
    s = new_state(); s$raw = raw; s$item_frame = fr; s$na_codes = na
    s$design_map = doc_map; s$design_kind = "documented"; s$design_quota = FALSE; s$design_dat = dd
    # As the Items screen set it with every box empty: "" since Part B (it
    #   was ": " before survey_context_text() was fixed).
    s$context = survey_context_text(purrr::map(SURVEY_FIELDS, function(x) "")); s$question = ""
    build_cfg(s)
  })
  stopifnot(identical(old$survey_context, ""),
            identical(state$item_frame, fr), identical(state$na_codes, na), !is.null(state$cfg_paths),
            identical(state$cfg[setdiff(names(old), "out_dir")], old[setdiff(names(old), "out_dir")]))
  cat("T2a-3. the battery is held until Confirm; then the item frame and the configuration are the old path's\n")

  # The survey details: the analyst's words, not known left out.
  state$chat_log <- list(list(who = "you", text = "It is the AmericasBarometer 2023."))
  stopifnot(grepl("own words", field_set(state, APP_FIELDS, "survey", "AmericasBarometer survey of 2023", by = "chat")),
            !length(field_set(state, APP_FIELDS, "survey", "the AmericasBarometer 2023", by = "chat")),
            !length(field_set(state, APP_FIELDS, "question", SEG_NO_QUESTION, by = "chat")))
  session$flushReact()
  stopifnot(identical(state$context, "Survey: the AmericasBarometer 2023"), identical(state$question, ""),
            identical(state$cfg$items, old$items))
  cat("T2a-4. survey details are the analyst's words; not known leaves the question empty, as before\n")

  # (P4c-2, a design of another kind, is driven through the strip's Approve in T8 below.)

  # Another file makes the design and the battery stale: nothing is used.
  state$files <- list(other.sav = path)
  stopifnot(!length(field_set(state, APP_FIELDS, "data", "other.sav")))
  session$flushReact()
  stopifnot(is.null(field_value(state, "design")), is.null(state$design_dat), is.null(state$cfg),
            is.null(state$item_frame), identical(card_state("design", APP_FIELDS, state), "stale"))
  cat("T2a-5. another file makes the design and the battery stale; the configuration is cleared\n")
})

# The chat on the setup cards: its facts carry names, labels and counts, no
#   respondent row; the template's contract test passes on this tool.
facts_t2 = shiny::isolate({
  s = new_state(); field_set(s, APP_FIELDS, "data", demo_name); tool_facts(s)
})
stopifnot(grepl("respondents", facts_t2), grepl("QUESTIONS THAT CAN BE IN A BATTERY", facts_t2, fixed = TRUE),
          grepl("estratopri", facts_t2), !grepl("NA, NA", facts_t2))
source("tests/contract.R")
contract_res = contract_check(".")
# The contract has seventeen rules; rules 6 and 13 press the strip's Approve.
stopifnot(nrow(contract_res) == 17L, all(contract_res$ok))
cat("T2a-6. the setup facts hold names and counts; the contract test passes, all seventeen rules,",
    "pressing the strip's Approve where Confirm was\n")

# ---- T2 Part B: the four working cards as fields ----------------------------------
# Each card's decision is a field; R/apply_svysegment.R writes the slots from
#   the applied fields. Driven here through the Workspace module, with the
#   setup module's observer stood in for by apply_fields(); each step is
#   compared with the plain functions the cards called before.
seg_apply = function(state) shiny::isolate(apply_fields(state))
st_b = NULL
shiny::testServer(mod_workspace_server, args = list(state = shiny::isolate(new_state())), {
  stopifnot(!length(field_set(state, APP_FIELDS, "data", demo_name)))
  seg_apply(state)
  stopifnot(!length(field_set(state, APP_FIELDS, "design", doc_value)), !length(field_confirm(state, APP_FIELDS, "design")),
            !length(field_set(state, APP_FIELDS, "battery", bat_value)), !length(field_confirm(state, APP_FIELDS, "battery")))
  seg_apply(state)
  stopifnot(!is.null(state$cfg), identical(state$cfg$K_range, WISE_FIXED$K_range), is.null(state$search))

  # Card 1: the range is checked and set (the counts card, T8); the survey's
  #   Approve runs Fit's calls (approved_survey()); k must be a count the search
  #   fitted, and waits for Confirm.
  stopifnot(grepl("from two up to", field_set(state, APP_FIELDS, "k_range", list(from = 1, to = 3))),
            !length(field_set(state, APP_FIELDS, "k_range", list(from = 2L, to = 3L))))
  approved_survey(state)
  seg_apply(state)
  dat_b = analysis_dat(state)
  stopifnot(identical(state$cfg$K_range, 2:3), identical(field_value(state, "k_range"), list(from = 2L, to = 3L)),
            identical(state$search_key, model_key(state$cfg, state$cfg$items, 0L, dat_b)),
            identical(state$search$stats, search_sizes(state$cfg, dat_b)$stats),
            grepl("from 2 to 3", field_set(state, APP_FIELDS, "k", 5)))
  session$setInputs(k = 3); session$setInputs(use = 1)
  seg_apply(state)
  stopifnot(identical(field_slot(state, "k")$status, "proposed"), is.null(state$model))
  stopifnot(!length(field_confirm(state, APP_FIELDS, "k")))
  seg_apply(state)
  u_b = use_count(state$cfg, state$design_dat, state$item_frame, state$search, state$search_key, 3L)
  stopifnot(identical(state$model, u_b$model), identical(state$measure, u_b$measure),
            identical(state$model_key, u_b$key), state$dimension == 3L)
  cat("T2b-1. the range is set and the survey's Approve runs the search; k is a fitted count, held until Confirm;",
      "the model and intervals are use_count()'s\n")

  # Card 2: a refit through keep_items gives the item frame the old Refit built.
  drop_b = state$cfg$items[1]
  session$setInputs(keep_items = setdiff(state$cfg$items, drop_b), why = "A test removal.")
  session$setInputs(refit = 1)
  stopifnot(identical(field_value(state, "drop_reason"), "A test removal."),
            identical(field_slot(state, "keep_items")$status, "proposed"))
  stopifnot(!length(field_confirm(state, APP_FIELDS, "keep_items")))
  old_fr = build_item_frame(raw, rlang::set_names(setdiff(fr$items, drop_b), setdiff(fr$items, drop_b)),
                            na_codes = na, complete_cases = TRUE)
  seg_apply(state); seg_apply(state)
  stopifnot(identical(state$item_frame, old_fr), identical(state$cfg$items, setdiff(cfg2$items, drop_b)),
            is.null(state$search), is.null(state$model), is.null(field_value(state, "k")),
            NROW(state$item_drops) == 1L, iteration_count() == 1L,
            identical(state$ws_cleared$c1, "the items changed on card 2"),
            identical(field_slot(state, "battery")$status, "confirmed"), identical(field_slot(state, "battery")$by, "R"),
            identical(utils::tail(state$log, 1)[[1]]$event, "confirmed; set by the tool: the items kept changed on card 2"))
  cat("T2b-2. a refit through keep_items gives the old Refit's item frame, logs the round,",
      "empties the search, and the battery is logged as set by R\n")

  approved_survey(state); seg_apply(state)
  session$setInputs(k = 3); session$setInputs(use = 2)
  stopifnot(!length(field_confirm(state, APP_FIELDS, "k"))); seg_apply(state)
  stopifnot(grepl("one round of removal has been used",
                  field_set(state, APP_FIELDS, "keep_items", state$cfg$items[-1])))
  session$setInputs(keep_items = state$cfg$items); session$setInputs(keep = 1)
  stopifnot(!length(field_confirm(state, APP_FIELDS, "keep_items"))); seg_apply(state)
  stopifnot(isTRUE(state$items_decided), isTRUE(state$model_accepted))

  # Card 3: a chat draft waits for Accept; nothing is applied until the names are.
  state$chat_last <- list(type = "draft", text = "A name.", target = "name:1", value = "Steady voters")
  session$flushReact()
  session$setInputs(draft_accept = 1)
  stopifnot(identical(state$names_draft$labels$Label[1], "Steady voters"), is.null(state$labels))
  session$setInputs(lab_1 = "Steady voters", lab_2 = "Beta", lab_3 = "Gamma", desc_1 = "", desc_2 = "", desc_3 = "")
  session$setInputs(accept = 1)
  seg_apply(state)
  sc_b = score_all(state)
  stopifnot(identical(state$labels$Label, c("Steady voters", "Beta", "Gamma")),
            identical(state$scored, sc_b$scored), identical(state$coverage, sc_b$coverage))
  cat("T2b-3. a chat draft name waits for Accept; the names field applied scores as score_all()\n")

  # Card 4: Add sets the variable and the hypothesis; the recode is refused
  #   by R on the replicates, then a passing one is held until Confirm, added
  #   with estimate_domain()'s estimates, and the three fields are emptied.
  session$setInputs(var = "estratosec", hyp = "Towns differ."); session$setInputs(add = 1)
  seg_apply(state)
  d_b = state$domain_draft
  sub_b = d_b$values$value[!d_b$values$nonresponse]
  stopifnot(identical(d_b$hypothesis, "Towns differ."), state$domains_examined == 1L)
  bad_b = rlang::set_names(as.list(c("Big", "big", sub_b[-(1:2)])), sub_b)
  stopifnot(length(field_set(state, APP_FIELDS, "recode", bad_b, by = "chat")) > 0,
            is.null(field_slot(state, "recode")$value))
  do.call(session$setInputs, rlang::set_names(as.list(sub_b), paste0("map_", seq_along(sub_b))))
  session$setInputs(check = 1)
  seg_apply(state)
  stopifnot(identical(field_slot(state, "recode")$status, "proposed"), is.null(state$domains))
  stopifnot(!length(field_confirm(state, APP_FIELDS, "recode")))
  # Twice, as the observer runs again when the recode empties the fields.
  seg_apply(state); seg_apply(state)
  spec_b = list(estratosec = list(source = "estratosec", kind = "map", map = rlang::set_names(sub_b, sub_b)))
  x_b = build_demo_frame(raw, spec_b, na)$estratosec
  e_b = estimate_domain(state$scored, state$score_design, x_b, "estratosec", 3L, state$cfg$weight)
  stopifnot(names(state$domains) == "estratosec", identical(state$domains$estratosec$dom, e_b$dom),
            identical(state$domains$estratosec$wald, e_b$wald), state$domains$estratosec$proposed_by == "analyst",
            is.null(field_value(state, "domain")), is.null(field_value(state, "hypothesis")),
            is.null(field_value(state, "recode")), is.null(state$domain_draft))
  cat("T2b-4. card 4: a recode R refuses is not written; a passing one waits for Confirm, then",
      "estimate_domain()'s estimates are added and the three fields emptied\n")
  st_b <<- state
})

# The shared chat on card 4, model stubbed: a hypothesis set in the analyst's
#   words, then a recode R refuses, sent back once with R's reasons, then not
#   filled. FACTS hold the values and nothing about segments, no standard error.
prompts_b = character(0)
replies_b = NULL
stub_b = function(prompt, system_prompt) { prompts_b <<- c(prompts_b, prompt); replies_b[[length(prompts_b)]] }
hyp_words = "I expect the coast to hold more of the first segment"
shiny::isolate(st_b$open_card <- "groups")
shiny::testServer(mod_chat_server, args = list(state = st_b, fields = APP_FIELDS, facts = tool_facts, ask = stub_b), {
  open_session_folder()
  replies_b <<- list(list(type = "set", text = "The variable.", field = "domain", value = "estratopri"),
                     list(type = "set", text = "Your words.", field = "hypothesis", value = hyp_words))
  session$setInputs(chat_user_input = "Compare by estratopri.")
  session$setInputs(chat_user_input = paste0(hyp_words, "."))
  seg_apply(state)
  d = state$domain_draft
  sub = d$values$value[!d$values$nonresponse]
  fail = rlang::set_names(as.list(c("", sub[-1])), sub)
  why = check_recode(fail, state)
  n0 = length(prompts_b)
  replies_b <<- c(replies_b, list(list(type = "set", text = "A grouping.", field = "recode", value = fail),
                                  list(type = "set", text = "Again.", field = "recode", value = fail)))
  session$setInputs(chat_user_input = "Group the regions.")
  stopifnot(identical(field_value(state, "hypothesis"), hyp_words), identical(d$variable, "estratopri"),
            length(why) > 0, length(prompts_b) == n0 + 2L, grepl(why[1], prompts_b[n0 + 2L], fixed = TRUE),
            is.null(field_slot(state, "recode")$value),
            grepl("VARIABLE BEING RECODED", prompts_b[n0 + 1L], fixed = TRUE),
            !grepl("SEGMENT [0-9]|standard error|\\| *se *\\|", prompts_b[n0 + 1L]))
  said = purrr::keep(state$chat_log, function(m) identical(m$who, "chat"))
  stopifnot(length(said) >= 4L, all(purrr::map_lgl(said, function(m) identical(m$shown, chat_markdown(m$text, m$note)))))
})
cat("T2b-5. shared chat, stubbed: the hypothesis set in the analyst's words; a recode R refuses",
    "goes back once with R's reasons and is not written; FACTS hold no segment or SE; every message is sent to shinychat escaped\n")

# The one writer of each slot the computing code reads: no other file assigns it.
slots_b = c("cfg", "search", "search_key", "dimension", "model", "model_key", "measure", "items_decided",
            "item_drops", "labels", "scored", "score_design", "domain_draft", "domains", "design_dat", "item_frame")
writers_b = purrr::map(slots_b, function(s) {
  hits = purrr::map(list.files("R", "[.]R$", full.names = TRUE), function(f)
    if (any(grepl(paste0("state\\$", s, " <-"), readLines(f, warn = FALSE)))) basename(f))
  unlist(hits)
})
stopifnot(all(purrr::map_lgl(writers_b, function(w) identical(w, "apply_svysegment.R"))))
cat("T2b-6. every slot the computing code reads is assigned only in R/apply_svysegment.R\n")

# ---- T8: the interview, four stages, each pressed on the strip's Approve -------------
# The whole app's server, as Connect runs it, with no key and no model call: the
#   fields are set as the chat or the hand route sets them, and every step runs
#   from the Approve under R's summary in the chat (chat-approve). Each Approve
#   must start its own step and no other, and give what the old button gave.
holds_all = function(state) purrr::map_lgl(names(SEG_STAGES), function(s) approval_holds(state, APP_FIELDS, s))
shiny::testServer(server, {
  session$flushReact()
  press = function() session$setInputs(`chat-approve` = stats::runif(1))
  summaries = function() purrr::keep(state$chat_log, function(m) identical(m$who, "tool") && startsWith(m$text %||% "", SUMMARY_HEAD))
  last_summary = function() utils::tail(summaries(), 1L)[[1]]$text
  said = function() utils::tail(state$chat_log, 1L)[[1]]$text
  ok_set = function(id, v, by = "analyst") stopifnot(!length(field_set(state, APP_FIELDS, id, v, by = by)))
  dat_now = function() analysis_dat(state)

  # The survey stage: the file, the details, the design, the battery, the counts.
  ok_set("data", demo_name)
  purrr::walk(c("survey", "population", "topic"), function(id) ok_set(id, SEG_NOT_GIVEN)); ok_set("question", SEG_NO_QUESTION)
  ok_set("design", doc_value); ok_set("battery", bat_value); ok_set("k_range", list(from = 2L, to = 3L))
  session$flushReact()
  s0 = last_summary()
  stopifnot(length(summaries()) == 1L, is.null(state$cfg), is.null(state$search), state$chat_calls %||% 0L == 0L,
            grepl("the survey and its design", s0, fixed = TRUE),
            grepl("a stratified jackknife over 84 sampling units in 3 strata", s0, fixed = TRUE),
            grepl("as the file documents it", s0, fixed = TRUE),
            grepl("Sample design: waiting for your Approve", s0, fixed = TRUE),
            !grepl("respondents qualify", s0, fixed = TRUE), !approval_holds(state, APP_FIELDS, "design"))
  # The design's own Approve: the design in use, nothing configured or searched.
  press(); session$flushReact()
  s1 = last_summary()
  stopifnot(approval_holds(state, APP_FIELDS, "design"), identical(field_slot(state, "design")$status, "confirmed"),
            identical(state$design_dat, dd), length(summaries()) == 2L, is.null(state$cfg), is.null(state$search),
            grepl("the battery and the search", s1, fixed = TRUE),
            grepl("1,516 of 1,604 respondents qualify", s1, fixed = TRUE),
            grepl("it fits from 2 to 3 segments, roughly", s1, fixed = TRUE),
            !approval_holds(state, APP_FIELDS, "survey"), state$chat_calls %||% 0L == 0L)
  cat("T8-1. the design has its own summary and Approve, R's, with no model call; then the battery, R's check,",
      "the counts and the time estimate; nothing is configured or searched before the survey's Approve\n")
  g1 = seg_file_guess(state)
  stopifnot(!startsWith(demo_name, "ECU_2023") ||
              (identical(g1$country, "Ecuador") && identical(g1$year, "2023") &&
                 grepl("is this the LAPOP AmericasBarometer 2023 survey, in Ecuador", ask_survey(state), fixed = TRUE)),
            grepl(APP_CLASSIFICATION, field_ask(field_by_id(APP_FIELDS, "classification"), state), fixed = TRUE),
            identical(seg_classification(state), APP_CLASSIFICATION))
  cat("T8-1b. R's questions offer a guess: the survey, year and country from the file's name; the office's marking\n")

  # Approve: the search, with Fit's calls; and nothing after it.
  press()
  old_cfg = shiny::isolate({ cf = build_cfg(state); cf$K_range = 2:3; cf })
  keep_names = setdiff(names(old_cfg), "out_dir")
  srch = search_sizes(state$cfg, dat_now())
  stopifnot(approval_holds(state, APP_FIELDS, "survey"), identical(field_slot(state, "design")$status, "confirmed"),
            identical(state$design_dat, dd), identical(state$item_frame, fr),
            identical(state$cfg[keep_names], old_cfg[keep_names]),
            identical(state$search$stats, srch$stats), identical(state$search$fits, srch$fits),
            identical(state$search_key, model_key(state$cfg, state$cfg$items, 0L, dat_now())),
            is.null(state$model), is.null(field_value(state, "k")),
            startsWith(said(), "Approved. The search fitted 2 to 3 segments"), grepl("recommend the number of segments", said(), fixed = TRUE))
  cat("T8-2. the survey's Approve confirms the design and the battery and runs the search, with the",
      "configuration the old Fit wrote and the search search_sizes() gives; nothing after it runs\n")

  # The count: Approve uses the fit (use_count()), and nothing after it.
  stopifnot(grepl("from 2 to 3", field_set(state, APP_FIELDS, "k", 5)))
  ok_set("k", 3, by = "chat")
  session$flushReact()
  stopifnot(is.null(state$model), grepl("Count to use: waiting for your Approve: 3", last_summary(), fixed = TRUE),
            grepl("At 3 segments: rank", last_summary(), fixed = TRUE))
  press()
  u8 = use_count(state$cfg, state$design_dat, state$item_frame, state$search, state$search_key, 3L)
  stopifnot(approval_holds(state, APP_FIELDS, "count"), identical(state$model, u8$model), identical(state$measure, u8$measure),
            state$dimension == 3L, is.null(state$items_decided), is.null(field_value(state, "keep_items")))
  cat("T8-3. the count's Approve applies k: the model and intervals are use_count()'s; the items wait\n")

  # P4c-2 through Approve: a design of another kind, once proposed, clears the intervals
  #   and keeps the search and ends the approvals; once approved, the configuration is
  #   written again and the search, unchanged by a design, is kept and not run again.
  search_before = state$search
  int_value = list(kind = "interviewer", quota = "no", id = "idnum", interviewer = "upm", weight = "wt")
  ok_set("design", int_value)
  session$flushReact()
  stopifnot(is.null(state$measure), is.null(state$cfg), is.null(state$design_dat), identical(state$search, search_before),
            identical(state$ws_cleared$c1, "the design changed on its card"), !any(holds_all(state)),
            grepl("delete-one-interviewer jackknife over 84 interviewers", last_summary(), fixed = TRUE))
  press()
  stopifnot(approval_holds(state, APP_FIELDS, "survey"), state$design_kind == "interviewer",
            identical(state$cfg$design_kind, "interviewer"), is.null(state$measure), is.null(field_value(state, "k")),
            state$design_checks$value[state$design_checks$check == "Degrees of freedom"] == "83",
            identical(state$search, search_before), grepl("was not run again", said(), fixed = TRUE))
  cat("P4c-2. through Approve: a design of another kind, once proposed, clears the intervals, keeps the search and",
      "ends the approvals; once approved, the configuration is written again and the search is kept, not rerun\n")
  ok_set("design", doc_value); session$flushReact(); press()
  stopifnot(identical(state$design_dat, dd), identical(state$search, search_before))
  ok_set("k", 3); session$flushReact(); press()
  stopifnot(identical(state$measure, u8$measure))

  # The items: a refit, through Approve, gives the old Refit's item frame, empties the
  #   search, and the survey waits for its Approve again, which runs the search on the
  #   items kept.
  drop8 = state$cfg$items[1]
  ok_set("drop_reason", "A test removal.")
  ok_set("keep_items", setdiff(state$cfg$items, drop8))
  session$flushReact()
  stopifnot(grepl(paste0("Dropped: ", drop8, ", because: A test removal."), last_summary(), fixed = TRUE),
            identical(state$cfg$items, fr$items))
  press()
  session$flushReact()
  old_fr8 = build_item_frame(raw, rlang::set_names(setdiff(fr$items, drop8), setdiff(fr$items, drop8)),
                             na_codes = na, complete_cases = TRUE)
  stopifnot(identical(state$item_frame, old_fr8), identical(state$cfg$items, setdiff(fr$items, drop8)),
            is.null(state$search), is.null(state$model), NROW(state$item_drops) == 1L,
            identical(field_slot(state, "battery")$by, "R"), !approval_holds(state, APP_FIELDS, "survey"),
            grepl("Changed: [^.]*battery", last_summary()))
  press()
  srch5 = search_sizes(state$cfg, dat_now())
  stopifnot(approval_holds(state, APP_FIELDS, "survey"), identical(state$search$stats, srch5$stats))
  ok_set("k", 3); session$flushReact(); press()
  stopifnot(grepl("The one round of removal has been used", field_set(state, APP_FIELDS, "keep_items", state$cfg$items[-1])))
  ok_set("keep_items", state$cfg$items); session$flushReact()
  stopifnot(is.null(state$items_decided))
  press()
  stopifnot(approval_holds(state, APP_FIELDS, "items"), isTRUE(state$items_decided), isTRUE(state$model_accepted),
            is.null(field_value(state, "names")))
  cat("T8-4. the items' Approve: a refit gives the old Refit's item frame and empties the search, the survey's",
      "Approve then runs it on the items kept; keeping every item accepts the model; the names wait\n")

  # The groups: the report waits for their Approve; a recode, approved, is the domain
  #   estimate_domain() gives, and the three fields are emptied for the next one.
  ok_set("names", rlang::set_names(as.list(c("Steady voters", "Beta", "Gamma")), 1:3))
  ok_set("classification", "UNCLASSIFIED//TEST USE")
  session$flushReact()
  stopifnot(!seg_step_ok(state, "groups"), grepl("Segment names: 1. Steady voters; 2. Beta; 3. Gamma", last_summary(), fixed = TRUE))
  press()
  stopifnot(seg_step_ok(state, "groups"), all(holds_all(state)), is.null(state$domains))
  ok_set("domain", "estratosec"); ok_set("hypothesis", "Towns differ.")
  session$flushReact()
  d8 = state$domain_draft
  sub8 = d8$values$value[!d8$values$nonresponse]
  ok_set("recode", rlang::set_names(as.list(sub8), sub8))
  session$flushReact()
  stopifnot(is.null(state$domains), !seg_step_ok(state, "groups"),
            grepl("Hypothesis: Towns differ.", last_summary(), fixed = TRUE),
            grepl("Recode: waiting for your Approve", last_summary(), fixed = TRUE))
  n_sum8 = length(summaries())
  press()
  session$flushReact()
  x8 = build_demo_frame(raw, list(estratosec = list(source = "estratosec", kind = "map", map = rlang::set_names(sub8, sub8))), na)$estratosec
  e8 = estimate_domain(state$scored, state$score_design, x8, "estratosec", 3L, state$cfg$weight)
  # The recode's own step emptied the three fields; that is part of the analyst's Approve (T8 fix):
  #   the report is available at once, with no second Approve and no new summary, and the estimates
  #   are estimate_domain()'s.
  dom8 = state$domains
  stopifnot(names(state$domains) == "estratosec", identical(state$domains$estratosec$dom, e8$dom),
            identical(state$domains$estratosec$wald, e8$wald), is.null(field_value(state, "domain")),
            is.null(field_value(state, "recode")), is.null(field_value(state, "hypothesis")),
            seg_step_ok(state, "groups"), all(holds_all(state)), isTRUE(state$seg_report_ok),
            length(summaries()) == n_sum8, startsWith(said(), "Approved. The comparison by"))
  # A later change still ends the approval; set back, it holds again, and the estimates are as they were.
  ok_set("domain", "estratopri")
  session$flushReact()
  changed8 = !seg_step_ok(state, "groups") && !isTRUE(state$seg_report_ok)
  field_clear(state, APP_FIELDS, "domain", "a test")
  session$flushReact()
  stopifnot(changed8, seg_step_ok(state, "groups"), all(holds_all(state)), identical(state$domains, dom8))
  cat("T8-5. the groups' Approve unlocks the report; with a recode it adds estimate_domain()'s estimates and empties",
      "the three fields, and the report is available with no second Approve; a later change still ends the approval\n")

  # A change in an early stage ends every later approval; approved again, the search is kept.
  ok_set("notes", "For the board.")
  session$flushReact()
  stopifnot(!any(holds_all(state)), !seg_step_ok(state, "groups"), grepl("Added: [^.]*anything else the names should reflect", last_summary()))
  search_before = state$search
  press()
  stopifnot(all(holds_all(state)), identical(state$search, search_before), names(state$domains) == "estratosec")
  cat("T8-6. a change in the survey ends every later approval; its Approve brings them back and does not rerun the search\n")

  # Start over: R's question, then the strip's Start over; every field and approval empty,
  #   the results emptied through svysegment's own path, each card saying why.
  session$setInputs(`chat-restart` = 1)
  stopifnot(identical(said(), RESTART_ASK), !is.null(state$measure))
  session$setInputs(`chat-restart_yes` = 1)
  stopifnot(all(purrr::map_lgl(state$fields, function(s) identical(s$status, "empty"))), !any(holds_all(state)),
            identical(state$restarts, 1L), is.null(state$cfg), is.null(state$measure), is.null(state$scored), is.null(state$domains),
            identical(state$ws_cleared$c4, "you started over"), identical(state$ws_cleared$c1, "you started over"),
            is.null(state$domain_reads), is.null(state$prose_reviewed))
  cat("T8-7. start over: every field and approval empty; the results emptied through the existing path, each card saying",
      "it was cleared because you started over\n")

  # T8-8. What was on the page stays, as display text only: under each card, marked stale,
  #   and as the earlier report, marked as earlier, offered beside the new one.
  bf = state$before_restart
  drawn = function(id) paste(as.character(output[[id]]$html), collapse = "")
  dl = tryCatch(output$`workspace-report_before`, error = function(e) NULL)
  dl_html = paste(readLines(if (is.character(dl) && length(dl) == 1L && file.exists(dl)) dl else bf$report, warn = FALSE), collapse = "\n")
  stopifnot(identical(names(bf$cards), c("c1", "c2", "c3", "c4")), file.exists(bf$report),
            all(purrr::map_lgl(paste0("workspace-before_", names(bf$cards)), function(id)
              grepl("Stale.", drawn(id), fixed = TRUE) && grepl(SEG_BEFORE_LINE, drawn(id), fixed = TRUE))),
            grepl("data:image/png;base64,", bf$cards$c1, fixed = TRUE), grepl("Steady voters", bf$cards$c3, fixed = TRUE),
            grepl("Earlier results, from before you started over", dl_html, fixed = TRUE),
            grepl("Every step in it had been approved when you started over.", dl_html, fixed = TRUE),
            grepl("estratosec", dl_html, fixed = TRUE), grepl("Steady voters", dl_html, fixed = TRUE),
            grepl("UNCLASSIFIED//TEST USE", dl_html, fixed = TRUE),
            grepl("Earlier report", drawn("workspace-download_before"), fixed = TRUE))
  cat("T8-8. after a start over each card shows what it held, marked stale, and the earlier report, marked as",
      "earlier, is a download of its own", if (is.character(dl) && length(dl) == 1L) "(read through its download)" else "(read from its file)", "\n")

  # T8-9. Nothing computes from the stored copy: the same survey approved again runs a new
  #   search identical to the first one in T8-2 (from an empty session), and each card's
  #   stale panel goes when its own result is back.
  ok_set("data", demo_name)
  purrr::walk(c("survey", "population", "topic"), function(id) ok_set(id, SEG_NOT_GIVEN)); ok_set("question", SEG_NO_QUESTION)
  ok_set("design", doc_value); ok_set("battery", bat_value); ok_set("k_range", list(from = 2L, to = 3L))
  session$flushReact()
  press(); session$flushReact(); press()
  stopifnot(identical(state$search$stats, srch$stats), identical(state$search$fits, srch$fits),
            !nzchar(drawn("workspace-before_c1")), grepl("Stale.", drawn("workspace-before_c2"), fixed = TRUE))
  ok_set("k", 3); session$flushReact(); press()
  stopifnot(identical(state$measure, u8$measure), identical(state$model, u8$model), !nzchar(drawn("workspace-before_c2")),
            grepl("Stale.", drawn("workspace-before_c4"), fixed = TRUE))
  readers = purrr::keep(c(list.files("R", "[.]R$", full.names = TRUE), "app.R"), function(f)
    any(grepl("before_restart", readLines(f, warn = FALSE), fixed = TRUE)))
  stopifnot(setequal(basename(readers), c("interview_svysegment.R", "ui_workspace.R")))
  cat("T8-9. after the start over a new search and count are identical to a fresh run's; each stale panel goes when",
      "its card has a result again; only the start over and the cards' display read the stored copy\n")
})

# 8. The app object builds the way Connect loads it. Last of the quick checks:
#   it re-runs app.R, which resets the work folder.
stopifnot(inherits(shiny::shinyAppDir("."), "shiny.appobj"))
cat("P2-8. shiny::shinyAppDir('.') builds\n")

cfg_full = purrr::list_modify(cfg,
  n_starts = WISE_FIXED$n_starts, n_short = WISE_FIXED$n_short,
  n_keep = WISE_FIXED$n_keep, K_range = WISE_FIXED$K_range)

t_full = system.time(res_full <- search_sizes(cfg_full, dat))
print(as.data.frame(dplyr::select(res_full$stats, K, loglik, BIC, AIC, converged)))
cat(sprintf("FULL search (%d starts, n_short %d, n_keep %d, K %s): %.1f s (%.1f min)\n",
            cfg_full$n_starts, cfg_full$n_short, cfg_full$n_keep,
            paste(range(cfg_full$K_range), collapse = ":"),
            t_full[["elapsed"]], t_full[["elapsed"]] / 60))

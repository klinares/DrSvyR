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

cfg_full = purrr::list_modify(cfg,
  n_starts = WISE_FIXED$n_starts, n_short = WISE_FIXED$n_short,
  n_keep = WISE_FIXED$n_keep, K_range = WISE_FIXED$K_range)

t_full = system.time(res_full <- search_sizes(cfg_full, dat))
print(as.data.frame(dplyr::select(res_full$stats, K, loglik, BIC, AIC, converged)))
cat(sprintf("FULL search (%d starts, n_short %d, n_keep %d, K %s): %.1f s (%.1f min)\n",
            cfg_full$n_starts, cfg_full$n_short, cfg_full$n_keep,
            paste(range(cfg_full$K_range), collapse = ":"),
            t_full[["elapsed"]], t_full[["elapsed"]] / 60))

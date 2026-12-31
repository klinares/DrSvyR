# Writes tests/reference_phase1.rds. Run ONCE, on the code before Phase 1, from
#   inside svysegment/:  Rscript --no-init-file tests/reference_phase1_make.R
# tests/smoke.R recomputes the same objects through the same calls and checks
#   they are identical. Kept for the record of what was called.

app = source("app.R")$value

raw = read_survey(demo_survey_path())
map = c(id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
items = c("pol1", "anestg", "soct2", "idio2", "sd2new2", "sd5new2")

# Design screen: build_design_frame(), design_checks().
dd = build_design_frame(raw, map)
checks = design_checks(dd)

# Items screen: build_item_frame() with the codes it detects, all ticked.
na = detect_na_codes(raw, items)$code
fr = build_item_frame(raw, rlang::set_names(items, items), na_codes = na)

# The configuration's design columns, as build_cfg() names them, and the small
#   fit settings of the smoke test at one size.
cfg = list(items = fr$items, cats = fr$cats, strata = "strata", psu = "psu",
           weight = "wt", id = "id", seed = WISE_FIXED$seed, n_starts = 40L,
           n_short = 30L, n_keep = 8L, K_range = 3L, min_items = fr$min_items)

# Search and Model screens: the fit frame, search_sizes(), then the variance
#   step: build_rep_design() on the whole frame and measurement_se() on the
#   in-analysis rows.
dat = dplyr::bind_cols(dd, fr$item_dat)[fr$in_analysis, ]
fit = search_sizes(cfg, dat)$fits[["3"]]
full = dplyr::bind_cols(dd, fr$item_dat)
des = build_rep_design(full, cfg)
ms = measurement_se(cfg, dat, fit, des$rep_des, fr$in_analysis)

ref = list(
  design_frame = dd,
  design_checks = checks,
  degf = survey::degf(des$rep_des),
  scale = des$rep_des$scale,
  rscales = des$rep_des$rscales,
  measure = ms)

saveRDS(ref, "tests/reference_phase1.rds")
cat("saved tests/reference_phase1.rds: degf", ref$degf, " replicates",
    ms$replicates, " failed", ms$failed, "\n")

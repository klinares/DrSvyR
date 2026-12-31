# Writes tests/reference_phase2.rds. Run ONCE, on the code at the end of Phase 1,
#   from inside svysegment/:  Rscript --no-init-file tests/reference_phase2_make.R
# tests/smoke.R recomputes the same objects through the Workspace's functions
#   and checks they are identical.

app = source("app.R")$value

raw = read_survey(demo_survey_path())
map = c(id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
items = c("pol1", "anestg", "soct2", "idio2", "sd2new2", "sd5new2")
dd = build_design_frame(raw, map)
na = detect_na_codes(raw, items)$code
fr = build_item_frame(raw, rlang::set_names(items, items), na_codes = na)

# Two domains through the recode functions: a labelled variable mapped onto
#   itself, and age cut into bands.
lv = observed_levels(raw, "estratosec", na)
specs = list(
  estratosec = list(source = "estratosec", kind = "map",
                    map = rlang::set_names(lv$source_label, lv$source_label),
                    reference = lv$source_label[1], label = "Municipality size"),
  q2 = list(source = "q2", kind = "cut", breaks = c(-Inf, 29, 44, 59, Inf),
            labels = c("16-29", "30-44", "45-59", "60+"), reference = "16-29",
            label = "Age"))
demo = build_demo_frame(raw, specs, na)

cfg = list(items = fr$items, cats = fr$cats, aux = names(demo),
           aux_labels = c(estratosec = "Municipality size", q2 = "Age"),
           strata = "strata", psu = "psu", weight = "wt", id = "id",
           seed = WISE_FIXED$seed, n_starts = 40L, n_short = 30L, n_keep = 8L,
           K_range = 2:4, min_items = fr$min_items)

# Search, then the chosen size from the search (Model screen), then intervals.
dat = dplyr::bind_cols(dd, fr$item_dat)[fr$in_analysis, ]
search = search_sizes(cfg, dat)
fit = search$fits[["3"]]
full = dplyr::bind_cols(dd, fr$item_dat)
des = build_rep_design(full, cfg)
ms = measurement_se(cfg, dat, fit, des$rep_des, fr$in_analysis)

state = list(cfg = cfg, item_frame = fr, design_dat = dd, demo_dat = demo,
             model = list(fit = fit), measure = ms, dimension = 3L)

# Names step evidence (no model call).
evidence = purrr::map(1:3, function(k) segment_evidence(state, k))

# Scoring tab, then the Results tab.
sc = score_respondents(state)
sdes = build_rep_design(sc, cfg)
sdes$keep = !is.na(sc$segment)
state$scored = sc
state$score_design = sdes
doms = domain_estimates(state)
marg = domain_marginals(sc, cfg$aux, sdes$rep_des, sdes$keep)

ref = list(search_stats = search$stats, fit = fit[c("pi", "rho", "ll")],
           measure = ms, evidence = evidence, coverage = score_coverage(sc),
           dom = doms$dom, wald = doms$wald, marg = marg)
saveRDS(ref, "tests/reference_phase2.rds")
cat("saved tests/reference_phase2.rds\n")
print(dplyr::count(doms$dom, variable, level))

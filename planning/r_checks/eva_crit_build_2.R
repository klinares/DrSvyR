# eva_crit_build_2: profile size under page 20 section 6's fields, and time and memory of design-based rates. Simulated data only.
suppressPackageStartupMessages({library(purrr); library(survey); library(jsonlite)})
say <- function(...) cat(..., "\n")
say("== A. profile size with every field of section 6 (invented values) ==")
entry <- list(entry_id = "Q017.item_nonresponse.dont_know.all", question_id = "Q017", variable = "household_income_band", indicator = "item_nonresponse@1", part = "dont_know",
  group = NA, status = "computed_with_caveat", reasons = c("few_clusters", "imputation_not_known"), value = 0.0312498123, se = 0.00412345678, low = 0.0236123456, high = 0.0405123456, df = 14,
  cases_asked = 1240, cases_left_out = 12, eligibility_unknown = 4, lowest_rate = 0.0311, highest_rate = 0.0344, universe_state = "rule",
  sentence = "3.1% of those asked gave no answer (don't know). Few clusters: the standard error is itself uncertain. It is not known whether this column was imputed.")
flag <- list(question_id = "Q017", flag = "Unfamiliar or technical words", main_sign = "item_nonresponse", support = "Supported", comparison_count = 24, at_least_as_high = 3, reading = "does_not_stand_out", wording_fielded = "not_known")
walk(list(c(q = 50, parts = 4), c(q = 100, parts = 4), c(q = 200, parts = 3), c(q = 200, parts = 4)), \(s) {
  prof <- list(kind = "quality_profile", contents = list(entries = rep(list(entry), s[["q"]] * s[["parts"]]), flags = rep(list(flag), s[["q"]] / 2)))
  f <- tempfile(); write_json(prof, f, auto_unbox = TRUE, na = "null", digits = NA); a <- file.size(f); write_json(prof, f, auto_unbox = TRUE, na = "null", digits = NA, pretty = TRUE)
  say("questions", s[["q"]], "entries", s[["q"]] * s[["parts"]], ": compact", round(a / 1024), "KB; pretty", round(file.size(f) / 1024), "KB; cap 1024 KB") })
say("\n== B. time for design-based rates at page 19's row limit ==")
set.seed(1); run <- function(n, nq = 3) {
  d <- data.frame(st = rep_len(1:50, n), psu = rep_len(1:2000, n), w = runif(n, .5, 2), matrix(rbinom(n * 200, 1, .03), n, 200))
  g <- gc(reset = TRUE); t0 <- system.time(des <- svydesign(id = ~psu, strata = ~st, weights = ~w, data = d, nest = TRUE))[["elapsed"]]
  t1 <- system.time(walk(seq_len(nq), \(i) { m <- svymean(as.formula(paste0("~X", i)), des); degf(des) }))[["elapsed"]] / nq
  t2 <- system.time(walk(seq_len(nq), \(i) { s <- subset(des, X200 == 0); svymean(as.formula(paste0("~X", i)), s); degf(s) }))[["elapsed"]] / nq
  g2 <- gc(); say("rows", n, "columns 203: design", round(t0, 1), "s; one rate", round(t1, 2), "s; one rate on a universe subset", round(t2, 2), "s; 800 rates on subsets", round(800 * t2 / 60, 1), "min; peak R memory", round(sum(g2[, 6])), "MB") }
walk(c(50000, 200000), run)

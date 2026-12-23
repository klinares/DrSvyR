# eva_crit_build_3: the same as build_2 part B at 500,000 rows; profile size under page 20 section 6's fields, and time and memory of design-based rates. Simulated data only.
suppressPackageStartupMessages({library(purrr); library(survey); library(jsonlite)})
say <- function(...) cat(..., "\n")
say("\n== B. time for design-based rates at page 19's row limit ==")
set.seed(1); run <- function(n, nq = 3) {
  d <- data.frame(st = rep_len(1:50, n), psu = rep_len(1:2000, n), w = runif(n, .5, 2), matrix(rbinom(n * 200, 1, .03), n, 200))
  g <- gc(reset = TRUE); t0 <- system.time(des <- svydesign(id = ~psu, strata = ~st, weights = ~w, data = d, nest = TRUE))[["elapsed"]]
  t1 <- system.time(walk(seq_len(nq), \(i) { m <- svymean(as.formula(paste0("~X", i)), des); degf(des) }))[["elapsed"]] / nq
  t2 <- system.time(walk(seq_len(nq), \(i) { s <- subset(des, X200 == 0); svymean(as.formula(paste0("~X", i)), s); degf(s) }))[["elapsed"]] / nq
  g2 <- gc(); say("rows", n, "columns 203: design", round(t0, 1), "s; one rate", round(t1, 2), "s; one rate on a universe subset", round(t2, 2), "s; 800 rates on subsets", round(800 * t2 / 60, 1), "min; peak R memory", round(sum(g2[, 6])), "MB") }
walk(500000, run)

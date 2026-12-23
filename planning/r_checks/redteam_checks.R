# Free local checks of the red-team findings. No model call, no network.
suppressPackageStartupMessages({
  library(tidyverse)
  library(survey)
})
data(api)

say <- function(...) cat(..., "\n", sep = "")
try_msg <- function(expr) tryCatch({ force(expr); "no error" }, error = function(e) paste("ERROR:", conditionMessage(e)),
                                   warning = function(w) paste("WARNING:", conditionMessage(w)))

say("== 1. Weights: missing and zero ==")
d_na <- apistrat |> mutate(pw = replace(pw, 1, NA_real_))
say("NA weight   -> ", try_msg(svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = d_na)))
d_zero <- apistrat |> mutate(pw = replace(pw, 1, 0))
say("zero weight -> ", try_msg(svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = d_zero)))
d_neg <- apistrat |> mutate(pw = replace(pw, 1, -1))
say("negative    -> ", try_msg(svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = d_neg)))

say("\n== 2. PSU codes repeated across strata, no nest ==")
d_nest <- tibble(strat = rep(1:3, each = 4), psu = rep(c(1, 1, 2, 2), 3), w = 10, y = seq_len(12))
say("nest missing -> ", try_msg(svydesign(ids = ~psu, strata = ~strat, weights = ~w, data = d_nest)))
say("nest = TRUE  -> ", try_msg(svydesign(ids = ~psu, strata = ~strat, weights = ~w, data = d_nest, nest = TRUE)))
say("degf with 2 PSUs in each of 3 strata: ", degf(svydesign(ids = ~psu, strata = ~strat, weights = ~w, data = d_nest, nest = TRUE)))

say("\n== 2b. A stratum with one PSU ==")
d_lone <- tibble(strat = c(1, 1, 2, 2, 3), psu = c(1, 2, 1, 2, 1), w = 10, y = c(3, 5, 4, 8, 6))
say("svydesign -> ", try_msg(svydesign(ids = ~psu, strata = ~strat, weights = ~w, data = d_lone, nest = TRUE)))
des_lone <- svydesign(ids = ~psu, strata = ~strat, weights = ~w, data = d_lone, nest = TRUE)
say("svymean, default option (survey.lonely.psu = ", getOption("survey.lonely.psu"), ") -> ", try_msg(svymean(~y, des_lone)))

say("\n== 3. svyciprop with zero events ==")
des <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat)
say("cases with api00 > 900: ", sum(apistrat$api00 > 900))
ci_text <- function(method) {
  tryCatch(paste("interval", paste(format(as.numeric(attr(svyciprop(~I(api00 > 900), des, method = method), "ci"))), collapse = " to ")),
           error = function(e) paste("ERROR:", conditionMessage(e)),
           warning = function(w) paste("WARNING:", conditionMessage(w)))
}
say("logit -> ", ci_text("logit"))
say("beta  -> ", ci_text("beta"))

say("\n== 4. Smallest difference a paired exam can detect (exact McNemar, two-sided 0.05, power 0.80) ==")
# n items answered by both systems; psi = share of items where the two disagree; delta = p10 - p01.
# The exact two-sided test at one half is symmetric: with k disagreements it rejects when the smaller count is at most
#   crit(k), the largest c with 2 * P(X <= c) <= 0.05. All of it is vectorised over k.
crit <- function(k) qbinom(0.025, k, 0.5) - (pbinom(qbinom(0.025, k, 0.5), k, 0.5) > 0.025)
power_mcnemar <- function(n, psi, delta) {
  p_win <- (psi + delta) / (2 * psi)
  k <- 1:n
  cc <- crit(k)
  rej <- if_else(cc < 0, 0, pbinom(cc, k, p_win) + pbinom(k - cc - 1, k, p_win, lower.tail = FALSE))
  sum(dbinom(k, n, psi) * rej)
}
mdd <- function(n, psi) {
  grid <- seq(0.01, psi, by = 0.01)
  pw <- map_dbl(grid, function(dl) power_mcnemar(n, psi, dl))
  ok <- grid[pw >= 0.80]
  if (length(ok)) min(ok) else NA_real_
}
grid <- expand_grid(n = c(24, 40, 50, 100, 200), psi = c(0.10, 0.20, 0.30))
res <- grid |> mutate(mdd = map2_dbl(n, psi, mdd))
print(res |> pivot_wider(names_from = psi, values_from = mdd, names_prefix = "disagree_"), n = 20)
say("NA means no difference is detectable at 80% power even if every disagreement favours one side.")

say("\n== 5. Your own eval answers: how the judge's counts are spread ==")
f <- "D:/repos/DrSvyR/SurvAI_Expert/tests/eval_answers.csv"
if (file.exists(f)) {
  ea <- readr::read_csv(f, show_col_types = FALSE, progress = FALSE)
  say("rows: ", nrow(ea), "; columns: ", paste(names(ea), collapse = ", "))
  num <- ea |> select(where(is.numeric))
  print(num |> summarise(across(everything(), list(mean = ~ mean(.x, na.rm = TRUE), sd = ~ sd(.x, na.rm = TRUE)))) |>
          pivot_longer(everything()) |> mutate(value = round(value, 3)), n = 60)
  chr <- ea |> select(where(is.character))
  keep <- names(chr)[map_lgl(chr, function(x) n_distinct(x) <= 8)]
  walk(keep, function(nm) { say("-- ", nm); print(table(chr[[nm]], useNA = "ifany")) })
} else say("file not found")

say("\n== 6. Shelf audit: how sure a sample of n passages makes you ==")
audit <- expand_grid(n = c(25, 40, 60, 100), right = c(0.80, 0.90, 0.95)) |>
  mutate(x = round(n * right),
         lower90 = map2_dbl(x, n, function(x, n) binom.test(x, n, conf.level = 0.90)$conf.int[1]),
         upper90 = map2_dbl(x, n, function(x, n) binom.test(x, n, conf.level = 0.90)$conf.int[2])) |>
  mutate(across(c(lower90, upper90), ~ round(.x, 3)))
print(audit, n = 20)

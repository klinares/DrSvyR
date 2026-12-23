# eva_02: the central risk of page 20. Flags are handed out AT RANDOM to 25 real items (psych::bfi, public),
# so no flag can be right. How often does "the data agree with the flag"? Aggregates only.
suppressPackageStartupMessages({library(dplyr); library(purrr); library(tibble)})
say <- function(...) cat(..., "\n")
data(bfi, package = "psych")
X <- as.matrix(bfi[, 1:25]); n <- nrow(X); J <- ncol(X); set.seed(20)
sym <- list(
  no_answer = is.na(X) * 1,                              # item nonresponse, first version
  middle    = (X %in% 3:4 & !is.na(X)) * 1,              # the two middle options of six; not in the first version
  extreme   = (X %in% c(1, 6) & !is.na(X)) * 1)          # the two end options; not in the first version
sym <- map(sym, \(m) matrix(m, n, J, dimnames = dimnames(X)))
iwalk(sym, \(m, s) say(s, "rate by item, %: min", round(100 * min(colMeans(m)), 2), "median", round(100 * median(colMeans(m)), 2),
                       "max", round(100 * max(colMeans(m)), 2)))
# spread between items beyond respondent-sampling noise, on the logit scale
r0 <- colMeans(sym$no_answer); r1 <- (colSums(sym$no_answer) + .5) / (n + 1)
say("no_answer logit SD between items, raw:", round(sd(qlogis(r1)), 3), " expected from sampling alone:", round(sqrt(mean(1 / (n * r1 * (1 - r1)))), 3))
# respondent-level paired test: flagged item(s) minus the mean of the unflagged, one value per respondent
p_up <- function(m, f) { d <- rowMeans(m[, f, drop = FALSE]) - rowMeans(m[, -f, drop = FALSE])
  2 * pnorm(-abs(mean(d) / (sd(d) / sqrt(n)))) * sign(mean(d)) }    # sign carries direction; |p| two-sided
hit <- function(p, a) p > 0 & p <= a
say("\n-- one flagged item against the other 24: every item takes its turn --")
one <- map(sym, \(m) map_dbl(seq_len(J), \(j) p_up(m, j)))
iwalk(one, \(p, s) say(s, ": different either way p<.05", sum(abs(p) <= .05), "of 25; higher, as a flag predicts,", sum(hit(p, .05)),
                       "; after Bonferroni for 25:", sum(hit(p, .05 / 25))))
any3 <- pmap_lgl(one, \(no_answer, middle, extreme) any(hit(c(no_answer, middle, extreme), .05)))
say("any of the three symptoms higher p<.05:", sum(any3), "of 25; with Bonferroni for 75 tests:",
    sum(pmap_lgl(one, \(no_answer, middle, extreme) any(hit(c(no_answer, middle, extreme), .05 / 75)))))
say("\n-- item-level rule: flagged item must rank in the top 5% of itself plus its comparison items --")
rank_p <- function(r, j) (1 + sum(r[-j] >= r[j])) / length(r)
iwalk(sym, \(m, s) say(s, ": stand out", sum(map_dbl(seq_len(J), \(j) rank_p(colMeans(m), j)) <= .05), "of 25"))
say("\n-- 5 flags at random, flagged set against unflagged set, 4000 draws --")
draws <- map(1:4000, \(i) sample(J, 5))
iwalk(sym, \(m, s) { p <- map_dbl(draws, \(f) p_up(m, f))
  say(s, ": 'agrees' (higher, p<.05)", round(100 * mean(hit(p, .05)), 1), "%; 'contradicts' (lower)", round(100 * mean(p < 0 & abs(p) <= .05), 1),
      "%; agrees at p<.01", round(100 * mean(hit(p, .01)), 1), "%") })
p3 <- map(sym, \(m) map_dbl(draws, \(f) p_up(m, f)))
say("any of three symptoms agrees:", round(100 * mean(pmap_lgl(p3, \(no_answer, middle, extreme) any(hit(c(no_answer, middle, extreme), .05)))), 1), "%")
say("same with Bonferroni over the three:", round(100 * mean(pmap_lgl(p3, \(no_answer, middle, extreme) any(hit(c(no_answer, middle, extreme), .05 / 3)))), 1), "%")

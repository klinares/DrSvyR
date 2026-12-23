# eva_04: false alarms with and without the control. DATA ARE SIMULATED. Only the size of the person effect
# and one of the three item spreads lean on a public file (psych::bfi). No real respondent is used.
suppressPackageStartupMessages({library(purrr); library(dplyr); library(tibble)})
data(bfi, package = "psych"); X <- is.na(as.matrix(bfi[, 1:25])); n0 <- nrow(X); k <- colSums(X); r <- (k / n0)[k > 0]
cat("bfi, 24 items with any missing: logit SD raw", round(sd(qlogis(r)), 2), " after removing sampling noise",
    round(sqrt(max(0, var(qlogis(r)) - mean(1 / (n0 * r * (1 - r))))), 2), "\n")
rm(X)
one_file <- function(n, J, nf, sd_item, shift = 0, shape = "normal", base = .03, sd_person = 1) {
  f <- seq_len(nf)                                                   # which items carry a flag; items are exchangeable
  e <- if (shape == "normal") rnorm(J, 0, sd_item) else sd_item * (rexp(J) - 1)
  e[f] <- e[f] + shift; u <- rnorm(n, 0, sd_person)
  y <- matrix(rbinom(n * J, 1, plogis(outer(u, qlogis(base) + e, `+`))), n, J)
  rt <- colMeans(y); un <- rowMeans(y[, -f, drop = FALSE])
  z <- map_dbl(f, \(j) { d <- y[, j] - un; s <- sd(d); if (s == 0) 0 else mean(d) / (s / sqrt(n)) })
  m <- J - nf; rp <- map_dbl(f, \(j) (1 + sum(rt[-f] >= rt[j])) / (m + 1))
  lg <- qlogis((colSums(y) + .5) / (n + 1)); tt <- (lg[f] - mean(lg[-f])) / (sd(lg[-f]) * sqrt(1 + 1 / m))
  ds <- rowMeans(y[, f, drop = FALSE]) - un; zs <- mean(ds) / (sd(ds) / sqrt(n))
  list(naive = z > qnorm(.975), bonf = z > qnorm(1 - .025 / nf), rank = rp <= .05, tpred = tt > qt(1 - .05 / nf, m - 1), set = zs > qnorm(.975))
}
study <- function(R, ...) { a <- map(seq_len(R), \(i) one_file(...)); nm <- c("naive", "bonf", "rank", "tpred")
  per <- map_dbl(nm, \(w) mean(map_dbl(a, \(x) mean(x[[w]])))); any <- map_dbl(nm, \(w) mean(map_lgl(a, \(x) any(x[[w]]))))
  c(setNames(per, paste0(nm, "_flag")), setNames(any, paste0(nm, "_file")), set = mean(map_lgl(a, "set"))) }
show <- function(label, v) cat(sprintf("%-46s", label), paste0(names(v), " ", sprintf("%.1f", 100 * v), collapse = " | "), "\n")
set.seed(2026)
cat("\nPer flag and per file, % 'higher than unflagged'. 1000 respondents, 40 questions, 8 flagged at random. No flag is right.\n")
walk(c(0, .35, .7, 1), \(s) show(paste("item spread (logit SD)", s), study(1000, 1000, 40, 8, s)))
show("spread .7, skewed items", study(1000, 1000, 40, 8, .7, shape = "skew"))
show("spread .7, 5000 respondents", study(400, 5000, 40, 8, .7))
show("spread .7, 200 respondents", study(1000, 200, 40, 8, .7))
show("spread .7, 27 questions (19 unflagged)", study(1000, 1000, 27, 8, .7))
cat("\nThe flags are right, or the flagged questions are harder for another reason: the tool sees the same thing.\n")
walk(c(log(2), log(3), log(5)), \(d) show(paste("spread .7, odds of no answer times", round(exp(d))), study(1000, 1000, 40, 8, .7, shift = d)))
cat("\nSeveral symptoms per flag, item-level rule, independent symptoms, spread .7: % of flags with any hit\n")
three <- map_dbl(1:600, \(i) mean(one_file(1000, 40, 8, .7)$rank | one_file(1000, 40, 8, .7)$rank | one_file(1000, 40, 8, .7)$rank))
cat("three symptoms:", round(100 * mean(three), 1), "\n")
cat("smallest number of comparison questions for a 1-in-20 rule:", detect(1:100, \(m) 1 / (m + 1) <= .05), "; to hold 5% over 8 flags:", detect(1:1000, \(m) 1 / (m + 1) <= .05 / 8), "\n")
cat("chance number printed for 8 flags, 32 comparison questions:", 8 * floor(.05 * 33) / 33, "\n")

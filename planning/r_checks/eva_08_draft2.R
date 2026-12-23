# eva_08: runs behind draft 2 of page 20. Parts A, B, C, E, F, J are SIMULATED. H, I, K use public files. Aggregates only.
suppressPackageStartupMessages({library(purrr); library(dplyr); library(tibble); library(survey)})
say <- function(...) cat(..., "\n"); pc <- function(x, d = 1) round(100 * x, d)
data(bfi, package = "psych"); data(efc, package = "sjlabelled")
meets <- function(k, f) map_lgl(f, \(j) (1 + sum(k[-f] >= k[j])) / (length(k) - length(f) + 1) <= .05)   # the rule: k counts, f flagged
held <- function(Y, f, B = 200) { W <- rmultinom(B, nrow(Y), rep(1, nrow(Y)))                             # share of resamples of respondents that meet the rule
  K <- crossprod(Y, W); rowMeans(matrix(apply(K, 2, \(k) meets(k, f)), nrow = length(f))) }
one <- function(n, m, nf = 8, sd_item = .7, odds = 1, rho = NA) { J <- m + nf; e <- rnorm(J, 0, sd_item)
  f <- if (is.na(rho)) seq_len(nf) else order(rho * e / sd_item + sqrt(1 - rho^2) * rnorm(J), decreasing = TRUE)[seq_len(nf)]
  e[f] <- e[f] + log(odds); Y <- matrix(rbinom(n * J, 1, plogis(outer(rnorm(n), qlogis(.03) + e, `+`))), n, J); k <- colSums(Y)
  un <- rowMeans(Y[, -f]); z <- map_dbl(f, \(j) { d <- Y[, j] - un; s <- sd(d); if (s == 0) 0 else mean(d) / (s / sqrt(n)) })
  r <- meets(k, f) & k[f] >= 10; g <- r; if (any(r)) g <- r & held(Y, f) >= .8
  list(naive = z > qnorm(.975), bonf = z > qnorm(1 - .025 / nf), rank = r, gate = g) }
study <- function(R, ...) { a <- map(seq_len(R), \(i) one(...)); nm <- c("naive", "bonf", "rank", "gate")
  paste(map_chr(nm, \(w) paste0(w, " ", pc(mean(map_dbl(a, \(x) mean(x[[w]])))), "/", pc(mean(map_lgl(a, \(x) any(x[[w]])))), "/", round(mean(map_dbl(a, \(x) sum(x[[w]]))), 2))), collapse = " | ") }
set.seed(2027)
say("== A random flags, 8 flags, 1000 people, 1000 files. Each cell: % of flags / % of files with any / mean number per file ==")
pwalk(expand.grid(s = c(0, .35, .7, 1), m = c(19, 32)), \(s, m) say("spread", s, "comparisons", m, ":", study(1000, 1000, m, sd_item = s)))
walk(c(200, 5000), \(n) say("spread .7, 19 comparisons, people", n, ":", study(300, n, 19)))
say("\n== B odds multiplied, spread .7 =="); pwalk(expand.grid(o = c(2, 3, 5), m = c(19, 32)), \(o, m) say("odds x", o, "comparisons", m, ":", study(500, 1000, m, odds = o)))
say("\n== C flags follow topic difficulty, wording does nothing, 19 and 32 comparisons ==")
pwalk(expand.grid(r = c(.3, .5, .7), m = c(19, 32)), \(r, m) say("correlation", r, "comparisons", m, ":", study(500, 1000, m, rho = r)))
say("\n== D bounds: formula against a full search =="); walk(c(0, 10, 30, 40), \(b) { a <- 40 - b; g <- expand.grid(ea = 0:a, eb = 0:b); r <- (25 + g$eb) / (500 + g$ea + g$eb)
  say("answered", a, "blank", b, ": formula", pc(25 / (500 + a)), "to", pc((25 + b) / (500 + b)), " same as search:", isTRUE(all.equal(range(r), c(25 / (500 + a), (25 + b) / (500 + b))))) })
say("\n== E stopping early: 5000 people, 30 questions, 3% independent blanks; stoppers = blank run of 5 or more to the end ==")
stopper <- function(B, run) rowSums(B[, (ncol(B) - run + 1):ncol(B)]) == run
walk(c(0, .05), \(q) { B <- matrix(rbinom(5000 * 30, 1, .03), 5000, 30); s <- ifelse(runif(5000) < q, sample(2:30, 5000, TRUE), 31); B[col(B) >= s] <- 1; o <- stopper(B, 5)
  say("true stoppers", pc(q), "% : found", sum(o), "of", sum(s <= 30), "; rate at questions 10, 25, 26, 28, 30 with them", pc(colMeans(B)[c(10, 25, 26, 28, 30)]), " without", pc(colMeans(B[!o, ])[c(10, 25, 26, 28, 30)])) })
say("\n== F smooth unrounded counts: share at multiples of 5, counting from 10 and from 8 ==")
sh <- function(x, p, from) pc(sum(p[x >= from & x %% 5 == 0]) / sum(p[x >= from])); x <- 0:3000
walk(list(c("Poisson", 12), c("Poisson", 20), c("geometric", 15), c("geometric", 30)), \(d) { mu <- as.numeric(d[2]); p <- if (d[1] == "Poisson") dpois(x, mu) else c(0, dgeom(x[-1] - 1, 1 / mu)); say(d, ": from 10", sh(x, p, 10), " from 8", sh(x, p, 8)) })
kr <- filter(mice::selfreport, src == "krul"); w <- kr$wr[abs(kr$wr - round(kr$wr)) < 1e-8]; say("weight: whole-number reports at multiples of 5", pc(mean(w %% 5 == 0)), " of", length(w), "; measured, rounded", pc(mean(round(kr$wm) %% 5 == 0)))
say("\n== G smallest n: shown under 16 rule 1; 10 expected cases; and 80% of simple random samples shown with 10 or more ==")
out <- function(p, n, deff, df = 30) { v <- p * (1 - p) / n * deff; eff <- min(n, n / deff); ne <- min(n, eff * (qt(.975, n - 1) / qt(.975, df))^2)
  wd <- qbeta(.975, p * ne + 1, ne - p * ne) - qbeta(.025, p * ne, ne - p * ne + 1); n >= 30 && eff >= 30 && wd < .3 && (wd <= .05 || wd <= 1.3 * p) }
pass <- function(p, n) { x <- 10:(n - 1); ok <- map_lgl(x, \(k) out(k / n, n, 1)); sum(dbinom(x, n, p)[ok]) }
walk(c(.02, .05, .1, .2), \(p) say("rate", pc(p), "%: shown, design effect 1, 2, 4:", map_dbl(c(1, 2, 4), \(d) detect(seq(30, 4000, 10), \(n) out(p, n, d))), "; 10 expected", 10 / p, "; 80% pass", detect(seq(30, 2000, 10), \(n) pass(p, n) >= .8 && pass(p, n + 10) >= .8 && pass(p, n + 20) >= .8)))
say("\n== H one flagged question at a time, respondent-level test (no answer) ==")
z1 <- function(M) map_dbl(seq_len(ncol(M)), \(j) { d <- M[, j] - rowMeans(M[, -j]); mean(d) / (sd(d) / sqrt(nrow(M))) })
M <- is.na(as.matrix(bfi[, 1:25])) * 1; E <- is.na(as.matrix(efc |> select(c12hour:c175empl) |> map_dfc(as.numeric))) * 1
walk(list(bfi = M, efc = E), \(X) { z <- z1(X); say("questions", ncol(X), ": higher p<.05", sum(z > 1.96), " after Bonferroni", sum(z > qnorm(1 - .025 / ncol(X))), "; lower p<.05", sum(z < -1.96)) })
say("\n== I stability of the top no-answer question on psych::bfi, one flag, 24 comparisons ==")
top <- which.max(colSums(M)); say("top three counts", sort(colSums(M), decreasing = TRUE)[1:3], "; rate, median and highest of the others, %:", pc(colMeans(M)[top], 2), pc(median(colMeans(M)[-top]), 2), pc(max(colMeans(M)[-top]), 2))
size <- function(n) { K <- crossprod(M, rmultinom(4000, n, rep(1, nrow(M)))); mean(apply(K, 2, \(k) meets(k, top))) }
walk(c(1000, 2800, 28000), \(n) say("  resamples of", n, "people: still meets the rule in", pc(size(n)), "%"))
V <- cov(M) / nrow(M); D <- MASS::mvrnorm(4000, colMeans(M), V); say("  normal draws from the joint covariance, 2800 people:", pc(mean(apply(D, 1, \(k) meets(k, top)))), "%")
data(api, package = "survey"); d <- svydesign(id = ~dnum + snum, strata = ~stype, weights = ~pw, data = mutate(apiclus1, stype = cut(dnum, c(0, 300, 600, 900))), nest = TRUE)
rd <- as.svrepdesign(d, type = "subbootstrap", replicates = 500); say("  as.svrepdesign(type = 'subbootstrap') runs on a stratified clustered design; replicates", ncol(weights(rd, "analysis")), " SE", round(SE(svymean(~api00, rd)), 2), "against", round(SE(svymean(~api00, d)), 2))
say("\n== J chance that at least one of F random flags meets the rule: 1 - choose(m, r)/choose(F + m, r), r = floor(.05(m + 1)) ==")
ch <- function(F, m) { r <- floor(.05 * (m + 1) + 1e-9); 1 - choose(m, r) / choose(F + m, r) }
pwalk(list(c(1, 4, 8, 8, 8, 12), c(19, 19, 19, 32, 45, 19)), \(F, m) say("flags", F, "comparisons", m, ": formula", pc(ch(F, m)), "; 20000 random orders", pc(mean(map_lgl(1:20000, \(i) any(meets(sample(F + m), seq_len(F))))))))
say("smallest m that holds 5% over 8 flags:", detect(19:400, \(m) ch(8, m) <= .05))
say("\n== K opposite pairs on bfi: same side on both =="); walk(list(c("C3", "C4"), c("E1", "E3"), c("E2", "E4")), \(v) { u <- bfi[v]; u <- u[complete.cases(u), ] >= 4; say(v, ": agreed with both", pc(mean(u[, 1] & u[, 2])), " disagreed with both", pc(mean(!u[, 1] & !u[, 2])), " sum", pc(mean(u[, 1] == u[, 2]))) })

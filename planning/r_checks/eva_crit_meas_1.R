# eva_crit_meas_1: a critic's attempts to break page 20. Aggregates only.
suppressPackageStartupMessages({library(dplyr); library(purrr); library(tibble)})
say <- function(...) cat(..., "\n"); pc <- function(x, d = 1) round(100 * x, d)
data(bfi, package = "psych"); data(efc, package = "sjlabelled"); data(selfreport, package = "mice")
M <- is.na(as.matrix(bfi[, 1:25])) * 1; n <- nrow(M); set.seed(77)
say("A spread between bfi items, sampling noise removed")
sp <- function(k, n) { r <- (k + .5) / (n + 1); sqrt(max(0, var(qlogis(r)) - mean(1 / (n * r * (1 - r))))) }
k <- colSums(M); say("  all 25 items", round(sp(k, n), 2), " without the item with none missing", round(sp(k[k > 0], n), 2))

say("B exact chance that at least one of F random flags beats all m comparisons = F/(F+m), no ties")
say("  8 flags: m=19", pc(8 / 27), " m=32", pc(8 / 40), " m needed for 5%", detect(1:500, \(m) 8 / (8 + m) <= .05))

say("C the page's simulation with the page's own 10-case rule added")
sim <- function(n, m, nf, shift, sd_item = .7, base = .03) {
  f <- seq_len(nf); J <- m + nf; e <- rnorm(J, 0, sd_item); e[f] <- e[f] + shift; u <- rnorm(n)
  k <- colSums(matrix(rbinom(n * J, 1, plogis(outer(u, qlogis(base) + e, `+`))), n, J))
  rp <- map_dbl(f, \(j) (1 + sum(k[-f] >= k[j])) / (m + 1))
  tibble(cannot = k[f] < 10, out = rp <= .05 & k[f] >= 10, raw = rp <= .05) }
grid <- expand.grid(n = c(200, 500, 1000), m = c(19, 32), odds = c(1, 2, 3))
pwalk(grid, \(n, m, odds) { a <- map(1:500, \(i) sim(n, m, 8, log(odds)))
  say("  n", n, "m", m, "odds x", odds, ": cannot be judged", pc(mean(map_dbl(a, \(x) mean(x$cannot)))), "% stands out", pc(mean(map_dbl(a, \(x) mean(x$out)))),
      "% (rule ignored", pc(mean(map_dbl(a, \(x) mean(x$raw)))), "%) files with any", pc(mean(map_lgl(a, \(x) any(x$out)))), "%") })

say("D how stable is 'stands out'? Resample respondents of the real files; one flag, all other questions as comparisons")
stab <- function(M, lab, size = nrow(M)) { r <- colSums(M); top <- which.max(r); o <- sort(r, decreasing = TRUE)[1:3]
  w <- map_int(1:2000, \(i) { b <- colSums(M[sample(nrow(M), size, TRUE), ]); if (sum(b == max(b)) > 1) 0L else which.max(b) })
  say("  ", lab, "size", size, "top counts", o, ": the same question stands out again in", pc(mean(w == top)), "% of resamples") }
stab(M, "bfi"); stab(M, "bfi", 1000)

say("E flags that follow topic difficulty, wording has NO effect: luck line expected and stood out (32 comparisons, 8 flags)")
topic <- function(rho, n = 1000, J = 40, nf = 8) { d <- rnorm(J); pick <- rho * d + sqrt(1 - rho^2) * rnorm(J); f <- order(pick, decreasing = TRUE)[1:nf]
  k <- colSums(matrix(rbinom(n * J, 1, plogis(outer(rnorm(n), qlogis(.03) + .7 * d, `+`))), n, J))
  sum(map_dbl(f, \(j) (1 + sum(k[-f] >= k[j])) / (J - nf + 1)) <= .05) }
walk(c(0, .3, .5, .7), \(r) { s <- map_dbl(1:1000, \(i) topic(r)); say("  correlation of flag with topic", r, ": expected line 0.24; stood out on average", round(mean(s), 2), "; files with 2 or more", pc(mean(s >= 2)), "%") })

say("F round numbers: smooth, unheaped, decreasing counts under the page's own denominator (whole numbers >= 10, multiples of 5)")
walk(c(8, 15, 30), \(mu) { x <- 1:2000; p <- dgeom(x - 1, 1 / mu); say("  geometric mean", mu, ": answers below 10", pc(sum(p[x < 10])), "% ; multiples of 5 among >= 10:", pc(sum(p[x >= 10 & x %% 5 == 0]) / sum(p[x >= 10])), "%") })
walk(c(12, 15, 20), \(mu) { x <- 0:300; p <- dpois(x, mu); say("  Poisson mean", mu, ": below 10", pc(sum(p[x < 10])), "% ; multiples of 5 among >= 10:", pc(sum(p[x >= 10 & x %% 5 == 0]) / sum(p[x >= 10])), "%") })
kr <- filter(selfreport, src == "krul"); w <- kr$wr[abs(kr$wr - round(kr$wr)) < 1e-8]
say("  reported weight, multiples of 5: page's figure uses all answers", pc(sum(w %% 5 == 0) / nrow(kr)), "; page's definition uses whole-number answers", pc(mean(w %% 5 == 0)))

say("G eligibility unknown for 40, of whom b left the question blank and 40-b answered; 25 of 500 known cases silent")
walk(c(0, 10, 30, 40), \(b) { a <- 40 - b; g <- expand.grid(ea = 0:a, eb = 0:b); r <- (25 + g$eb) / (500 + g$ea + g$eb); say("  blank", b, ": true range", pc(min(r)), "to", pc(max(r)), "; page prints 4.6 to 12.0") })

say("H no one stops early; every question left blank by 3% independently; 'no answer from some point to the end' removed")
B <- matrix(rbinom(5000 * 30, 1, .03), 5000, 30); tail_blank <- t(apply(B[, 30:1], 1, cumprod))[, 30:1]
r2 <- colSums(B * (1 - tail_blank)) / colSums(1 - tail_blank); say("  rate with them, last 3 questions", pc(tail(colMeans(B), 3), 2), " without them", pc(tail(r2, 3), 2))

say("I opposites on bfi: agree with both (codes 4-6) against disagree with both (codes 1-3)")
opp <- function(a, b) { ok <- !is.na(bfi[[a]]) & !is.na(bfi[[b]]); x <- bfi[[a]][ok] >= 4; y <- bfi[[b]][ok] >= 4; say("  ", a, b, ": agree with both", pc(mean(x & y)), "%; disagree with both", pc(mean(!x & !y)), "%") }
opp("C3", "C4"); opp("E1", "E3"); opp("E2", "E4"); opp("O1", "O5"); opp("A1", "A2")

say("J the same-answer rate by number of items, all worded one way (bfi N items)")
same <- function(v) { d <- as.matrix(bfi[v]); d <- d[rowSums(is.na(d)) == 0, ]; mean(rowSums(d == d[, 1]) == ncol(d)) }
walk(2:5, \(k) say("  ", k, "items", pc(mean(map_dbl(combn(paste0("N", 1:5), k, simplify = FALSE), same))), "%"))

say("K upper limit when none of n gave no answer (n used as in 16 rule 3)"); walk(c(30, 40, 100), \(n) say("  none of", n, ": up to", pc(qbeta(.975, 1, n)), "%"))
say("L smallest n for 10 expected cases at 2, 5, 10, 20%:", 10 / c(.02, .05, .1, .2))
h <- tools::Rd_db("survey")[["nhanes.Rd"]]; if (!is.null(h)) tools::Rd2txt(h, options = list(underline_titles = FALSE))

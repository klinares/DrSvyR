# est_07_after_review.R - statistical runs added in draft 2 of page 19, after three reviews.
# survey package, api datasets only. Read-only. No loops. Invented inputs are named as such.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
say <- function(...) cat(..., "\n")
f <- function(x, d = 6) paste(format(as.numeric(x), digits = d, scientific = FALSE, trim = TRUE), collapse = " / ")
try1 <- function(l, e) {
  r <- tryCatch(withCallingHandlers(e, warning = function(w) { say("   [warning]", conditionMessage(w)); invokeRestart("muffleWarning") }),
                error = function(e) { say("   [ERROR]", conditionMessage(e)); NULL })
  say(l, "->", if (is.null(r)) "stopped" else f(r)); invisible(r)
}
est <- function(d, m = ~api00) { a <- svymean(m, d, na.rm = TRUE); c(coef(a), SE(a), degf(d)) }
tot <- function(d, m = ~enroll) { a <- svytotal(m, d, na.rm = TRUE); c(coef(a), SE(a), degf(d)) }
hit <- function(ours, published, d) abs(ours - published) <= 10^-d / 2 + 1e-9 * max(1, abs(ours))
S <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat)
D1 <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1)
D1w <- svydesign(ids = ~1, weights = ~pw, data = apiclus1)
D2 <- svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1 + fpc2, data = apiclus2)

say("== A Match on mean and standard error: share of 20 variables on which a wrong design passes ==")
v <- c("api00", "api99", "enroll", "meals", "ell", "mobility", "acs.k3", "acs.46", "acs.core", "pct.resp",
       "not.hsg", "hsg", "some.col", "col.grad", "grad.sch", "avg.ed", "full", "emer", "growth", "target")
pairs <- list(
  "clusters left out (apiclus1)" = list(D1, D1w),
  "second stage as the first (apiclus2)" = list(D2, svydesign(ids = ~snum, weights = ~pw, data = apiclus2)),
  "strata left out (apistrat)" = list(S, svydesign(ids = ~1, weights = ~pw, data = apistrat)),
  "fpc left out (apistrat)" = list(S, svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = apistrat)),
  "fpc 6194 not 757 (apiclus1)" = list(D1, svydesign(ids = ~dnum, weights = ~pw, fpc = ~I(rep(6194, 183)), data = apiclus1)))
iwalk(pairs, function(p, n) {
  r <- map(v, ~ est(p[[1]], reformulate(.x))); w <- map(v, ~ est(p[[2]], reformulate(.x)))
  ok <- function(d) map2_lgl(r, w, ~ hit(.y[1], round(.x[1], d), d) && hit(.y[2], round(.x[2], d), d))
  say(sprintf("%-38s passes on: 2 decimals %d, 1 decimal %d, whole numbers %d of %d", n, sum(ok(2)), sum(ok(1)), sum(ok(0)), length(v)))
})
say("the same rule on the vignette's 23.542 for apiclus1: which faults can it tell apart? (TRUE = can)")
say("   clusters left out", !hit(est(D1w)[2], 23.542, 3), " fpc left out", !hit(est(svydesign(ids = ~dnum, weights = ~pw, data = apiclus1))[2], 23.542, 3))
say("a total: published total enrolment, right weights / weights rescaled to n:", f(tot(S)[1], 9), "/",
    f(tot(svydesign(ids = ~1, strata = ~stype, weights = ~I(pw * 200 / 6194), fpc = ~fpc, data = apistrat))[1], 9))
say("mean when the weights are all equal (apiclus1), real weights / all ones:", f(est(D1)[1]), "/", f(est(svydesign(ids = ~dnum, weights = ~I(pw * 0 + 1), data = apiclus1))[1]))

say("\n== B a right design, two valid variance methods (apiclus1) ==")
J <- as.svrepdesign(svydesign(ids = ~dnum, weights = ~pw, data = apiclus1), type = "JK1")
try1("linearised, with fpc", est(D1)); try1("linearised, no fpc", est(svydesign(ids = ~dnum, weights = ~pw, data = apiclus1))); try1("jackknife JK1, no fpc", est(J))

say("\n== C certainty clusters: degrees of freedom under two ways of declaring the same sample (one weight raised, invented) ==")
big <- as.integer(names(which.max(table(apiclus2$dnum)))); k <- apiclus2; cert <- k$dnum == big
k$st <- ifelse(cert, "certain", "rest"); k$w9 <- ifelse(cert, k$pw * 10, k$pw)
k$n1 <- ifelse(cert, 1, 756)
k$u <- ifelse(cert, paste("s", k$snum), paste("d", k$dnum)); k$g1 <- ifelse(cert, k$fpc2, 756); k$g2 <- ifelse(cert, 1, k$fpc2)
two <- svydesign(ids = ~dnum + snum, strata = ~st, weights = ~w9, fpc = ~n1 + fpc2, data = k)
one <- svydesign(ids = ~u + snum, strata = ~st, weights = ~w9, fpc = ~g1 + g2, data = k)
try1("certain district as first stage, whole file", est(two)); try1("its schools as first stage, whole file", est(one))
try1("certain district as first stage, group inside it", est(subset(two, st == "certain"))); try1("its schools as first stage, same group", est(subset(one, st == "certain")))

say("\n== D one stage declared with its fpc, second stage not declared (district populations below 757 are invented) ==")
walk(c(757, 80, 50, 42), function(N) { z <- apiclus2; z$N1 <- N
  a <- est(svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~N1 + fpc2, data = z))[2]; b <- est(svydesign(ids = ~dnum, weights = ~pw, fpc = ~N1, data = z))[2]
  c0 <- est(svydesign(ids = ~dnum, weights = ~pw, data = z))[2]
  say(sprintf("40 of %d districts sampled: two stages %.2f, first stage only %.2f (ratio %.2f), first stage with fpc dropped %.2f", N, a, b, b / a, c0)) })

say("\n== E clusters left out: a mean, a total and a count (apiclus1) ==")
half <- function(x) qt(.975, x[3]) * x[2]
cmp <- function(l, a, b) say(sprintf("%-32s right %.4g (df %.0f), wrong %.4g (df %.0f), interval width %.0f%%", l, a[2], a[3], b[2], b[3], 100 * half(b) / half(a)))
cmp("mean score", est(D1), est(D1w)); cmp("total enrolment", tot(D1), tot(D1w))
el <- ~I(as.numeric(stype == "E")); cmp("number of elementary schools", tot(D1, el), tot(D1w, el))

say("\n== F a missing weight: set to zero on both routes, or row dropped ==")
z <- apistrat; z$pw[1] <- NA; z0 <- z; z0$pw[1] <- 0
mk <- function(d) svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = d)
try1("strata route, weight set to zero", est(mk(z0))); try1("strata route, row dropped", est(mk(z[!is.na(z$pw), ])))
W <- weights(J, "analysis"); a <- apiclus1; a$pw[1] <- 0; W0 <- W; W0[1, ] <- 0
rp <- function(d, W) svrepdesign(data = d, weights = ~pw, repweights = W, type = "JK1", scale = 14 / 15, rscales = rep(1, 15))
try1("replicate route, main and replicate weights set to zero", est(rp(a, W0))); try1("replicate route, row dropped", est(rp(apiclus1[-1, ], W[-1, ])))

say("\n== G counts: three readings of 'the design effect of the count', and what 16 rule 1 then does (apiclus1) ==")
cnt <- function(l, cond) {
  d <- update(D1, k = as.numeric(cond(D1$variables))); x <- sum(d$variables$k); n <- nrow(d$variables)
  a <- svytotal(~k, d, deff = TRUE); b <- svytotal(~k, d, deff = "replace"); m <- svymean(~k, d); p <- coef(m)
  de <- c(total_without = deff(a)[1], total_with = deff(b)[1], share = as.numeric(SE(m)^2 / (p * (1 - p) / n)))
  ne <- pmin(x, x / de); df <- pmin(pmin(x, ne) - 1, degf(subset(d, k == 1))); s <- as.numeric(SE(a) / coef(a))
  q <- ifelse(df > 0, qt(.975, pmax(df, .01)), NA); w <- exp(q * s) - exp(-q * s)
  out <- ifelse(x < 10 | ne < 10, "held back, few cases", ifelse(w > 1.6, "held back, wide", ifelse(degf(subset(d, k == 1)) < 8, "review", "shown")))
  say(sprintf("%-34s cases %d, estimate %.0f, SE %.0f", l, x, coef(a), SE(a))); say(paste0("     ", names(de), ": design effect ", round(de, 2), ", effective ", round(ne, 1), ", width ", round(100 * w), "%, ", out, collapse = "\n"))
}
cnt("elementary schools", function(x) x$stype == "E"); cnt("schools not eligible for awards", function(x) x$awards == "No"); cnt("middle schools", function(x) x$stype == "M")

say("\n== H a yes/no column typed as number: t interval against Korn and Graubard (16 rule 3), apistrat high schools, under 60% qualified ==")
u <- subset(update(S, k = as.numeric(full < 60)), stype == "H"); m <- svymean(~k, u); p <- as.numeric(coef(m)); s <- as.numeric(SE(m)); n <- nrow(u$variables); df <- degf(u)
ne <- min(n, p * (1 - p) / s^2 * (qt(.975, n - 1) / qt(.975, df))^2); x <- p * ne; kg <- c(qbeta(.025, x, ne - x + 1), qbeta(.975, x + 1, ne - x))
say("cases", n, "yes", sum(u$variables$k), "df", df, "share", f(p), " t interval", f(p + c(-1, 1) * rep(qt(.975, df) * s, 2), 3), " Korn-Graubard", f(kg, 3), " width as a share of the estimate", f(diff(kg) / p, 3))

say("\n== I check R3: the multiplier (scale times rscales) that the pattern implies, against the one the declaration gives ==")
q <- apistrat[order(apistrat$stype, apistrat$snum), ]; q$h <- paste(q$stype, ave(seq_len(nrow(q)), q$stype, FUN = function(i) (seq_along(i) - 1) %/% 10))
q$psu <- ave(seq_len(nrow(q)), q$h, FUN = function(i) (seq_along(i) - 1) %/% 5 + 1); dq <- svydesign(ids = ~psu, strata = ~h, weights = ~pw, data = q, nest = TRUE)
A <- function(d, ...) weights(as.svrepdesign(d, ...), "analysis"); Rn <- as.svrepdesign(svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = apistrat), type = "JKn")
WB <- A(dq, type = "BRR"); WF <- A(dq, type = "Fay", fay.rho = .5); WN <- weights(Rn, "analysis"); set.seed(1); WT <- A(svydesign(ids = ~dnum, weights = ~pw, data = apiclus1), type = "bootstrap", replicates = 200)
implied <- function(W, w, tol = .01) {
  r <- as.matrix(W)[w > 0, , drop = FALSE] / w[w > 0]; R <- ncol(r); near <- function(x, y) abs(x - y) < tol
  hi <- apply(r, 2, max); lo <- apply(r, 2, min); mid <- (hi + lo) / 2
  only2 <- all(near(r, matrix(hi, nrow(r), R, byrow = TRUE)) | near(r, matrix(lo, nrow(r), R, byrow = TRUE)))
  if (only2 && all(near(lo, 0)) && all(near(hi, 2))) return(list(read = "BRR", m = rep(1 / R, R)))
  if (only2 && all(near(mid, 1)) && all(lo > tol) && diff(range(lo)) < tol) return(list(read = "Fay", m = rep(1 / (R * (1 - mean(lo))^2), R)))
  if (all(near(lo, 0)) && !any(near(hi, 2)) && all(near(r, 0) | near(r, 1) | near(r, matrix(hi, nrow(r), R, byrow = TRUE)))) return(list(read = "delete-one jackknife", m = 1 / hi))
  list(read = "cannot be read", m = NULL)
}
r3 <- function(l, data, W, type, ..., fixed = type %in% c("BRR", "Fay", "ACS", "successive-difference", "JK2")) {
  d <- suppressWarnings(svrepdesign(data = data, weights = ~pw, repweights = W, type = type, ...)); i <- implied(W, data$pw)
  ratio <- if (!is.null(i$m)) median(d$scale * d$rscales / i$m) else NA
  act <- if (is.na(ratio)) "WARN: cannot be read" else if (abs(ratio - 1) <= .01) "agrees" else if (fixed || ratio < .5 || ratio > 1.1) "STOP" else "WARN"
  say(sprintf("%-46s reads as %-21s declared/implied %-6s SE %6.2f  %s", l, i$read, if (is.na(ratio)) "-" else sprintf("%.3f", ratio), est(d)[2], act))
}
one15 <- rep(1, 15); R <- ncol(WB)
r3("BRR weights declared BRR", q, WB, "BRR"); r3("BRR weights declared other, scale 1/R", q, WB, "other", scale = 1 / R, rscales = rep(1, R))
r3("Fay weights declared Fay, rho 0.5", q, WF, "Fay", rho = .5); r3("Fay weights declared other, scale 4/R", q, WF, "other", scale = 4 / R, rscales = rep(1, R))
r3("Fay weights declared BRR", q, WF, "BRR"); r3("Fay weights declared Fay, rho 0.3", q, WF, "Fay", rho = .3)
r3("JK1 weights declared JK1, 14/15", apiclus1, W, "JK1", scale = 14 / 15, rscales = one15); r3("JK1 weights declared JKn, rscales 14/15", apiclus1, W, "JKn", scale = 1, rscales = one15 * 14 / 15)
r3("JK1 weights with a documented fpc", apiclus1, W, "JK1", scale = 14 / 15 * (1 - 15 / 757), rscales = one15); r3("JK1 weights, scale 1/15", apiclus1, W, "JK1", scale = 1 / 15, rscales = one15)
r3("JK1 weights declared bootstrap, 1/(R-1)", apiclus1, W, "bootstrap", scale = 1 / 14, rscales = one15); r3("JK1 weights declared JK2", apiclus1, W, "JK2"); r3("JK1 weights declared ACS", apiclus1, W, "ACS")
r3("JKn weights declared JKn", apistrat, WN, "JKn", scale = 1, rscales = Rn$rscales); r3("JKn weights declared JK1", apistrat, WN, "JK1", scale = 199 / 200, rscales = rep(1, 200))
r3("bootstrap weights declared bootstrap", apiclus1, WT, "bootstrap", scale = 1 / 199, rscales = rep(1, 200)); r3("Fay weights rounded to 1 decimal, declared BRR", q, round(WF, 1), "BRR")
pj <- postStratify(J, ~stype, data.frame(stype = c("E", "H", "M"), Freq = c(4421, 755, 1018))); cj <- apiclus1; cj$pw <- weights(pj, "sampling")
r3("JK1 weights, each replicate calibrated", cj, weights(pj, "analysis"), "JK1", scale = 14 / 15, rscales = one15)
say("the package's own multiplier by type, for R = 200 (first replicate), times R:")
ty <- c("BRR", "Fay", "ACS", "successive-difference", "JK2", "JK1", "bootstrap"); W200 <- as.matrix(WT)
walk(ty, function(t) { d <- suppressWarnings(if (t == "Fay") svrepdesign(data = apiclus1, weights = ~pw, repweights = W200, type = t, rho = .5) else svrepdesign(data = apiclus1, weights = ~pw, repweights = W200, type = t)); say("  ", t, f(200 * d$scale * rep(d$rscales, length.out = 200)[1])) })

say("\n== J two rounds in one file, same districts (api99 and api00 of apiclus1 stacked) ==")
st <- rbind(data.frame(y = apiclus1$api99, yr = 1, apiclus1[c("dnum", "pw", "enroll")]), data.frame(y = apiclus1$api00, yr = 2, apiclus1[c("dnum", "pw", "enroll")]))
try1("districts linked over rounds", est(svydesign(ids = ~dnum, weights = ~pw, data = st), ~y)); try1("round declared as strata, nest TRUE", est(svydesign(ids = ~dnum, strata = ~yr, weights = ~pw, data = st, nest = TRUE), ~y))
say("total enrolment, both rounds stacked / one round:", f(tot(svydesign(ids = ~dnum, weights = ~pw, data = st))[1], 9), "/", f(tot(D1)[1], 9))

say("\n== K cases with a missing group value; degrees of freedom when an outcome is missing (missing values planted) ==")
g <- apistrat; g$aw <- as.character(g$awards); g$aw[g$stype == "H" & g$awards == "No"] <- NA; G <- mk(g)
dd <- function(d, v) { d <- update(d, k = factor(v)); q <- svycontrast(svyby(~api00, ~k, d, svymean, covmat = TRUE), c("TRUE" = 1, "FALSE" = -1)); c(coef(q), SE(q)) }
say("rows with no group value", sum(is.na(g$aw))); try1("left out of both sides", dd(G, g$aw == "Yes")); try1("counted as everyone else", dd(G, g$aw %in% "Yes"))
y <- apiclus1; y$y <- y$api00; y$y[y$dnum == y$dnum[1]] <- NA; Y <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = y)
dfs <- function(l, s) say(l, "all cases", degf(subset(Y, stype %in% s)), " cases with an answer", degf(subset(Y, stype %in% s & !is.na(y))))
dfs("elementary and middle:", c("E", "M")); dfs("high schools:", "H"); say("multiplier at 7 and 6:", f(qt(.975, 7:6), 3))

say("\n== L design effect of the mean when the weights add up to n ==")
Sn <- svydesign(ids = ~1, strata = ~stype, weights = ~I(pw * 200 / 6194), fpc = ~fpc, data = apistrat); de <- function(d, t) deff(svymean(~api00, d, deff = t))
try1("population weights: without / with replacement", c(de(S, TRUE), de(S, "replace"))); try1("weights add to n, without replacement", de(Sn, TRUE)); try1("weights add to n, with replacement", de(Sn, "replace"))

say("\n== M calibrate.formula on raked weights: SE of total enrolment, SE of the mean score (apiclus1) ==")
t2 <- table(apipop$sch.wide); rk <- rake(D1, list(~stype, ~sch.wide), list(data.frame(stype = c("E", "H", "M"), Freq = c(4421, 755, 1018)), data.frame(sch.wide = names(t2), Freq = as.numeric(t2))), control = list(maxit = 100, epsilon = 1e-8))
c1 <- apiclus1; c1$cw <- weights(rk); sh <- function(d) c(tot(d)[2], est(d)[2])
try1("rake()", sh(rk)); try1("calibrate.formula", sh(svydesign(ids = ~dnum, weights = ~cw, fpc = ~fpc, data = c1, calibrate.formula = ~stype + sch.wide))); try1("weights treated as fixed", sh(svydesign(ids = ~dnum, weights = ~cw, fpc = ~fpc, data = c1)))

say("\n== N a group with one cluster in 10 of 20 strata (invented pairs): the adjust-domain option ==")
q$grp <- q$psu == 1 | q$stype == "E"; bd <- svydesign(ids = ~psu, strata = ~h, weights = ~pw, data = q, nest = TRUE)
opt <- function(lp, ad) { options(survey.lonely.psu = lp, survey.adjust.domain.lonely = ad); say("  ", lp, ad, f(suppressWarnings(est(subset(bd, grp))))); options(survey.lonely.psu = "fail", survey.adjust.domain.lonely = FALSE) }
opt("fail", FALSE); opt("fail", TRUE); opt("adjust", TRUE); opt("average", TRUE)

say("\n== O only a weight is known: apiclus2 declared simple ==")
P0 <- svydesign(ids = ~1, weights = ~pw, data = apiclus2); say("weights from", min(apiclus2$pw), "to", max(apiclus2$pw))
try1("documented design: mean", est(D2)); try1("declared simple: mean", est(P0)); try1("documented design: total", tot(D2)); try1("declared simple: total", tot(P0))

say("\n== P a difference by hand (linearised, one stage with fpc) against svyby and svycontrast: elementary minus middle, apiclus1 ==")
hand <- local({ z <- apiclus1; u <- function(g) { i <- z$stype == g; m <- sum(z$pw[i] * z$api00[i]) / sum(z$pw[i]); list(m = m, u = i * z$pw * (z$api00 - m) / sum(z$pw[i])) }
  A <- u("E"); B <- u("M"); t <- tapply(A$u - B$u, z$dnum, sum); n <- length(t); c(A$m - B$m, sqrt((1 - n / 757) * n / (n - 1) * sum((t - mean(t))^2))) })
dj <- svycontrast(svyby(~api00, ~stype, D1, svymean, covmat = TRUE), c(E = 1, M = -1)); say("by hand", f(hand), " package", f(c(coef(dj), SE(dj))))
say("\n== Q words in the Start here text (limit 70) ==")
say(length(strsplit("Takes a public-use survey file and the sample design you declare. Computes means, proportions, totals and differences between groups, with standard errors, in R. Checks the design where it can and says where it cannot. Exports a report with tables, figures, limits and the R code. The tool cannot tell whether your file is public-use. Do not upload anything else: uploading already puts it on the server.", "\\s+")[[1]]))
say("\n== R a names column in a small file (apiclus1) =="); say("district names: different values", length(unique(apiclus1$dname)), "in rows", nrow(apiclus1))

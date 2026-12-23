# est_crit_statistics_1.R - critic's runs against 19_estimator_specification.md. api datasets only. No loops.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
say <- function(...) cat(..., "\n")
f <- function(x, d = 6) paste(format(as.numeric(x), digits = d, scientific = FALSE, trim = TRUE), collapse = " / ")
try1 <- function(l, e) { r <- tryCatch(withCallingHandlers(e, warning = function(w) { say("  [warning]", conditionMessage(w)); invokeRestart("muffleWarning") }), error = function(e) { say("  [ERROR]", conditionMessage(e)); NULL }); say(l, "->", if (is.null(r)) "stopped" else f(r)); invisible(r) }
est <- function(d, m = ~api00) { a <- svymean(m, d, na.rm = TRUE); c(coef(a), SE(a), degf(d)) }
tot <- function(d, m = ~enroll) { a <- svytotal(m, d, na.rm = TRUE); c(coef(a), SE(a), degf(d)) }
S <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat)
D1 <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1)
D1n <- svydesign(ids = ~1, weights = ~pw, data = apiclus1)
D2 <- svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1 + fpc2, data = apiclus2)

say("== A certainty clusters: two-stage form against second-stage units as first stage; degrees of freedom ==")
big <- as.integer(names(which.max(table(apiclus2$dnum)))); k <- apiclus2
k$st <- ifelse(k$dnum == big, "certain", "rest"); k$f1 <- ifelse(k$dnum == big, 1, 756); k$w9 <- ifelse(k$dnum == big, k$pw * 10, k$pw)
c2 <- svydesign(ids = ~dnum + snum, strata = ~st, weights = ~w9, fpc = ~f1 + fpc2, data = k)
k$u <- ifelse(k$dnum == big, paste("s", k$snum), paste("d", k$dnum)); k$g <- ifelse(k$dnum == big, k$fpc2, 756); k$g2 <- ifelse(k$dnum == big, 1, k$fpc2)
c1 <- svydesign(ids = ~u + snum, strata = ~st, weights = ~w9, fpc = ~g + g2, data = k)
try1("page's form, whole file", est(c2)); try1("schools as first stage in the certain district, whole file", est(c1))
try1("page's form, group inside the certain district", est(subset(c2, st == "certain")))
try1("schools as first stage, same group", est(subset(c1, st == "certain")))
m <- k[k$dnum %in% as.integer(names(which(table(k$dnum) >= 4))), ]; m$one <- 1
say("districts kept, all treated as certain:", length(unique(m$dnum)), "schools", nrow(m))
try1("all clusters certain, page's form", est(svydesign(ids = ~dnum + snum, strata = ~dnum, weights = ~pw, fpc = ~one + fpc2, data = m)))
try1("all clusters certain, schools as first stage", est(svydesign(ids = ~snum, strata = ~dnum, weights = ~pw, fpc = ~fpc2, data = m)))

say("== B one stage declared with its fpc, later stage undeclared ==")
half <- function(N) { z <- apiclus2; z$N1 <- N; c(est(svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~N1 + fpc2, data = z))[2], est(svydesign(ids = ~dnum, weights = ~pw, fpc = ~N1, data = z))[2]) }
walk(c(757, 80, 50, 42), function(N) say("districts in population", N, ": SE two stages, SE stage 1 only", f(half(N))))

say("== C Match: conventions that differ while the design is right ==")
J <- as.svrepdesign(svydesign(ids = ~dnum, weights = ~pw, data = apiclus1), type = "JK1")
try1("apiclus1 linearised", est(D1)); try1("apiclus1 JK1, same design", est(J))
say("== D Match: wrong designs over many variables, one decimal on the mean and SE ==")
v <- c("api00", "api99", "enroll", "meals", "ell", "mobility", "acs.k3", "acs.46", "acs.core", "pct.resp", "not.hsg", "hsg", "some.col", "col.grad", "grad.sch", "avg.ed", "full", "emer", "growth", "target")
hit <- function(a, b, d) abs(a - round(b, d)) <= 10^-d / 2 + 1e-9 * abs(a)
S0 <- svydesign(ids = ~1, weights = ~pw, data = apistrat); Snf <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = apistrat)
D2n <- svydesign(ids = ~snum, weights = ~pw, data = apiclus2); D1f <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~I(rep(6194, 183)), data = apiclus1)
cmp <- function(l, R, W, d) { q <- map_dfr(v, function(x) { a <- est(R, reformulate(x)); b <- est(W, reformulate(x)); data.frame(v = x, r = a[2], w = b[2], ok = hit(b[1], a[1], d) & hit(b[2], a[2], d), coarse = (10^-d / 2) > .05 * round(a[2], d)) })
  say(sprintf("%-28s decimals %d: passes on %d of %d; passes and not called coarse %d:", l, d, sum(q$ok), nrow(q), sum(q$ok & !q$coarse)), paste(sprintf("%s %.3f->%.3f", q$v, q$r, q$w)[q$ok], collapse = ", ")) }
walk(c(1, 0), function(d) { cmp("strata left out", S, S0, d); cmp("fpc left out, strat", S, Snf, d); cmp("fpc 6194 for 757, clus1", D1, D1f, d); cmp("school as first stage", D2, D2n, d); cmp("clusters left out", D1, D1n, d) })
say("mean alone when all weights are equal (apiclus1), weights replaced by 1:", f(est(D1)[1]), f(est(svydesign(ids = ~dnum, weights = ~I(pw * 0 + 1), data = apiclus1))[1]))
say("a published total under rescaled weights:", f(tot(S), 9), "|", f(tot(svydesign(ids = ~1, strata = ~stype, weights = ~I(pw * 200 / 6194), fpc = ~fpc, data = apistrat)), 9))

say("== E replicate pattern STOP on correct declarations ==")
p <- apistrat[order(apistrat$stype, apistrat$snum), ]; p$h <- paste(p$stype, ave(seq_len(nrow(p)), p$stype, FUN = function(i) (seq_along(i) - 1) %/% 10)); p$psu <- ave(seq_len(nrow(p)), p$h, FUN = function(i) (seq_along(i) - 1) %/% 5 + 1)
dp <- svydesign(ids = ~psu, strata = ~h, weights = ~pw, data = p, nest = TRUE); B <- weights(as.svrepdesign(dp, type = "BRR"), "analysis"); Fy <- weights(as.svrepdesign(dp, type = "Fay", fay.rho = .5), "analysis"); W <- weights(J, "analysis")
try1("BRR declared BRR", est(svrepdesign(data = p, weights = ~pw, repweights = B, type = "BRR")))
try1("BRR declared other, scale 1/R", est(svrepdesign(data = p, weights = ~pw, repweights = B, type = "other", scale = 1 / ncol(B), rscales = rep(1, ncol(B)))))
try1("Fay declared other, scale 4/R", est(svrepdesign(data = p, weights = ~pw, repweights = Fy, type = "other", scale = 4 / ncol(Fy), rscales = rep(1, ncol(Fy)))))
try1("JK1 declared JK1", est(svrepdesign(data = apiclus1, weights = ~pw, repweights = W, type = "JK1", scale = 14 / 15, rscales = rep(1, 15))))
try1("JK1 declared JKn, rscales 14/15", est(svrepdesign(data = apiclus1, weights = ~pw, repweights = W, type = "JKn", scale = 1, rscales = rep(14 / 15, 15))))

say("== F pooled rounds: api99 and api00 of apiclus1 stacked, same districts ==")
st <- rbind(data.frame(y = apiclus1$api99, yr = 1, apiclus1[c("dnum", "pw", "enroll", "snum")]), data.frame(y = apiclus1$api00, yr = 2, apiclus1[c("dnum", "pw", "enroll", "snum")]))
try1("clusters linked over rounds", est(svydesign(ids = ~dnum, weights = ~pw, data = st), ~y)); try1("round declared as strata, nest TRUE", est(svydesign(ids = ~dnum, strata = ~yr, weights = ~pw, data = st, nest = TRUE), ~y))
say("sum of weights", sum(st$pw), " one round", sum(apiclus1$pw)); say("total enrolment pooled / one round", f(tot(svydesign(ids = ~dnum, weights = ~pw, data = st)), 9), "|", f(tot(D1), 9))

say("== G clusters left out: totals ==")
try1("total enrolment right", tot(D1)); try1("clusters left out", tot(D1n))
try1("number of elementary schools, right", tot(D1, ~I(as.numeric(stype == "E")))); try1("clusters left out", tot(D1n, ~I(as.numeric(stype == "E"))))
try1("mean ell right", est(D1, ~ell)); try1("mean ell clusters left out", est(D1n, ~ell))

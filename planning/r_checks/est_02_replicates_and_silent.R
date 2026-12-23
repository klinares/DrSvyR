# est_02_replicates_and_silent.R - replicate-weight declarations, and wrong declarations the package accepts.
# survey package, api datasets only. Read-only. No loops.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
say <- function(...) cat(..., "\n")
fmt <- function(x) paste(format(as.numeric(x), digits = 5, scientific = FALSE, trim = TRUE), collapse = " / ")
try1 <- function(label, expr) {
  r <- tryCatch(withCallingHandlers(expr,
    warning = function(w) { say("   [warning]", conditionMessage(w)); invokeRestart("muffleWarning") },
    message = function(m) { say("   [message]", conditionMessage(m)); invokeRestart("muffleMessage") }),
    error = function(e) { say("   [ERROR]", conditionMessage(e)); NULL })
  say(label, "->", if (is.null(r)) "stopped" else if (is.numeric(r)) fmt(r) else as.character(r)); invisible(r)
}
est <- function(d, f = ~api00) { m <- svymean(f, d); c(coef(m), SE(m), degf(d)) }
dc <- svydesign(ids = ~dnum, weights = ~pw, data = apiclus1)
ds <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = apistrat)
r1 <- as.svrepdesign(dc, type = "JK1"); W1 <- weights(r1, "analysis"); R1 <- ncol(W1)
rn <- as.svrepdesign(ds, type = "JKn"); Wn <- weights(rn, "analysis"); Rn <- ncol(Wn)
set.seed(20261222); rb <- as.svrepdesign(dc, type = "bootstrap", replicates = 200); Wb <- weights(rb, "analysis")
say("== built by as.svrepdesign ==")
say("JK1: replicates", R1, "scale", fmt(r1$scale), "rscales", fmt(unique(r1$rscales)), " est", fmt(est(r1)), " linearised", fmt(est(dc)))
say("JKn: replicates", Rn, "scale", fmt(rn$scale), "rscales", fmt(unique(rn$rscales)), " est", fmt(est(rn)), " linearised", fmt(est(ds)))
say("bootstrap: replicates", ncol(Wb), "scale", fmt(rb$scale), "rscales", fmt(unique(rb$rscales)), " est", fmt(est(rb)))
sv <- function(W, type, data = apiclus1, w = ~pw, ...) svrepdesign(data = data, weights = w, repweights = W, type = type, ...)

say("\n== JK1 weights, declared in different ways (combined.weights TRUE unless said) ==")
try1("right: JK1, scale 14/15, rscales 1", est(sv(W1, "JK1", scale = 14/15, rscales = rep(1, R1))))
x <- try1("JK1, no scale given", est(sv(W1, "JK1")))
try1("JK1, scale typed as 1/15", est(sv(W1, "JK1", scale = 1/15, rscales = rep(1, R1))))
try1("declared bootstrap, no scale", est(sv(W1, "bootstrap")))
try1("declared BRR", est(sv(W1, "BRR")))
try1("declared JK2", est(sv(W1, "JK2")))
try1("declared ACS", est(sv(W1, "ACS")))
try1("declared successive-difference, mse FALSE", est(sv(W1, "successive-difference", mse = FALSE)))
try1("declared JKn, no scale", est(sv(W1, "JKn")))
try1("declared other, no scale", est(sv(W1, "other")))
try1("combined.weights FALSE when they are combined", est(sv(W1, "JK1", scale = 14/15, rscales = rep(1, R1), combined.weights = FALSE)))
try1("rscales of the wrong length (14)", est(sv(W1, "JK1", scale = 14/15, rscales = rep(1, R1 - 1))))
try1("one replicate column left out", est(sv(W1[, -1], "JK1", scale = 13/14, rscales = rep(1, R1 - 1))))
try1("the main weight also taken as a replicate", est(sv(cbind(apiclus1$pw, W1), "JK1", scale = 15/16, rscales = rep(1, R1 + 1))))
try1("a missing replicate weight", { W <- W1; W[1, 1] <- NA; est(sv(W, "JK1", scale = 14/15, rscales = rep(1, R1))) })
try1("a negative replicate weight", { W <- W1; W[1, 2] <- -5; est(sv(W, "JK1", scale = 14/15, rscales = rep(1, R1))) })
try1("a missing main weight", { a <- apiclus1; a$pw[1] <- NA; est(sv(W1, "JK1", data = a, scale = 14/15, rscales = rep(1, R1))) })
try1("a negative main weight", { a <- apiclus1; a$pw[1] <- -30; est(sv(W1, "JK1", data = a, scale = 14/15, rscales = rep(1, R1))) })
try1("no main weight given", est(svrepdesign(data = apiclus1, repweights = W1, type = "JK1", scale = 14/15, rscales = rep(1, R1))))
try1("replicates ignored: main weight only", est(svydesign(ids = ~1, weights = ~pw, data = apiclus1)))
try1("mse TRUE, right scale", est(sv(W1, "JK1", scale = 14/15, rscales = rep(1, R1), mse = TRUE)))

say("\n== JKn weights ==")
try1("right", est(sv(Wn, "JKn", data = apistrat, scale = 1, rscales = rn$rscales)))
try1("declared JK1, no rscales", est(sv(Wn, "JK1", data = apistrat, scale = 199/200, rscales = rep(1, Rn))))
try1("JKn, no rscales", est(sv(Wn, "JKn", data = apistrat)))
say("\n== bootstrap weights ==")
try1("right", est(sv(Wb, "bootstrap", scale = rb$scale, rscales = rb$rscales)))
try1("declared JK1", est(sv(Wb, "JK1", scale = 199/200, rscales = rep(1, 200))))
say("\n== BRR and Fay (apistrat cut into invented pairs: method only) ==")
p <- apistrat[order(apistrat$stype, apistrat$snum), ]; p$h <- paste(p$stype, ave(seq_len(nrow(p)), p$stype, FUN = function(i) (seq_along(i) - 1) %/% 10)); 
p$psu <- ave(seq_len(nrow(p)), p$h, FUN = function(i) (seq_along(i) - 1) %/% 5 + 1)
dp <- svydesign(ids = ~psu, strata = ~h, weights = ~pw, data = p, nest = TRUE); say("strata", length(unique(p$h)), "degf", degf(dp), " linearised", fmt(est(dp)))
rf <- as.svrepdesign(dp, type = "Fay", fay.rho = 0.5); Wf <- weights(rf, "analysis"); say("replicates", ncol(Wf))
try1("Fay, rho 0.5 (right)", est(sv(Wf, "Fay", data = p, rho = 0.5)))
try1("declared BRR", est(sv(Wf, "BRR", data = p)))
try1("Fay, rho 0.3", est(sv(Wf, "Fay", data = p, rho = 0.3)))
try1("BRR with a rho", est(sv(Wf, "BRR", data = p, rho = 0.5)))

say("\n== replicate sums against the main weight (test for combined_weights) ==")
rel <- function(W, w) range(colSums(as.matrix(W)) / sum(w))
say("combined: sum ratio", fmt(rel(W1, apiclus1$pw)), " JKn", fmt(rel(Wn, apistrat$pw)), " boot", fmt(rel(Wb, apiclus1$pw)))
say("not combined: sum ratio", fmt(rel(weights(r1, "replication"), apiclus1$pw)), " mean of replicate columns", fmt(range(colMeans(as.matrix(weights(r1, "replication"))))))

say("\n== wrong declarations the package accepts without a word: mean api00 ==")
row <- function(label, right, wrong, f = ~api00) { a <- est(right, f); b <- est(wrong, f); say(sprintf("%-62s right %8.2f se %6.2f df %3.0f | wrong %8.2f se %6.2f df %3.0f | se x %4.2f, reported 95%% half-width x %4.2f", label, a[1], a[2], a[3], b[1], b[2], b[3], b[2] / a[2], qt(.975, b[3]) * b[2] / (qt(.975, a[3]) * a[2]))) }
D1 <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1)
a <- apiclus1; a$one <- 6194
row("apiclus1: cluster id left out (no fpc)", D1, svydesign(ids = ~1, weights = ~pw, data = a))
row("apiclus1: cluster id left out, fpc 6194 schools", D1, svydesign(ids = ~1, weights = ~pw, fpc = ~one, data = a))
D2 <- svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1 + fpc2, data = apiclus2)
row("apiclus2: school declared as the first stage", D2, svydesign(ids = ~snum, weights = ~pw, data = apiclus2))
options(survey.lonely.psu = "adjust")
row("apiclus1: stype declared as strata, nest = TRUE", D1, svydesign(ids = ~dnum, strata = ~stype, weights = ~pw, data = apiclus1, nest = TRUE))
options(survey.lonely.psu = "fail")
S <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat)
row("apistrat: strata left out", S, svydesign(ids = ~1, weights = ~pw, data = apistrat))
row("apistrat: strata left out, mean enrolment", S, svydesign(ids = ~1, weights = ~pw, data = apistrat), ~enroll)
q <- apistrat; q$w1 <- 1; row("apistrat: wrong weight column (all ones)", S, svydesign(ids = ~1, strata = ~stype, weights = ~w1, fpc = ~fpc, data = q))
q$iw <- 1 / q$pw; row("apistrat: selection probability used as the weight", S, svydesign(ids = ~1, strata = ~stype, weights = ~iw, fpc = ~fpc, data = q))
row("apistrat: enrolment column used as the weight", S, svydesign(ids = ~1, strata = ~stype, weights = ~enroll, fpc = ~fpc, data = q))
say("ratio of declared SE to a no-design SE (weights only), the plausibility check:")
rt <- function(d, w) SE(svymean(~api00, d)) / SE(svymean(~api00, w)); wo <- function(d) svydesign(ids = ~1, weights = ~pw, data = d)
say(fmt(c(apistrat = rt(S, wo(apistrat)), apiclus1 = rt(D1, wo(apiclus1)), apiclus2 = rt(D2, wo(apiclus2)),
  jk1_boot = rt(sv(W1, "bootstrap", scale = 1/14, rscales = rep(1, R1)), wo(apiclus1)), jk1_brr = rt(sv(W1, "BRR"), wo(apiclus1)),
  boot_jk1 = rt(sv(Wb, "JK1", scale = 199/200, rscales = rep(1, 200)), wo(apiclus1)), fay_brr = rt(sv(Wf, "BRR", data = p), wo(p)), fay = rt(sv(Wf, "Fay", data = p, rho = .5), wo(p)))),
  " order: apistrat, apiclus1, apiclus2, JK1 as bootstrap, JK1 as BRR, bootstrap as JK1, Fay as BRR, Fay right")

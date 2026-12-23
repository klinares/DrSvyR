# est_03_match_and_request.R - Match, replicate patterns, second-stage fpc, subgroups, differences.
# survey package, api datasets only. Read-only. No loops.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
say <- function(...) cat(..., "\n")
fmt <- function(x, d = 5) paste(format(as.numeric(x), digits = d, scientific = FALSE, trim = TRUE), collapse = " / ")
try1 <- function(label, expr) {
  r <- tryCatch(withCallingHandlers(expr,
    warning = function(w) { say("   [warning]", conditionMessage(w)); invokeRestart("muffleWarning") },
    message = function(m) { say("   [message]", conditionMessage(m)); invokeRestart("muffleMessage") }),
    error = function(e) { say("   [ERROR]", conditionMessage(e)); NULL })
  say(label, "->", if (is.null(r)) "stopped" else if (is.numeric(r)) fmt(r) else as.character(r)); invisible(r)
}
est <- function(d, f = ~api00) { m <- svymean(f, d, na.rm = TRUE); c(coef(m), SE(m), degf(d)) }
S <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat)
D1 <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1)
D2 <- svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1 + fpc2, data = apiclus2)

say("== second-stage fpc: error or warning? (page 15 says it stops) ==")
b <- apiclus2; i <- which(b$dnum == b$dnum[which(duplicated(b$dnum))[1]])[1]; b$fpc2[i] <- b$fpc2[i] + 5
try1("fpc2 changed for one school inside a district", est(svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1 + fpc2, data = b)))
say("fpc for fewer stages than ids (help page: later stages treated as complete)")
options(survey.lonely.psu = "adjust"); try1("  fpc1 only, two stages, lonely adjust", est(svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1, data = apiclus2)))
options(survey.lonely.psu = "fail"); try1("  fpc1 only, one stage", est(svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc1, data = apiclus2)))

say("\n== replicate pattern: ratio of each replicate weight to the main weight ==")
pat <- function(W, w) { r <- as.matrix(W) / w; u <- sort(unique(round(as.vector(r), 6))); say("   distinct ratios:", length(u), " first:", fmt(head(u, 6)), " share zero:", fmt(mean(r == 0), 3), " columns:", ncol(r)) }
dc <- svydesign(ids = ~dnum, weights = ~pw, data = apiclus1); sr <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = apistrat)
p <- apistrat[order(apistrat$stype, apistrat$snum), ]
p$h <- paste(p$stype, ave(seq_len(nrow(p)), p$stype, FUN = function(i) (seq_along(i) - 1) %/% 10)); p$psu <- ave(seq_len(nrow(p)), p$h, FUN = function(i) (seq_along(i) - 1) %/% 5 + 1)
dp <- svydesign(ids = ~psu, strata = ~h, weights = ~pw, data = p, nest = TRUE)
A <- function(d, ...) weights(as.svrepdesign(d, ...), "analysis")
say("JK1"); pat(A(dc, type = "JK1"), apiclus1$pw); say("JKn"); pat(A(sr, type = "JKn"), apistrat$pw)
say("BRR"); pat(A(dp, type = "BRR"), p$pw); say("Fay 0.5"); pat(A(dp, type = "Fay", fay.rho = .5), p$pw); say("Fay 0.3"); pat(A(dp, type = "Fay", fay.rho = .3), p$pw)
set.seed(1); say("bootstrap"); pat(A(dc, type = "bootstrap", replicates = 200), apiclus1$pw)
rp <- postStratify(as.svrepdesign(dc, type = "JK1"), ~stype, data.frame(stype = c("E", "H", "M"), Freq = c(4421, 755, 1018)))
say("JK1, each replicate post-stratified (pattern blurred)"); pat(weights(rp, "analysis"), weights(rp, "sampling"))

say("\n== Match rule: |ours - published| <= half a unit of the last published digit ==")
unit <- function(txt) 10^-nchar(sub("^[^.]*[.]?", "", txt))
hit <- function(ours, txt) abs(ours - as.numeric(txt)) <= unit(txt) / 2 + 1e-9 * max(1, abs(ours))
txt <- pdftools::pdf_text(system.file("doc", "survey.pdf", package = "survey"))
ln <- trimws(unlist(strsplit(txt, "\n"))); k <- grep("svymean|svytotal|mean +SE|total +SE|api00 |enroll ", ln); say("vignette survey.pdf, printed lines:"); cat(paste("  ", head(ln[k], 30)), sep = "\n")
say("apiclus1 documented design:", fmt(est(D1), 8), " total enrol", fmt({t <- svytotal(~enroll, D1); c(coef(t), SE(t))}, 10))
say("known population mean api00 (apipop):", fmt(mean(apipop$api00), 8), " missing", sum(is.na(apipop$api00)), " rows", nrow(apipop))
gap <- function(l, d) { e <- est(d); z <- (e[1] - mean(apipop$api00)) / e[2]; say(sprintf("%-10s ours %.2f se %.2f | population %.2f | gap %.2f = %.2f standard errors | passes the Match rule at one decimal: %s", l, e[1], e[2], mean(apipop$api00), e[1] - mean(apipop$api00), z, hit(e[1], sprintf("%.1f", mean(apipop$api00))))) }
gap("apistrat", S); gap("apiclus1", D1); gap("apiclus2", D2); gap("clus1 srs", svydesign(ids = ~1, weights = ~pw, data = apiclus1))

say("\n== which wrong declarations Match lets through; the right design's own figures, at one decimal, stand in as published ==")
wrong <- list(
  "clus1: clusters left out" = list(D1, svydesign(ids = ~1, weights = ~pw, data = apiclus1)),
  "clus1: no fpc" = list(D1, svydesign(ids = ~dnum, weights = ~pw, data = apiclus1)),
  "clus1: fpc 6194 not 757" = list(D1, svydesign(ids = ~dnum, weights = ~pw, fpc = ~I(rep(6194, 183)), data = apiclus1)),
  "clus2: school as first stage" = list(D2, svydesign(ids = ~snum, weights = ~pw, data = apiclus2)),
  "strat: strata left out" = list(S, svydesign(ids = ~1, weights = ~pw, data = apistrat)),
  "strat: weights rescaled to n" = list(S, svydesign(ids = ~1, strata = ~stype, weights = ~I(pw * 200 / 6194), fpc = ~fpc, data = apistrat)),
  "strat: weight all ones" = list(S, svydesign(ids = ~1, strata = ~stype, weights = ~I(pw * 0 + 1), fpc = ~fpc, data = apistrat)),
  "strat: one stratum's weights doubled" = list(S, svydesign(ids = ~1, strata = ~stype, weights = ~I(pw * ifelse(stype == "H", 2, 1)), fpc = ~fpc, data = apistrat)))
iwalk(wrong, function(d, n) { r <- est(d[[1]]); x <- est(d[[2]])
  say(sprintf("%-38s mean alone: %-6s mean and SE: %-6s  (ours %.3f, %.3f; right %.3f, %.3f)", n, if (hit(x[1], sprintf("%.1f", r[1]))) "PASSES" else "fails",
    if (hit(x[1], sprintf("%.1f", r[1])) && hit(x[2], sprintf("%.1f", r[2]))) "PASSES" else "fails", x[1], x[2], r[1], r[2])) })
say("SE matched on a subject variable that hides the fault: strata left out, api00 SE at 0 decimals:", hit(est(wrong[[5]][[2]])[2], sprintf("%.0f", est(S)[2])), fmt(c(est(wrong[[5]][[2]])[2], est(S)[2])))

say("\n== subgroup: subset of the design against filtering the rows first ==")
two <- function(l, sub, raw) { a <- est(sub); b <- try1(paste("  ", l, "rows filtered first"), est(raw)); say("  ", l, "subset of the design:", fmt(a)) }
two("apiclus1, high schools", subset(D1, stype == "H"), svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1[apiclus1$stype == "H", ]))
two("apistrat, awards == No", subset(S, awards == "No"), svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat[apistrat$awards == "No", ]))
tot <- function(d) { t <- svytotal(~enroll, d); c(coef(t), SE(t)) }
say("   total enrolment of high schools, apiclus1: subset", fmt(tot(subset(D1, stype == "H")), 9), " filtered", fmt(tot(svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1[apiclus1$stype == "H", ])), 9))
say("   total enrolment of schools with awards == No, apistrat: subset", fmt(tot(subset(S, awards == "No")), 9), " filtered", fmt(tot(svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat[apistrat$awards == "No", ])), 9))

say("\n== a category stored as numbers ==")
S2 <- update(S, code = as.integer(stype), fcode = factor(as.integer(stype)))
print(svymean(~code, S2)); print(svymean(~fcode, S2)); say("labels E H M are 1 2 3")

say("\n== differences ==")
by <- svyby(~api00, ~stype, D1, svymean, covmat = TRUE, na.rm = TRUE); dif <- svycontrast(by, c(E = 1, M = -1))
say("E minus M, joint:", fmt(c(coef(dif), SE(dif))), " df (clusters holding either group):", degf(subset(D1, stype %in% c("E", "M"))), " whole design:", degf(D1))
u <- update(D1, isE = factor(stype == "E")); b2 <- svyby(~api00, ~isE, u, svymean, covmat = TRUE); d2 <- svycontrast(b2, c("TRUE" = 1, "FALSE" = -1)); say("E minus everyone else:", fmt(c(coef(d2), SE(d2))))
b3 <- svyby(~I(sch.wide == "Yes"), ~awards, S, svymean, covmat = TRUE); print(coef(b3)); d3 <- svycontrast(b3, c("No:I(sch.wide == \"Yes\")TRUE" = -1, "Yes:I(sch.wide == \"Yes\")TRUE" = 1)); print(d3)
S3 <- update(S, y = as.numeric(sch.wide == "Yes")); d4 <- svycontrast(svyby(~y, ~awards, S3, svymean, covmat = TRUE), c(No = -1, Yes = 1)); say("same, from a 0/1 column:", fmt(c(coef(d4), SE(d4))))
R <- as.svrepdesign(dc, type = "JK1"); br <- svyby(~api00, ~stype, R, svymean, covmat = TRUE); say("replicate route, joint difference:", fmt({z <- svycontrast(br, c(E = 1, M = -1)); c(coef(z), SE(z))}), " without covariance:", fmt(sqrt(sum(diag(vcov(br))[c("E", "M")]))))
brn <- svyby(~api00, ~stype, R, svymean); say("replicate route, covmat not asked for:", fmt({z <- suppressWarnings(svycontrast(brn, c(E = 1, M = -1))); SE(z)}))

say("\n== Bonferroni multipliers =="); m <- c(1, 5, 10, 20, 40)
say("comparisons", fmt(m)); say("df 197", fmt(qt(1 - .025 / m, 197), 4)); say("df 14 ", fmt(qt(1 - .025 / m, 14), 4))

say("\n== counts R can compare with the documentation: rows, strata, clusters, df ==")
cnt <- function(l, d) say(sprintf("%-34s rows %d strata %d first-stage clusters %d df %d", l, nrow(d), length(unique(d$strata[, 1])), length(unique(d$cluster[, 1])), degf(d)))
cnt("apistrat right", S); cnt("apistrat strata left out", wrong[[5]][[2]]); cnt("apiclus1 right", D1); cnt("apiclus1 clusters left out", wrong[[1]][[2]]); cnt("apiclus2 right", D2); cnt("apiclus2 school first", wrong[[4]][[2]])

say("\n== the Match rule on the package vignette's printed figures (survey.pdf) ==")
tt <- svytotal(~enroll, D1)
say("mean 644.17:", hit(coef(svymean(~api00, D1)), "644.17"), " its SE 23.542:", hit(SE(svymean(~api00, D1))[1], "23.542"),
    " total 3404940:", hit(coef(tt), "3404940"), " its SE 932235:", hit(SE(tt)[1], "932235"),
    " mean 643.203822 (printed for a run on several variables together):", hit(coef(svymean(~api00, D1)), "643.203822"))

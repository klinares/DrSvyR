# est_01_checks.R - every declaration check in page 19, run on the public school samples.
# survey package, api datasets only. Read-only. No loops.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
say <- function(...) cat(..., "\n")
say("R", as.character(getRversion()), "survey", as.character(packageVersion("survey")))
fmt <- function(x) paste(format(as.numeric(x), digits = 6, scientific = FALSE, trim = TRUE), collapse = " / ")
# run one expression; print its value, or its warning, message or error word for word
try1 <- function(label, expr) {
  r <- tryCatch(withCallingHandlers(expr,
    warning = function(w) { say("   [warning]", conditionMessage(w)); invokeRestart("muffleWarning") },
    message = function(m) { say("   [message]", conditionMessage(m)); invokeRestart("muffleMessage") }),
    error = function(e) { say("   [ERROR]", conditionMessage(e)); NULL })
  say(label, "->", if (is.null(r)) "stopped" else if (is.numeric(r)) fmt(r) else as.character(r)); invisible(r)
}
est <- function(d, f = ~api00) { m <- svymean(f, d); c(coef(m), SE(m), degf(d)) }

say("\n== 1 weights: missing, negative, zero, text, all equal ==")
w <- function(v) { a <- apistrat; a$pw[1] <- v; a }
mk <- function(a, ...) svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = a, ...)
try1("correct design: mean/se/df", est(mk(apistrat)))
try1("missing weight, default", est(mk(w(NA))))
try1("missing weight, na_weights allow", est(mk(w(NA), na_weights = "allow")))
try1("missing weight, na_weights warn", est(mk(w(NA), na_weights = "warn")))
try1("negative weight", est(mk(w(-44))))
try1("zero weight", est(mk(w(0))))
d0 <- mk(w(0)); say("   zero weight: rows", nrow(d0), "cases weight>0", sum(weights(d0) > 0), "df", degf(d0))
a <- apistrat; a$pw <- as.character(a$pw); try1("weight stored as text", est(mk(a)))
a <- apistrat; a$pw <- factor(a$pw); try1("weight stored as factor", est(mk(a)))
a <- apistrat; a$pw[a$stype == "H"] <- 0; try1("whole stratum at weight zero", est(mk(a)))

say("\n== 2 strata and clusters: missing, swapped, repeated codes ==")
a <- apiclus1; a$dnum[1] <- NA; try1("missing cluster id", est(svydesign(ids = ~dnum, weights = ~pw, data = a)))
a <- apistrat; a$stype[1] <- NA; try1("missing stratum", est(mk(a)))
try1("a column that does not exist", est(svydesign(ids = ~nosuch, weights = ~pw, data = apiclus1)))
try1("a misspelt argument (stratum =)", est(svydesign(ids = ~1, stratum = ~stype, weights = ~pw, data = apistrat)))
# apistrat with invented cluster codes that restart in each stratum: 1..k inside E, H, M
b <- apistrat; b$cl <- ave(seq_len(nrow(b)), b$stype, FUN = function(i) (seq_along(i) - 1) %/% 5 + 1)
b$clu <- paste(b$stype, b$cl); say("clusters if codes are read as they stand:", length(unique(b$cl)), " true:", length(unique(b$clu)))
try1("codes repeat, nest = FALSE", est(svydesign(ids = ~cl, strata = ~stype, weights = ~pw, data = b)))
try1("codes repeat, nest = FALSE, check.strata = FALSE", est(svydesign(ids = ~cl, strata = ~stype, weights = ~pw, data = b, check.strata = FALSE)))
try1("codes repeat, nest = TRUE", est(svydesign(ids = ~cl, strata = ~stype, weights = ~pw, data = b, nest = TRUE)))
try1("codes already unique, nest = FALSE", est(svydesign(ids = ~clu, strata = ~stype, weights = ~pw, data = b)))
try1("codes already unique, nest = TRUE", est(svydesign(ids = ~clu, strata = ~stype, weights = ~pw, data = b, nest = TRUE)))
try1("codes repeat, strata not declared", est(svydesign(ids = ~cl, weights = ~pw, data = b)))
say("apiclus1: a stratum that cuts across clusters (stype declared as strata)")
try1("  nest = FALSE", est(svydesign(ids = ~dnum, strata = ~stype, weights = ~pw, data = apiclus1)))
try1("  nest = TRUE", { options(survey.lonely.psu = "adjust"); r <- est(svydesign(ids = ~dnum, strata = ~stype, weights = ~pw, data = apiclus1, nest = TRUE)); options(survey.lonely.psu = "fail"); r })

say("\n== 3 one cluster in a stratum, each option ==")
L <- apistrat; keep <- c(which(L$stype != "H"), which(L$stype == "H")[1]); L <- L[keep, ]
dl <- try1("svydesign itself", { dl <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = L); class(dl)[1] })
dl <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = L)
say("option as shipped:", getOption("survey.lonely.psu"), " adjust.domain.lonely:", getOption("survey.adjust.domain.lonely"))
walk(c("fail", "remove", "certainty", "adjust", "average", "typo"), function(o) { options(survey.lonely.psu = o); try1(paste("  option", o), est(dl)) })
options(survey.lonely.psu = "fail")
Lf <- L; Lf$fpc[Lf$stype == "H"] <- 1
try1("the lone cluster marked with certainty by fpc = 1, option fail", est(svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = Lf)))
try1("the lone cluster with its true fpc 755, option fail", est(svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = L)))
say("one case of a stratum inside a group")
ds <- mk(apistrat); ds <- update(ds, g = as.integer(stype != "H" | seq_along(stype) == which(stype == "H")[1]))
walk(c(FALSE, TRUE), function(z) { options(survey.adjust.domain.lonely = z, survey.lonely.psu = "adjust"); try1(paste("  adjust.domain.lonely", z, "(psu adjust)"), est(subset(ds, g == 1))) })
options(survey.adjust.domain.lonely = FALSE, survey.lonely.psu = "fail"); try1("  option fail, adjust.domain.lonely FALSE", est(subset(ds, g == 1)))

say("\n== 4 finite population correction ==")
f <- function(v) { a <- apistrat; a$fpc <- v; a }
try1("true sizes", est(mk(apistrat)))
try1("none", est(svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = apistrat)))
try1("size smaller than sample (40 for 50 or 100 schools)", est(mk(f(40))))
try1("size equal to the sample in one stratum", { a <- apistrat; a$fpc[a$stype == "H"] <- 50; est(mk(a)) })
try1("size varies within a stratum", { a <- apistrat; a$fpc[1] <- a$fpc[1] + 5; est(mk(a)) })
try1("fractions, correct", est(mk(f(ave(rep(1, 200), apistrat$stype, FUN = length) / apistrat$fpc))))
try1("fraction above 1 (percent typed: 2.26, 6.6, 4.9)", est(mk(f(100 * ave(rep(1, 200), apistrat$stype, FUN = length) / apistrat$fpc))))
try1("missing fpc", { a <- apistrat; a$fpc[1] <- NA; est(mk(a)) })
try1("total population (6194) in every stratum", est(mk(f(6194))))
try1("apiclus1: number of schools (6194) in place of number of districts (757)", { a <- apiclus1; a$fpc <- 6194; est(svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = a)) })
try1("apiclus1: correct 757 districts", est(svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1)))

say("\n== 5 weight scale ==")
s <- apistrat; s$pw <- s$pw * nrow(s) / sum(s$pw)
say("sum of weights: apistrat", fmt(sum(apistrat$pw)), " rescaled", fmt(sum(s$pw)), " apiclus1", fmt(sum(apiclus1$pw)), " apiclus2", fmt(sum(apiclus2$pw)), " population", nrow(apipop))
try1("mean, population weights", est(mk(apistrat))); try1("mean, weights summing to n", est(mk(s)))
tt <- function(d) { t <- svytotal(~enroll, d); c(coef(t), SE(t)) }
try1("total enrolment, population weights", tt(mk(apistrat))); try1("total enrolment, weights summing to n", tt(mk(s)))
say("true total enrolment (rows with a value):", sum(apipop$enroll, na.rm = TRUE), " missing in population:", sum(is.na(apipop$enroll)), " missing in apistrat:", sum(is.na(apistrat$enroll)))

say("\n== 6 stages ==")
c2 <- function(ids, fpc = NULL, ...) svydesign(ids = ids, fpc = fpc, weights = ~pw, data = apiclus2, ...)
try1("two stages, both fpc (documented)", est(c2(~dnum + snum, ~fpc1 + fpc2)))
try1("two stages, no fpc", est(c2(~dnum + snum)))
try1("first stage only, no fpc", est(c2(~dnum)))
try1("first stage only, fpc1", est(c2(~dnum, ~fpc1)))
try1("two stages, fpc1 only", est(c2(~dnum + snum, ~fpc1)))
try1("stages in the wrong order", est(c2(~snum + dnum, ~fpc2 + fpc1)))
try1("stages in the wrong order, no fpc", est(c2(~snum + dnum)))
try1("clusters left out", est(c2(~1)))

# est_11_draft4.R - what survey 4.5 does with a cluster taken whole when no population size is declared. api data only; weight and sizes invented. No loops.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
say <- function(...) cat(..., "\n")
f <- function(x, d = 8) paste(format(as.numeric(x), digits = d, scientific = FALSE, trim = TRUE), collapse = " / ")
try1 <- function(label, code) {
  w <- character(0)
  r <- tryCatch(withCallingHandlers({ v <- code; f(v) }, warning = function(c) { w <<- c(w, conditionMessage(c)); invokeRestart("muffleWarning") }),
                error = function(e) paste("STOPS:", conditionMessage(e)))
  say(label, "->", r, if (length(w)) paste("| WARNS:", paste(unique(w), collapse = " ; ")) else "| no warning")
}
est <- function(d, m = ~api00) { a <- svymean(m, d); c(coef(a), SE(a), degf(d)) }
tot <- function(d, m = ~enroll) { a <- svytotal(m, d, na.rm = TRUE); c(coef(a), SE(a), degf(d)) }
say("survey", as.character(packageVersion("survey")), "; single-cluster option", getOption("survey.lonely.psu"))
say("== source: how sizes are read, and what one stratum adds =="); print(survey:::as.fpc); print(survey:::onestrat)

z <- apiclus1; big <- as.integer(names(which.max(table(z$dnum)))); ce <- z$dnum == big
z$w <- ifelse(ce, 1, z$pw); z$st <- ifelse(ce, "certain", "rest")
one <- function(fp = NULL) { z$fp <- fp; if (is.null(fp)) svydesign(ids = ~dnum, strata = ~st, weights = ~w, data = z) else svydesign(ids = ~dnum, strata = ~st, weights = ~w, fpc = ~fp, data = z) }
say("\n== 1 one stage, largest district taken whole, its own stratum ==")
hand <- function() { r <- (z$api00 - weighted.mean(z$api00, z$w)) * z$w / sum(z$w); u <- tapply(r[!ce], z$dnum[!ce], sum); m <- length(u); sqrt(m / (m - 1) * sum((u - mean(u))^2)) }
say("by hand, the other districts only, no population size:", f(hand()))
try1("no sizes at all", est(one()))
try1("size 1 for it, Inf elsewhere", est(one(ifelse(ce, 1, Inf))))
walk(c(1e-12, 1e-9, 1e-8, 1e-7, 1e-6, 1e-4), function(e) try1(paste("fraction 1 for it,", e, "elsewhere"), est(one(ifelse(ce, 1, e)))))
walk(c(1e6, 1e9, 1e11), function(n) try1(paste("size 1 for it, size", n, "elsewhere"), est(one(ifelse(ce, 1, n)))))
try1("fraction 1 for it, 0 elsewhere", est(one(ifelse(ce, 1, 0))))
try1("size 1 for it, a missing size elsewhere", est(one(ifelse(ce, 1, NA))))
g <- one(ifelse(ce, 1, 1e-8))
try1("group inside it, fraction 1e-8 elsewhere", est(subset(g, st == "certain")))
try1("total enrolment, fraction 1e-8", tot(g))
try1("total enrolment, fraction 1e-12", tot(one(ifelse(ce, 1, 1e-12))))

say("\n== 2 apiclus2: units drawn inside the certain district, no sizes declared (one weight raised as in run 07) ==")
k <- apiclus2; b2 <- as.integer(names(which.max(table(k$dnum)))); c2 <- k$dnum == b2; k$st <- ifelse(c2, "certain", "rest"); k$w9 <- ifelse(c2, k$pw * 10, k$pw)
k$u <- ifelse(c2, paste("s", k$snum), paste("d", k$dnum))
try1("its schools as units, no sizes", est(svydesign(ids = ~u + snum, strata = ~st, weights = ~w9, data = k)))
try1("the same, first stage only", est(svydesign(ids = ~u, strata = ~st, weights = ~w9, data = k)))

say("\n== 3 apiclus2, two stages declared, no sizes, the district taken whole ==")
k$g1 <- ifelse(c2, 1, Inf); k$g2 <- k$g1; k$n2 <- ifelse(c2, sum(c2), Inf)
try1("no sizes", est(svydesign(ids = ~dnum + snum, strata = ~st, weights = ~w9, data = k)))
try1("size 1 and Inf, first stage only, both stages passed", est(svydesign(ids = ~dnum + snum, strata = ~st, weights = ~w9, fpc = ~g1, data = k)))
try1("size 1 and Inf, only the first stage passed", est(svydesign(ids = ~dnum, strata = ~st, weights = ~w9, fpc = ~g1, data = k)))
try1("sizes at both stages (second: its own count, Inf elsewhere)", est(svydesign(ids = ~dnum + snum, strata = ~st, weights = ~w9, fpc = ~g1 + n2, data = k)))
hk <- function(st, u, use) { r <- (k$api00 - weighted.mean(k$api00, k$w9)) * k$w9 / sum(k$w9)
  sqrt(sum(map_dbl(use, function(s) { i <- st == s; v <- tapply(r[i], u[i], sum); m <- length(v); m / (m - 1) * sum((v - mean(v))^2) }))) }
say("by hand, the other districts only:", f(hk(k$st, k$dnum, "rest")))

say("\n== 4 one district taken whole and one with schools drawn inside it, no sizes ==")
nx <- as.integer(names(sort(table(k$dnum), decreasing = TRUE))[2]); c3 <- k$dnum == nx
say("schools in the second one:", sum(c3)); k$st4 <- ifelse(c2, "whole", ifelse(c3, "drawn", "rest")); k$u4 <- ifelse(c3, paste("s", k$snum), paste("d", k$dnum))
try1("only the first stage passed, size 1 for the whole one, Inf elsewhere", est(svydesign(ids = ~u4, strata = ~st4, weights = ~w9, fpc = ~g1, data = k)))
say("by hand:", f(hk(k$st4, k$u4, c("drawn", "rest"))))

say("\n== 5 edges ==")
z2 <- z[ce | z$dnum == z$dnum[!ce][1], ]; z2$fp <- ifelse(z2$dnum == big, 1, Inf)
try1("one unmarked cluster left in the old stratum, size Inf", est(svydesign(ids = ~dnum, strata = ~st, weights = ~w, fpc = ~fp, data = z2)))
z$all1 <- 1
try1("every cluster taken whole, size 1 for all", est(svydesign(ids = ~dnum, strata = ~dnum, weights = ~w, fpc = ~all1, data = z)))

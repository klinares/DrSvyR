# est_crit_statistics_2.R - critic's runs, part 2. api datasets only. No loops.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
say <- function(...) cat(..., "\n")
f <- function(x, d = 6) paste(format(as.numeric(x), digits = d, scientific = FALSE, trim = TRUE), collapse = " / ")
try1 <- function(l, e) { r <- tryCatch(withCallingHandlers(e, warning = function(w) { say("  [warning]", conditionMessage(w)); invokeRestart("muffleWarning") }), error = function(e) { say("  [ERROR]", conditionMessage(e)); NULL }); say(l, "->", if (is.null(r)) "stopped" else f(r)); invisible(r) }
est <- function(d, m = ~api00) { a <- svymean(m, d, na.rm = TRUE); c(coef(a), SE(a), degf(d)) }
tot <- function(d, m = ~enroll) { a <- svytotal(m, d, na.rm = TRUE); c(coef(a), SE(a)) }
S <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat)
D1 <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1)

say("== H difference with a missing outcome: svyby covmat against a hand-built linearised value ==")
z <- apiclus1; z$y <- z$api00; z$y[z$dnum == z$dnum[1] | seq_len(nrow(z)) %% 7 == 0] <- NA
hand <- function(z, a, b, fp) { ok <- !is.na(z$y); u <- function(g) { i <- ok & z$stype == g; m <- sum(z$pw[i] * z$y[i]) / sum(z$pw[i]); list(m = m, u = ifelse(i, z$pw * (ifelse(i, z$y, 0) - m) / sum(z$pw[i]), 0)) }
  A <- u(a); B <- u(b); t <- tapply(A$u - B$u, z$dnum, sum); n <- length(t); c(A$m - B$m, sqrt((1 - n / fp) * n / (n - 1) * sum((t - mean(t))^2))) }
dz <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = z); pz <- postStratify(dz, ~stype, data.frame(stype = c("E", "H", "M"), Freq = c(4421, 755, 1018)))
ct <- function(d) { q <- svycontrast(svyby(~y, ~stype, d, svymean, covmat = TRUE, na.rm = TRUE), c(E = 1, M = -1)); c(coef(q), SE(q)) }
say("hand:", f(hand(z, "E", "M", 757))); try1("svyby covmat, na.rm", ct(dz)); try1("post-stratified, svyby covmat", ct(pz))
say("degrees of freedom: group rows including missing outcomes", degf(subset(dz, stype %in% c("E", "M"))), " only cases with an outcome", degf(subset(dz, stype %in% c("E", "M") & !is.na(y))))
say("high schools: df with missing kept / dropped", degf(subset(dz, stype == "H")), degf(subset(dz, stype == "H" & !is.na(y))))

say("== I 'everyone else' when the group variable has missing values ==")
g <- apistrat; g$aw <- as.character(g$awards); g$aw[g$stype == "H" & g$awards == "No"] <- NA
A <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = g)
dd <- function(d, v) { d <- update(d, k = factor(v)); q <- svycontrast(svyby(~api00, ~k, d, svymean, covmat = TRUE), c("TRUE" = 1, "FALSE" = -1)); c(coef(q), SE(q)) }
say("rows with group missing", sum(is.na(g$aw))); try1("group == A (missing left out)", dd(A, g$aw == "Yes")); try1("group %in% A (missing counted as everyone else)", dd(A, g$aw %in% "Yes"))

say("== J design effect: definitions, and weights that sum to n ==")
Sn <- svydesign(ids = ~1, strata = ~stype, weights = ~I(pw * 200 / 6194), fpc = ~fpc, data = apistrat)
de <- function(d, t) { q <- svymean(~api00, d, deff = t); deff(q) }
try1("population weights, deff TRUE", de(S, TRUE)); try1("population weights, replace", de(S, "replace")); try1("weights sum to n, deff TRUE", de(Sn, TRUE)); try1("weights sum to n, replace", de(Sn, "replace"))
say("== K effective number of cases for a count, three readings of 'the design effect of the count' ==")
cn <- function(l, d, cond) { d <- update(d, k = as.numeric(cond(d$variables))); n <- sum(d$variables$k); a <- svytotal(~k, d, deff = TRUE); b <- svytotal(~k, d, deff = "replace"); m <- svymean(~k, d); p <- coef(m); N <- nrow(d$variables)
  say(l, ": cases", n, " estimate", f(coef(a)), " SE", f(SE(a)), " deff WOR / WR total / WR mean:", f(c(deff(a), deff(b), SE(m)^2 / (p * (1 - p) / N)), 4), " effective cases", f(n / c(deff(a), deff(b), SE(m)^2 / (p * (1 - p) / N)), 4)) }
cn("clus1 elementary", D1, function(x) x$stype == "E"); cn("clus1 middle", D1, function(x) x$stype == "M"); cn("clus1 year-round", D1, function(x) x$yr.rnd == "Yes"); cn("clus1 not eligible", D1, function(x) x$awards == "No"); cn("clus1 high", D1, function(x) x$stype == "H")

say("== L a yes/no item typed as number against category ==")
v <- function(d, l) { k <- d$variables$k; n <- sum(!is.na(k)); m <- svymean(~k, d); p <- coef(m); s <- SE(m); df <- degf(d); ne <- min(n, p * (1 - p) / s^2 * (qt(.975, n - 1) / qt(.975, df))^2); x <- p * ne
  say(l, ": n", n, " yes", sum(k), " df", df, " p", f(p, 4), " t interval", f(p + c(-1, 1) * qt(.975, df) * s, 4), " Korn-Graubard", f(c(qbeta(.025, x, ne - x + 1), qbeta(.975, x + 1, ne - x)), 4)) }
u <- update(S, k = as.numeric(full < 60)); v(u, "apistrat fully qualified teachers below 60%"); v(subset(u, stype == "H"), "  high schools"); v(subset(u, stype == "M"), "  middle"); u <- update(D1, k = as.numeric(emer > 30)); v(u, "apiclus1 emergency teachers above 30%")
u <- update(S, k = as.numeric(ell > 70)); v(u, "apistrat ell above 70"); v(subset(u, stype == "E"), "  elementary")

say("== M calibrate.formula with raking ==")
dc <- D1; pop1 <- data.frame(stype = c("E", "H", "M"), Freq = c(4421, 755, 1018)); t2 <- table(apipop$sch.wide); pop2 <- data.frame(sch.wide = names(t2), Freq = as.numeric(t2))
rk <- rake(dc, list(~stype, ~sch.wide), list(pop1, pop2), control = list(maxit = 100, epsilon = 1e-8)); q <- apiclus1; q$cw <- weights(rk)
sh <- function(d) c(tot(d)[2], tot(d, ~I(as.numeric(stype == "E")))[2], tot(d, ~I(as.numeric(sch.wide == "Yes")))[2], est(d)[2])
say("order: SE total enrolment, SE elementary, SE sch.wide, SE mean api00"); try1("rake()", sh(rk)); try1("calibrate.formula, both margins", sh(svydesign(ids = ~dnum, weights = ~cw, fpc = ~fpc, data = q, calibrate.formula = ~stype + sch.wide))); try1("fixed", sh(svydesign(ids = ~dnum, weights = ~cw, fpc = ~fpc, data = q)))
gr <- calibrate(dc, ~stype + sch.wide, c(`(Intercept)` = 6194, stypeH = 755, stypeM = 1018, sch.wideYes = as.numeric(t2["Yes"]))); try1("calibrate() linear", sh(gr))

say("== N adjust_domain when only the group has single clusters ==")
b <- apistrat[order(apistrat$stype, apistrat$snum), ]; b$h <- paste(b$stype, ave(seq_len(nrow(b)), b$stype, FUN = function(i) (seq_along(i) - 1) %/% 10)); b$c <- ave(seq_len(nrow(b)), b$h, FUN = function(i) (seq_along(i) - 1) %/% 5 + 1)
b$grp <- (b$c == 1 | b$stype == "E"); bd <- svydesign(ids = ~c, strata = ~h, weights = ~pw, data = b, nest = TRUE)
opt <- function(lp, ad) { options(survey.lonely.psu = lp, survey.adjust.domain.lonely = ad); try1(paste("group, lonely", lp, "adjust_domain", ad), est(subset(bd, grp))) }
opt("fail", FALSE); opt("fail", TRUE); opt("adjust", FALSE); opt("adjust", TRUE); opt("average", FALSE); opt("average", TRUE)

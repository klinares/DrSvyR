# fix_16_checks.R - re-runs every figure marked [run] in 16_report_rules.md.
# Read-only. survey package, api datasets only. No loops.
suppressPackageStartupMessages(library(survey))
data(api)
say <- function(...) cat(..., "\n")
say("R", as.character(getRversion()), " survey", as.character(packageVersion("survey")))

dc <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
ds <- svydesign(id = ~1, strata = ~stype, weights = ~pw, data = apistrat, fpc = ~fpc)

# ---- the tool's own Korn and Graubard interval (sketch) --------------------
kg <- function(p, v, n, df, cap = TRUE, level = .95) {
  a <- (1 - level) / 2
  edge <- p <= 0 || p >= 1
  n_raw <- if (edge) n else p * (1 - p) / v                       # n / design effect
  n_star <- if (edge) n else n_raw * (qt(a, n - 1) / qt(a, df))^2 # adjusted for df
  n_e <- if (cap) min(n, n_raw) else n_raw
  n_s <- if (cap) min(n, n_star) else n_star
  x <- p * n_s
  lo <- if (p <= 0) 0 else qbeta(a, x, n_s - x + 1)
  hi <- if (p >= 1) 1 else qbeta(1 - a, x + 1, n_s - x)
  c(p = p, n = n, df = df, n_raw = n_raw, n_e = n_e, n_star = n_s,
    lo = lo, hi = hi, width = hi - lo, rel = (hi - lo) / p)
}
kg_design <- function(f, des, cap = TRUE) {
  m <- svymean(f, des, na.rm = TRUE)
  k <- length(coef(m))
  kg(as.numeric(coef(m))[k], vcov(m)[k, k], sum(weights(des, "sampling") != 0), degf(des), cap)
}
pkg <- function(f, des) { x <- svyciprop(f, des, method = "beta"); c(as.numeric(x), as.numeric(attr(x, "ci"))) }

say("\n== Rule 2 =="); hs <- subset(dc, stype == "H")
say("df whole", degf(dc), " H:", degf(hs), " n H", sum(weights(hs) != 0),
    " clusters H", length(unique(apiclus1$dnum[apiclus1$stype == "H"])))
say("t7", qt(.975, 7), " narrow by", 1 - qnorm(.975) / qt(.975, 7))
m <- svymean(~api00, ds); print(coef(m)); print(SE(m)); print(confint(m)); print(confint(m, df = degf(ds)))
say("svyby confint (normal) vs hand t for H")
b <- svyby(~api00, ~stype, dc, svymean); print(confint(b)["H", ]); print(confint(svymean(~api00, hs), df = degf(hs)))

say("\n== Rule 3: 3 of 14, variable full ==")
cut <- sort(apiclus1$full[apiclus1$stype == "H"], decreasing = TRUE)[4]
f <- as.formula(paste0("~I(full > ", cut, ")")); say("cut", cut)
mm <- svyciprop(f, hs, method = "mean", df = degf(hs)); print(attr(mm, "ci"))
say("package"); print(pkg(f, hs)); say("own"); print(round(kg_design(f, hs), 4))

say("\n== 0 events: upper limit by n ==")
print(sapply(c(12, 30, 40, 71, 72), function(n) c(n = n, upper = qbeta(.975, 1, n))))
say("package at 0% (beta, logit)")
z <- function(meth) tryCatch(as.numeric(attr(svyciprop(~I(api00 > 2000), ds, method = meth), "ci")),
  error = function(e) paste("ERROR", conditionMessage(e)), warning = function(w) paste("WARNING", conditionMessage(w)))
print(z("beta")); print(z("logit"))

say("\n== zero-variance proportion: stratifier ==")
sv <- svymean(~I(stype == "E"), ds); print(sv); print(pkg(~I(stype == "E"), ds))
print(round(kg_design(~I(stype == "E"), ds), 4))
say("population share E:", mean(apipop$stype == "E"))

say("\n== design effect below 1: sch.wide ==")
print(pkg(~I(sch.wide == "Yes"), ds)); print(round(kg_design(~I(sch.wide == "Yes"), ds, FALSE), 4)); print(round(kg_design(~I(sch.wide == "Yes"), ds), 4))

say("\n== post-stratified ==")
pop <- data.frame(stype = c("E", "H", "M"), Freq = c(4421, 755, 1018))
dp <- postStratify(dc, ~stype, pop)
gH <- subset(dp, stype == "H"); say("rows H", nrow(gH), " cases", sum(weights(gH) != 0), " df", degf(gH))
f2 <- ~I(sch.wide == "Yes"); mH <- svymean(f2, gH); pH <- as.numeric(coef(mH))[2]; vH <- vcov(mH)[2, 2]
say("p", pH, " raw", pH * (1 - pH) / vH,
    " pkg n:", pH * (1 - pH) / vH * (qt(.025, nrow(gH) - 1) / qt(.025, degf(gH)))^2,
    " right n uncapped:", pH * (1 - pH) / vH * (qt(.025, 13) / qt(.025, degf(gH)))^2)
gM <- subset(dp, awards == "No"); say("awards No rows", nrow(gM), " cases", sum(weights(gM) != 0), " df", degf(gM))
f3 <- ~I(comp.imp == "Yes"); print(pkg(~I(both == "No" & yr.rnd == "No"), gM));
f4 <- ~I(yr.rnd == "No"); print(pkg(f4, gM)); print(round(kg_design(f4, gM), 4))

say("\n== control total: fixed weights vs post-stratified ==")
d_fixed <- svydesign(id = ~dnum, weights = weights(dp), data = apiclus1, fpc = ~fpc)
print(svytotal(~stype, dp)); print(svytotal(~stype, d_fixed))
print(svymean(~api00, dp)); print(svymean(~api00, d_fixed));
print(svytotal(~enroll, dp)); print(svytotal(~enroll, d_fixed))

say("\n== rule 1 for means: RSE and zero ==")
d2 <- update(ds, c650 = api00 - 650); q <- svymean(~api00 + c650, d2); print(SE(q) / coef(q))

say("\n== complement example ==")
print(round(kg(.05, .05 * .95 / 120, 200, 40), 4)); print(round(kg(.95, .05 * .95 / 120, 200, 40), 4))

say("\n== counts, No. 200: log t interval ==")
cnt <- function(f, des) {
  t <- svytotal(f, des, deff = TRUE); k <- length(coef(t)); est <- as.numeric(coef(t))[k]; s <- as.numeric(SE(t))[k]
  de <- as.numeric(deff(t))[k]; ev <- model.frame(f, model.frame(des))[[1]]; n <- sum(ev & weights(des) != 0)
  ne <- min(n, n / de); df <- ne - 1; ci <- exp(log(est) + c(-1, 1) * qt(.975, df) * s / est)
  c(est = est, se = s, rse = s / est, deff = de, n = n, n_e = ne, lo = ci[1], hi = ci[2], rel = diff(ci) / est)
}
print(round(cnt(~I(awards == "Yes" & stype == "H"), ds), 3))
print(round(cnt(~I(yr.rnd == "Yes"), ds), 3))
print(round(cnt(~I(yr.rnd == "Yes"), dc), 3))
print(round(cnt(~I(api00 > 850), ds), 3))
say("relative width of the log t interval at RSE 30%, by df")
print(sapply(c(9, 14, 29, 60), function(df) c(df = df, rel = 2 * sinh(qt(.975, df) * .3))))

say("\n== rule 4: rows dropped first ==")
a1 <- apiclus1; a1$y <- a1$api00; a1$y[a1$dnum == a1$dnum[1]] <- NA
full <- svydesign(id = ~dnum, weights = ~pw, data = a1, fpc = ~fpc)
print(SE(svymean(~y, subset(full, !is.na(y))))); print(SE(svymean(~y, svydesign(id = ~dnum, weights = ~pw, data = a1[!is.na(a1$y), ], fpc = ~fpc))))
s2 <- apistrat; s2$y <- s2$api00; hh <- which(s2$stype == "H"); s2$y[hh[-1]] <- NA
say("strata: one H case left. subset:"); print(SE(svymean(~y, subset(svydesign(id = ~1, strata = ~stype, weights = ~pw, data = s2, fpc = ~fpc), !is.na(y)))))
say("rows dropped first:"); print(tryCatch(SE(svymean(~y, svydesign(id = ~1, strata = ~stype, weights = ~pw, data = s2[!is.na(s2$y), ], fpc = ~fpc))), error = function(e) conditionMessage(e)))
say("options:", getOption("survey.lonely.psu"), format(getOption("survey.adjust.domain.lonely")))

say("\n== rule 6 ==")
p <- c(.012, .020, .030); print(p.adjust(p, "holm")); print(p.adjust(p, "bonferroni"))
bb <- svyby(~api00, ~awards, ds, svymean, covmat = TRUE); con <- svycontrast(bb, c(Yes = 1, No = -1)); print(con); print(confint(con, df = degf(ds)))
print(cbind(coef(bb), SE(bb))); say("df by group", degf(subset(ds, awards == "Yes")), degf(subset(ds, awards == "No")))
bc <- svyby(~api00, ~stype, dc, svymean, covmat = TRUE); print(vcov(bc)); cc <- svycontrast(bc, c(E = 1, H = 0, M = -1)); print(cc); say("ignoring covariance", sqrt(sum(diag(vcov(bc))[c("E", "M")])))
say("Bonferroni t multiplier, 3 comparisons, df 197:", qt(1 - .05 / 6, 197), " vs ", qt(.975, 197))

say("\n== rule 10, 14, 11 ==")
print(deff(svymean(~api00, ds, deff = TRUE))); print(deff(svymean(~api00, ds, deff = "replace")))
set.seed(1); say("bootstrap 50 df", degf(as.svrepdesign(ds, type = "bootstrap", replicates = 50)), " design", degf(ds))
say("\n== rule 12: weights scaled to sample size =="); say("sum pw", sum(apistrat$pw), " N", nrow(apipop))

say("\n== own function against the package where no cap applies (they should agree) ==")
print(pkg(~I(awards == "Yes"), dc)); print(round(kg_design(~I(awards == "Yes"), dc), 7))

say("\n== post-stratified group of 30 or more, no cap: package rows against true cases ==")
print(pkg(~I(stype == "M"), gM)); print(round(kg_design(~I(stype == "M"), gM), 4))
vv <- c("sch.wide", "comp.imp", "yr.rnd"); print(lapply(vv, function(v) { g <- as.formula(paste0("~I(", v, " == 'Yes')")); rbind(pkg(g, gM), kg_design(g, gM)[c("p", "lo", "hi")], kg_design(g, gM)[c("n", "n_raw", "n_star")]) }))
say("adjustment ratio 53 cases against 183 rows:", (qt(.975, 52) / qt(.975, 182))^2, " 30 cases against very many rows:", (qt(.975, 29) / qnorm(.975))^2)

say("\n== events at the edges ==")
edge <- function(p, n) round(kg(p, 0, n, 40), 4)
print(rbind(`0/30` = edge(0, 30), `30/30` = edge(1, 30), `0/72` = edge(0, 72), `0/29` = edge(0, 29)))

say("\n== RSE at which the log t interval reaches 160 percent, by n =="); print(sapply(c(10, 30, 1000), function(n) asinh(.8) / qt(.975, n - 1)))
say("RSE of a variance on 8 df:", sqrt(2 / 8))
say("missing api00 in apistrat:", sum(is.na(apistrat$api00)))
say("signif:", signif(c(9.408941, 11.85663, 15.33477, 19.399), 2), "| column rule:", formatC(c(9.408941, 11.85663, 15.33477, 19.399), format = "f", digits = 1))

say("\n== added for the settings, counts and replicate rules ==")
say("Bonferroni multiplier, 40 comparisons, df 197:", qt(1 - .05 / 80, 197))
rw <- as.svrepdesign(dc, type = "JK1")
rd <- svrepdesign(data = apiclus1, weights = ~pw, repweights = weights(rw, "analysis"), type = "JK1",
  combined.weights = TRUE, scale = rw$scale, rscales = rw$rscales, mse = TRUE, degf = 14)
say("declared df 14; on the high schools:", degf(subset(rd, stype == "H")), " not declared:", degf(subset(rw, stype == "H")))
say("clusters per stratum inside a group, H stratum reduced to one case:")
s3 <- s2[!is.na(s2$y), ]; print(table(s3$stype)); g3 <- subset(svydesign(id = ~1, strata = ~stype, weights = ~pw, data = s2, fpc = ~fpc), !is.na(y)); say("df", degf(g3))
say("group mean with H alone, one case: SE"); print(tryCatch(SE(svymean(~y, subset(g3, stype == "H"))), error = function(e) conditionMessage(e)))
m1 <- svymean(~I(awards == "Yes"), ds); k1 <- pkg(~I(awards == "Yes"), ds); o1 <- kg_design(~I(awards == "Yes"), ds); print(k1); print(round(o1, 4))

# ---- figures quoted in rules 1 and 3, rounded once, from unrounded values ----
say("\n== rules 1 and 3 at one decimal, percent, from unrounded values ==")
pct <- function(label, x) say(label, paste(sprintf("%.1f", 100 * x), collapse = " / "))
pct("complement, 5%: estimate / low / high:", kg(.05, .05 * .95 / 120, 200, 40)[c("p", "lo", "hi")])
pct("complement, 95%: estimate / low / high:", kg(.95, .05 * .95 / 120, 200, 40)[c("p", "lo", "hi")])
pct("sch.wide, package:", pkg(~I(sch.wide == "Yes"), ds))
pct("sch.wide, tool:", kg_design(~I(sch.wide == "Yes"), ds)[c("p", "lo", "hi")])
pct("elementary share, package:", pkg(~I(stype == "E"), ds))
pct("elementary share, tool:", kg_design(~I(stype == "E"), ds)[c("p", "lo", "hi")])
pct("comp.imp, awards No, post-stratified, package:", pkg(~I(comp.imp == "Yes"), gM))
pct("comp.imp, awards No, post-stratified, tool:", kg_design(~I(comp.imp == "Yes"), gM)[c("p", "lo", "hi")])
pct("3 of 14 high schools, plain t, low / high:", as.numeric(attr(mm, "ci")))
pct("3 of 14 high schools, package:", pkg(f, hs))
pct("3 of 14 high schools, tool:", kg_design(f, hs)[c("p", "lo", "hi")])
pct("0 of 40 and 0 of 30, upper limit:", c(kg(0, 0, 40, 40)["hi"], kg(0, 0, 30, 40)["hi"]))

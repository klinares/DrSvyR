suppressMessages(library(survey))
data(api)
dclus1 <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
hs <- subset(dclus1, stype == "H")
H <- apiclus1[apiclus1$stype == "H", ]
# candidate thresholds giving 3 of 14
num <- c("api00", "api99", "meals", "ell", "mobility", "pct.resp", "avg.ed", "full", "emer", "enroll")
cands <- do.call(rbind, lapply(num, function(v) {
  x <- sort(H[[v]], decreasing = TRUE)
  if (length(unique(x)) < 4) return(NULL)
  data.frame(v = v, cut = x[4], n = sum(H[[v]] > x[4], na.rm = TRUE))
}))
cands <- cands[cands$n == 3, ]
out <- do.call(rbind, lapply(seq_len(nrow(cands)), function(i) {
  f <- as.formula(paste0("~I(", cands$v[i], ">", cands$cut[i], ")"))
  mn <- svyciprop(f, hs, method = "mean", df = degf(hs))
  mn_norm <- svyciprop(f, hs, method = "mean", df = Inf)
  kg <- svyciprop(f, hs, method = "beta")
  data.frame(v = cands$v[i], p = round(100 * as.numeric(mn), 1),
    mean_t_lo = round(100 * attr(mn, "ci")[1], 1),
    mean_norm_lo = round(100 * attr(mn_norm, "ci")[1], 1),
    kg_lo = round(100 * attr(kg, "ci")[1], 1), kg_hi = round(100 * attr(kg, "ci")[2], 1))
}))
print(out)

# n.eff capping: does survey cap n.eff at n?
f <- as.formula(paste0("~I(", cands$v[1], ">", cands$cut[1], ")"))
m <- svymean(f, hs)
p <- coef(m)[2]; v <- vcov(m)[2, 2]
cat("n.eff raw:", p * (1 - p) / v, " n:", nrow(hs), "\n")

# KG with nominal n at p = 0 (NCHS-style fallback)
n <- 14; dfd <- degf(hs)
neff <- n * (qt(0.025, n - 1) / qt(0.025, dfd))^2
cat("p=0 fallback, n.eff=n:", 0, "to", qbeta(0.975, 1, n), "\n")
cat("p=0 fallback, df-adjusted n.eff:", 0, "to", qbeta(0.975, 1, neff), " neff:", neff, "\n")

# Rule 4: whole cluster missing -> drop rows vs na.rm
d2 <- apiclus1; d2$y <- d2$api00; d2$y[d2$dnum == d2$dnum[1]] <- NA
des2 <- svydesign(id = ~dnum, weights = ~pw, data = d2, fpc = ~fpc)
a <- svymean(~y, des2, na.rm = TRUE)
b <- svymean(~y, svydesign(id = ~dnum, weights = ~pw, data = d2[!is.na(d2$y), ], fpc = ~fpc))
print(rbind(na.rm = c(coef(a), SE(a)), dropped = c(coef(b), SE(b))))

# stratified replicate df vs design df
dstrat <- svydesign(id = ~1, strata = ~stype, weights = ~pw, data = apistrat, fpc = ~fpc)
rs <- as.svrepdesign(dstrat, type = "JKn")
cat("dstrat design df:", degf(dstrat), " JKn rep df:", degf(rs), "\n")
rb <- as.svrepdesign(dstrat, type = "bootstrap", replicates = 50)
cat("bootstrap 50 df:", degf(rb), "\n")
# svyby confint df
print(confint(svyby(~api00, ~stype, dclus1, svymean), df = degf(hs)))

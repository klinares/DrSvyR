# Weight-only user who answers "simple"; label/identifier heuristics. api data only.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
run <- function(l, d) withCallingHandlers({m <- svymean(~api00, d); t <- svytotal(~enroll, d, na.rm = TRUE)
  cat(sprintf("%-40s mean %.1f se %.2f | total %.0f se %.0f\n", l, coef(m), SE(m), coef(t), SE(t)))},
  warning = function(w) {cat("warning:", conditionMessage(w), "\n"); invokeRestart("muffleWarning")})
run("apiclus2 documented design", svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1 + fpc2, data = apiclus2))
run("apiclus2 weight only, called simple", svydesign(ids = ~1, weights = ~pw, data = apiclus2))
cat("apiclus2 weight range:", range(apiclus2$pw), "\n")
cat("apiclus1 rows", nrow(apiclus1), "\n")
iwalk(apiclus1[, c("sname", "dname", "cname", "name", "snum", "dnum", "cds")], function(x, n)
  cat(sprintf("%-6s distinct %3d  share of rows %.2f  class %s\n", n, length(unique(x)), length(unique(x))/length(x), class(x)[1])))

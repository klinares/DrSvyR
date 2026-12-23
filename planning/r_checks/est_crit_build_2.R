suppressPackageStartupMessages(library(survey))
set.seed(1)
pk <- function(label, expr) { gc(reset = TRUE); t <- system.time(force(expr))[["elapsed"]]; g <- gc(); cat(sprintf("%-55s %6.1f s  peak R heap %6.0f MB\n", label, t, sum(g[, 6]))) }
one <- function(n, R) {
  cat("== rows", n, "replicates", R, "cells", n * R / 1e6, "million\n")
  d <- data.frame(y = rnorm(n), z = factor(sample(1:5, n, TRUE)), g = factor(sample(1:12, n, TRUE)), w = runif(n, 1, 3))
  M <- matrix(sample(c(0, 2), n * R, TRUE) * 1.0, n, R); M <- M * d$w
  des <- NULL; e <- environment()
  pk("build svrepdesign", assign("des", svrepdesign(data = d, weights = ~w, repweights = M, type = "BRR", combined.weights = TRUE, mse = TRUE), envir = e))
  rm(M); invisible(gc())
  pk("one svymean", svymean(~y, des))

  pk("subset to one group", subset(des, g == "1"))

  pk("svyby mean by 12 groups, covmat=TRUE", svyby(~y, ~g, des, svymean, covmat = TRUE))
  pk("svyby proportions (5 cats) by 12 groups, covmat", svyby(~z, ~g, des, svymean, covmat = TRUE))
}
one(200000, 80)
one(500000, 160)
cat("machine-independent: weights alone for 125e6 cells =", round(125e6 * 8 / 2^20), "MB\n")

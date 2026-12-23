# est_09_memory.R - peak memory of the replicate route at three sizes. Random numbers only. No loops.
suppressPackageStartupMessages(library(survey))
set.seed(1)
pk <- function(label, expr) { gc(reset = TRUE); t <- system.time(force(expr))[["elapsed"]]; cat(sprintf("   %-44s %5.1f s, peak R memory %5.0f MB\n", label, t, sum(gc()[, 6]))) }
size <- function(n, R) {
  cat(sprintf("rows %d, replicates %d: %.0f million cells, weights alone %.0f MB\n", n, R, n * R / 1e6, n * R * 8 / 2^20))
  d <- data.frame(y = rnorm(n), g = factor(sample(1:12, n, TRUE)), w = runif(n, 1, 3)); e <- environment()
  M <- matrix(sample(c(0, 2), n * R, TRUE) * 1.0, n, R) * d$w
  pk("build the design", assign("des", svrepdesign(data = d, weights = ~w, repweights = M, type = "BRR", combined.weights = TRUE, mse = TRUE), envir = e))
  rm(M); invisible(gc()); pk("means for 12 groups, with covariance", svyby(~y, ~g, des, svymean, covmat = TRUE)); invisible(NULL)
}
size(200000, 80); size(500000, 80); size(500000, 160)

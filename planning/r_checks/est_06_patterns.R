# est_06_patterns.R - a sketch of two proposed checks, run on right and wrong declarations. api datasets only. No loops.
suppressPackageStartupMessages({library(survey); library(purrr)})
data(api)
say <- function(...) cat(..., "\n")
# the declared type against the ratios of replicate weight to main weight. Returns "agrees", "contradicts" or "cannot tell".
pattern <- function(W, w, type, rho = NULL) {
  r <- as.matrix(W)[w > 0, , drop = FALSE] / w[w > 0]; u <- sort(unique(round(as.vector(r), 4))); R <- ncol(r)
  n2 <- length(u) == 2
  read <- if (n2 && all(abs(u - c(0, 2)) < .001)) "BRR"
    else if (n2 && abs(sum(u) - 2) < .001 && u[1] > 0) "Fay"
    else if (n2 && u[1] == 0 && abs(u[2] - R / (R - 1)) < .001) "JK1"
    else if (all(abs(u - round(u)) < .001) && length(u) > 2) "bootstrap"
    else if (u[1] == 0 && 1 %in% u && all(apply(r, 2, function(x) length(unique(round(x, 4)))) <= 3)) "JKn" else "unclear"
  same <- identical(read, type) && (type != "Fay" || abs(u[1] - rho) < .001)
  paste0(if (read == "unclear") "cannot tell" else if (same) "agrees" else "contradicts", " (reads as ", read, if (read == "Fay") paste0(" ", u[1]), ")")
}
dc <- svydesign(ids = ~dnum, weights = ~pw, data = apiclus1); sr <- svydesign(ids = ~1, strata = ~stype, weights = ~pw, data = apistrat)
p <- apistrat[order(apistrat$stype, apistrat$snum), ]; p$h <- paste(p$stype, ave(seq_len(nrow(p)), p$stype, FUN = function(i) (seq_along(i) - 1) %/% 10))
p$psu <- ave(seq_len(nrow(p)), p$h, FUN = function(i) (seq_along(i) - 1) %/% 5 + 1); dp <- svydesign(ids = ~psu, strata = ~h, weights = ~pw, data = p, nest = TRUE)
A <- function(d, ...) weights(as.svrepdesign(d, ...), "analysis"); set.seed(1)
W <- list(JK1 = list(A(dc, type = "JK1"), apiclus1$pw), JKn = list(A(sr, type = "JKn"), apistrat$pw), BRR = list(A(dp, type = "BRR"), p$pw),
          Fay = list(A(dp, type = "Fay", fay.rho = .5), p$pw), bootstrap = list(A(dc, type = "bootstrap", replicates = 200), apiclus1$pw))
rp <- postStratify(as.svrepdesign(dc, type = "JK1"), ~stype, data.frame(stype = c("E", "H", "M"), Freq = c(4421, 755, 1018)))
W$JK1_calibrated <- list(weights(rp, "analysis"), weights(rp, "sampling"))
iwalk(W, function(x, n) { say("weights are", n); walk(c("JK1", "JKn", "BRR", "Fay", "bootstrap"), function(t) say(sprintf("   declared %-10s %s", t, pattern(x[[1]], x[[2]], t, .5)))) })
say("Fay 0.5 declared with rho 0.3:", pattern(W$Fay[[1]], p$pw, "Fay", .3))
say("\nscale against the type's usual value: JK1 (R-1)/R; bootstrap 1/(R-1). ratio declared / usual")
say("JK1 right", (14/15) / (14/15), " JK1 with the finite correction", (1 - 15/757) * (14/15) / (14/15), " JK1 typed 1/15", (1/15) / (14/15), " bootstrap weights at scale 199/200", (199/200) / (1/199))

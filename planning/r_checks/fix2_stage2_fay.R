# Read-only: fpc with strata at stage 2, and scale/rscales with type Fay
library(survey)
data(api)
x <- apiclus2
x$one <- 1
x$fpcs <- x$fpc2 + match(x$stype, levels(x$stype)) * 10   # one size per district x school type
r <- tryCatch({
  d <- svydesign(id = ~dnum + snum, strata = ~one + stype, fpc = ~fpc1 + fpcs, data = x, nest = TRUE)
  "accepted"
}, error = function(e) conditionMessage(e), warning = function(w) conditionMessage(w))
cat("size constant within district x stype, varying within district:", r, "\n")

data(scd)
reps <- 2 * cbind(c(1,0,1,0,1,0), c(1,0,0,1,0,1), c(0,1,1,0,0,1), c(0,1,0,1,1,0))
f <- function(type, ...) withCallingHandlers(
  svrepdesign(data = scd, type = type, repweights = reps, weights = rep(1, 6),
              combined.weights = FALSE, ...),
  warning = function(w) { cat(type, "warning:", conditionMessage(w), "\n"); invokeRestart("muffleWarning") })
a <- f("Fay", rho = 0.3, scale = 2, rscales = rep(1, 4))
cat("Fay scale returned:", a$scale, " rscales:", a$rscales, "\n")
b <- f("BRR", scale = 2)
cat("BRR scale returned:", b$scale, "\n")

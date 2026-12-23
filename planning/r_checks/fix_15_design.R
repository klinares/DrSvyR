suppressMessages(library(survey))
data(api)
t1 <- function(label, expr) { r <- tryCatch(withCallingHandlers(expr, warning = function(w) { cat("  warning:", conditionMessage(w), "\n"); invokeRestart("muffleWarning") }, message = function(m) { cat("  message:", conditionMessage(m)); invokeRestart("muffleMessage") }), error = function(e) { cat("  error:", conditionMessage(e), "\n"); NULL }); cat(label, ":", if (is.null(r)) "-" else format(r), "\n") }
d1 <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
r <- as.svrepdesign(d1)
reps <- weights(r, "analysis")
w <- apiclus1$pw
t1("type other, no scale", { x <- svrepdesign(data = apiclus1, weights = w, repweights = reps, type = "other", combined.weights = TRUE); c(x$scale, degf(x), x$mse) })
t1("Fay, no rho", { x <- svrepdesign(data = apiclus1, weights = w, repweights = reps, type = "Fay", combined.weights = TRUE); degf(x) })
t1("declared degf, subset", { x <- svrepdesign(data = apiclus1, weights = w, repweights = reps, type = "JK1", scale = 14/15, combined.weights = TRUE, degf = 14); c(degf(x), degf(subset(x, stype == "H"))) })
t1("calibrate.formula", { x <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc, calibrate.formula = ~stype); class(x)[1] })
t1("weights sum apistrat", sum(apistrat$pw))

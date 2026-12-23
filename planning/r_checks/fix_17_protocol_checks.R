# Checks behind the figures in 17_test_protocol.md. Read-only; api data only.
a <- 1 - pbinom(50, 60, 0.90); b <- pbinom(9, 60, 0.10)
cat("catch>=51 | .90:", a, "\nfalse fails<=9 | .10:", b, "\njoint:", a * b,
    "\nboth criteria:", (a * b)^2, "\ncatch>=51 | .75:", 1 - pbinom(50, 60, 0.75), "\n")
cat("one-sided 95% lower bound 51/60:", qbeta(.05, 51, 10), " 50/60:", qbeta(.05, 50, 11), "\n")
cat("upper 95% bound, 0 failures in n = 40, 50, 100:", 1 - 0.05^(1 / c(40, 50, 100)), "\n")
cat("Monte Carlo SE, 1000 samples at 95%:", sqrt(.95 * .05 / 1000), "\n")
suppressPackageStartupMessages(library(survey)); data(api)
right <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
wrong <- svydesign(id = ~1, weights = ~pw, data = apiclus1)
print(svymean(~api00, right)); print(svymean(~api00, wrong))

# eva_90 (critic): can hidden counts be rebuilt from fields page 20 allows? INVENTED COUNTS ONLY. No data file is read.
suppressPackageStartupMessages(library(purrr))
say <- function(...) cat(..., "\n")
say("== 1 unknown eligibility: printed lowest and highest rate plus cases_asked ==")
asked <- 500; miss <- 7; unknown <- 4                      # both counts are under 10 and would be hidden
low <- miss / (asked + unknown); high <- (miss + unknown) / (asked + unknown)
u <- round(asked * (high - low) / (1 - (high - low))); m <- round(low * (asked + u))
say("printed low", round(100 * low, 2), "% high", round(100 * high, 2), "% asked", asked, " -> rebuilt unknown", u, "no answer", m)
say("== 2 three parts: one hidden, the two-part main sign shown ==")
n <- 800; dk <- 41; blank <- 6
say("printed don't know", round(100 * dk / n, 2), "% and don't know plus blank", round(100 * (dk + blank) / n, 2), "% of", n,
    " -> rebuilt blank", round(n * (dk + blank) / n) - round(n * dk / n))
say("== 3 rate with and without people who stopped early ==")
miss <- 60; early <- 7
with_e <- miss / n; without_e <- (miss - early) / (n - early)
k <- detect(0:n, \(e) isTRUE(all.equal(round((miss - e) / (n - e), 4), round(without_e, 4))))
say("printed with", round(100 * with_e, 2), "% without", round(100 * without_e, 2), "% -> rebuilt early stoppers", k)
say("== 4 row count in data_fingerprint minus cases_asked ==")
rows <- 908; cases_asked <- 903
say("cases outside the universe", rows - cases_asked)

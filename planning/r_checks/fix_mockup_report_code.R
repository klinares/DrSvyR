# The script shown in suite_mockup-v4.html, tab 4, plus prints.
options(width = 100)
library(survey)
data(api)
des <- svydesign(id = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc,
                 data = apistrat)

one <- function(d) {
  m <- svymean(~api00, d)
  list(n = nrow(d), mean = coef(m), se = SE(m),
       interval = confint(m, df = degf(d)), df = degf(d))
}
print(one(subset(des, awards == "Yes")))
one(subset(des, awards == "No"))
one(des)

by <- svyby(~api00, ~awards, des, svymean, covmat = TRUE)
dif <- svycontrast(by, c(No = -1, Yes = 1))
print(coef(dif) + c(0, -1, 1) * qt(0.975, degf(des)) * as.vector(SE(dif)))
example("api", package = "survey", echo = FALSE, ask = FALSE)
print(svymean(~api00, dstrat))

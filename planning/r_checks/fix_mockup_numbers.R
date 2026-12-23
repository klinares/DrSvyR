# Read-only check of the numbers drawn in visuals/suite_mockup-v4.html (public apistrat data).
library(survey)
data(api)
cat("missing api00:", sum(is.na(apistrat$api00)), " missing awards:", sum(is.na(apistrat$awards)), "\n")
des <- svydesign(id = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc, data = apistrat)
one <- function(d) {
  m <- svymean(~api00, d)
  ci <- confint(m, df = degf(d))
  c(n = nrow(d), mean = unname(coef(m)), se = unname(SE(m)), lo = ci[1], hi = ci[2], df = degf(d))
}
print(round(rbind(Yes = one(subset(des, awards == "Yes")), No = one(subset(des, awards == "No")), All = one(des)), 3))
by <- svyby(~api00, ~awards, des, svymean, covmat = TRUE)
dif <- svycontrast(by, c(No = -1, Yes = 1))
est <- unname(coef(dif)); se <- unname(as.vector(SE(dif))); df <- degf(des)
print(round(c(diff = est, se = se, lo = est - qt(.975, df) * se, hi = est + qt(.975, df) * se, df = df), 3))
w <- apistrat$pw
cat("kish all:", 1 + (sd(w) * sqrt((length(w) - 1) / length(w)) / mean(w))^2, "\n")
print(tapply(w, apistrat$stype, function(x) length(x) * sum(x^2) / sum(x)^2))

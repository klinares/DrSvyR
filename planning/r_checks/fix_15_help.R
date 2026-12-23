library(survey)
cat(as.character(packageVersion("survey")), "\n")
f <- function(g) { cat("\n==", g, "\n"); print(args(getFromNamespace(g, "survey"))) }
invisible(lapply(c("svydesign.default", "svrepdesign.default", "as.svrepdesign.default", "postStratify.survey.design", "calibrate.survey.design2", "svyciprop"), f))
db <- tools::Rd_db("survey")
show <- function(n) { cat("\n=====", n, "=====\n"); tools::Rd2txt(db[[n]], options = list(underline_titles = FALSE)) }
invisible(lapply(c("svydesign.Rd", "svrepdesign.Rd", "surveyoptions.Rd"), show))
data(api)
d <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
cat("clus1 degf", degf(d), "\n")

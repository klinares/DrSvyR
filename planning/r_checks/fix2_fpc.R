# Read-only check of the fpc wording: svydesign help (survey) and the apiclus2 two-stage example
library(survey)
cat("survey", as.character(packageVersion("survey")), "\n")
h <- utils:::.getHelpFile(help("svydesign", package = "survey"))
tools::Rd2txt(h, options = list(underline_titles = FALSE))
data(api)
print(str(apiclus2[, c("dnum", "snum", "fpc1", "fpc2")]))
d <- svydesign(id = ~dnum + snum, fpc = ~fpc1 + fpc2, data = apiclus2)
print(d)
print(svymean(~api00, d))
cat("strata-free; distinct fpc1:", length(unique(apiclus2$fpc1)),
    " distinct fpc2:", length(unique(apiclus2$fpc2)), "\n")
print(table(tapply(apiclus2$fpc2, apiclus2$dnum, function(x) length(unique(x)))))
n2 <- tapply(apiclus2$snum, apiclus2$dnum, length)
f2 <- tapply(apiclus2$fpc2, apiclus2$dnum, max)
cat("fpc2 >= sampled schools in every district:", all(f2 >= n2), "\n")
cat("fpc1 >= sampled districts:", all(apiclus2$fpc1 >= length(unique(apiclus2$dnum))), "\n")
# fpc2 varying inside one first-stage unit
bad <- apiclus2
i <- which(bad$dnum == bad$dnum[which(duplicated(bad$dnum))[1]])[1]
bad$fpc2[i] <- bad$fpc2[i] + 5
r <- tryCatch({svydesign(id = ~dnum + snum, fpc = ~fpc1 + fpc2, data = bad); "accepted"},
              error = function(e) conditionMessage(e), warning = function(w) conditionMessage(w))
cat("fpc2 varying within dnum:", r, "\n")

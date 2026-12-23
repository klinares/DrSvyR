# eva_91 (critic): words outside tables on page 20, whole page and short version.
suppressPackageStartupMessages(library(purrr))
x <- readLines("D:/repos/SurvAI_brainstorm/20_evaluatr_specification.md", encoding = "UTF-8")
count <- function(l) sum(map_int(l[!startsWith(l, "|")], \(s) length(grep("[[:alnum:]]", strsplit(s, "[[:space:]]+")[[1]]))))
a <- grep("^## The short version", x); b <- grep("^## How to read", x)
cat("whole page outside tables", count(x), "| short version outside tables", count(x[a:(b - 1)]), "| short version tables", sum(lengths(strsplit(x[a:(b - 1)][startsWith(x[a:(b - 1)], "|")], "[[:space:]|]+"))), "\n")

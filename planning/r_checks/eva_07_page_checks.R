# eva_07: checks on page 20 itself: words outside tables, the short version, the Start here text; and three claims the page makes.
suppressPackageStartupMessages({library(purrr); library(stringr); library(dplyr)})
p <- readLines("D:/repos/SurvAI_brainstorm/20_evaluatr_specification.md", encoding = "UTF-8", warn = FALSE)
words <- function(x) sum(str_count(x, "\\S+"))
prose <- p[!str_starts(p, "\\|")]; cat("words outside tables:", words(prose), " in tables:", words(p[str_starts(p, "\\|")]), "\n")
s <- p[(which(p == "## The short version") + 1):(which(p == "## How to read this page") - 1)]; cat("short version outside tables:", words(s[!str_starts(s, "\\|")]), "\n")
t <- str_match(paste(p, collapse = "\n"), "Text for Start here\\*\\*[^\"]*\"([^\"]+)\"")[, 2]; cat("Start here words:", words(t), "(limit 70)\n")
tb <- p[str_starts(p, "\\|")]; run <- cumsum(!str_starts(p, "\\|"))[str_starts(p, "\\|")]
bad <- split(str_count(str_replace_all(tb, "\\\\\\|", ""), "\\|"), run) |> keep(\(x) n_distinct(x) > 1); cat("tables with uneven columns:", length(bad), "\n")
# rule 2: repeating every respondent ten times leaves a rank reading unchanged, but not a respondent-level test
data(bfi, package = "psych"); M <- is.na(as.matrix(bfi[, 1:25])) * 1
rank_p <- function(m, j) { r <- colMeans(m); (1 + sum(r[-j] >= r[j])) / length(r) }
z <- function(m, j) { d <- m[, j] - rowMeans(m[, -j]); mean(d) / (sd(d) / sqrt(nrow(m))) }
M10 <- M[rep(seq_len(nrow(M)), 10), ]
cat("readings unchanged after ten copies:", identical(map_dbl(1:25, \(j) rank_p(M, j)), map_dbl(1:25, \(j) rank_p(M10, j))),
    "; respondent-level 'confirmed' before", sum(map_dbl(1:25, \(j) z(M, j)) > 1.96), "after", sum(map_dbl(1:25, \(j) z(M10, j)) > 1.96), "of 25\n")
cat("random flags on bfi, one at a time, share standing out:", mean(map_dbl(1:25, \(j) rank_p(M, j)) <= .05), "\n")
set.seed(9); five <- map(1:1000, \(i) { f <- sample(25, 5); r <- colMeans(M); map_lgl(f, \(j) (1 + sum(r[-f] >= r[j])) / 21 <= .05) }); cat("five random flags, 20 comparisons, % standing out:", round(100 * mean(unlist(five)), 1), "\n")
cat("a 1-in-10 rule needs", detect(1:50, \(m) 1 / (m + 1) <= .1), "comparisons\n")
cat("reported minus measured weight:", with(subset(mice::selfreport, src == "krul"), round(mean(wr) - mean(wm), 2)), "\n")

# eva_09: runs behind draft 3 of page 20 (the final check). Public files or invented counts. Aggregates only.
suppressPackageStartupMessages({library(purrr); library(dplyr); library(stringr); library(tibble); library(survey)})
say <- function(...) cat(..., "\n")
say("== 1. how many of the 25 personality items can be made to stand out by dropping comparison questions after seeing the rates ==")
data(bfi, package = "psych"); M <- is.na(as.matrix(bfi[, 1:25])) * 1; k <- colSums(M)
meets <- function(k, j, keep) (1 + sum(k[keep] >= k[j])) / (length(keep) + 1) <= .05
all_others <- map(1:25, \(j) setdiff(1:25, j))
low19 <- map(1:25, \(j) { o <- setdiff(1:25, j); o[order(k[o])][1:19] })                      # keep the 19 lowest, drop the 5 highest
set.seed(3); W <- rmultinom(1000, nrow(M), rep(1, nrow(M))); K <- crossprod(M, W)
held <- function(j, keep) mean(apply(K, 2, \(x) meets(x, j, keep))) >= .8
tally <- function(keeps) c(rank = sum(map2_lgl(1:25, keeps, \(j, o) meets(k, j, o))), rank_and_held = sum(map2_lgl(1:25, keeps, \(j, o) meets(k, j, o) && k[j] >= 10 && held(j, o))))
say("all 24 others:"); print(tally(all_others)); say("the 19 lowest, 5 dropped:"); print(tally(low19))
say("\n== 2. a rate and its number of cases give back the count (rate printed as a percent with 1 decimal) ==")
back <- function(n) mean(map_lgl(1:9, \(x) { r <- round(100 * x / n, 1); sum(round(100 * (0:n) / n, 1) == r) == 1 }))
walk(c(200, 500, 1000, 2800), \(n) say("cases", n, ": share of counts 1 to 9 rebuilt exactly", round(back(n), 2)))
say("\n== 3. a group with one cluster in every stratum: degrees of freedom and what the package returns ==")
data(api, package = "survey"); one <- apiclus1 |> dplyr::count(dnum) |> slice_max(n, n = 1, with_ties = FALSE) |> pull(dnum)
d <- svydesign(id = ~dnum, weights = ~pw, data = mutate(apiclus1, flag = as.numeric(api00 > 600), ingroup = dnum == one))
s <- subset(d, ingroup); say("cases", sum(weights(s) > 0), "degrees of freedom", degf(s), "standard error", signif(SE(svymean(~flag, s)), 3))
say("\n== 4. support value of the first-version labels, read from page 18 ==")
x <- readLines("D:/repos/SurvAI_brainstorm/18_flag_to_data_crosswalk.md", encoding = "UTF-8")
a <- which(x == "## The crosswalk"); b <- which(x == "## Counts"); r <- x[a:b][str_detect(x[a:b], "^\\|") & str_count(x[a:b], "\\|") == 6]
t <- as_tibble(str_split_fixed(r, "\\|", 7)[, 2:6], .name_repair = \(n) c("flag", "look", "check", "needs", "support")) |> mutate(across(everything(), str_trim)) |> filter(!flag %in% c("Flag", "---"), !str_detect(flag, "^-+$"))
first <- t |> filter(str_detect(needs, "Any file|Named condition"), str_detect(str_extract(check, "^[^;]*"), "INR|HEAP|STR|CONS")) |> mutate(kind = str_extract(support, "(?<=\\*\\*)[^.*]+"))
say("labels:", nrow(first)); print(count(first, kind)); print(filter(first, kind == "Exploratory")$flag)

# eva_03: the first-version indicators on public data. Aggregates only; no respondent row is printed.
suppressPackageStartupMessages({library(dplyr); library(purrr); library(tibble); library(survey)})
say <- function(...) cat(..., "\n"); pc <- function(x, d = 1) round(100 * x, d)
data(bfi, package = "psych"); data(efc, package = "sjlabelled"); data(yrbs, package = "survey"); data(nhanes, package = "survey")
data(selfreport, package = "mice"); data(GSSvocab, package = "carData"); data(boys, package = "mice")
kg <- function(p, v, n, df) { ne <- if (v > 0) min(n, p * (1 - p) / v * (qt(.975, n - 1) / qt(.975, df))^2) else n
  x <- p * ne; c(lo = if (x == 0) 0 else qbeta(.025, x, ne - x + 1), hi = if (x == ne) 1 else qbeta(.975, x + 1, ne - x)) }
say("== 1 item nonresponse and the universe: YRBS 2015, one variable ==")
y <- yrbs |> mutate(miss = as.numeric(is.na(qn8)))
des <- svydesign(id = ~psu, strata = ~stratum, weights = ~weight, data = y)
m <- svymean(~miss, des); srs <- sqrt(mean(y$miss) * (1 - mean(y$miss)) / nrow(y))
say("n", nrow(y), "no value:", pc(mean(y$miss)), "% unweighted;", pc(coef(m)), "% weighted; design SE", pc(SE(m), 2), "points; SE ignoring the design", pc(srs, 2),
    "; ratio", round(SE(m) / srs, 1), "; df", degf(des)); k <- kg(coef(m), SE(m)^2, nrow(y), degf(des)); say("Korn-Graubard interval", pc(k["lo"]), "to", pc(k["hi"]))
say("\n== 2 missing by routing: can R see it? share missing by category of a possible filter ==")
seen <- function(x, g) { r <- tapply(is.na(x), g, mean); s <- table(g); r <- r[s >= 30]; c(max = max(r), min = min(r)) }
b <- boys |> mutate(a = cut(age, c(-1, 8, 12, 16, 22)))
say("boys, Tanner stage by age band, % missing:", pc(tapply(is.na(b$gen), b$a, mean)))
say("nhanes, cholesterol by age band, % missing:", pc(tapply(is.na(nhanes$HI_CHOL), nhanes$agecat, mean)))
s <- selfreport; say("selfreport, measured weight missing by study:", pc(tapply(is.na(s$wm), s$src, mean)), " overall", pc(mean(is.na(s$wm))))
say("\n== 3 same answer down a set: the set decides the rate ==")
strl <- function(d) { d <- as.matrix(d); ok <- rowSums(is.na(d)) == 0; same <- rowSums(d == d[, 1]) == ncol(d); c(n = sum(ok), rate = pc(mean(same[ok]), 2)) }
say("bfi N1-N5, all keyed one way: n, %", strl(bfi[c("N1","N2","N3","N4","N5")]))
say("bfi A2-A5, all keyed one way: n, %", strl(bfi[c("A2","A3","A4","A5")]))
say("bfi C1-C3 (one way, 3 items): n, %", strl(bfi[c("C1","C2","C3")]))
say("bfi C1-C5, C4 and C5 opposite: n, %", strl(bfi[c("C1","C2","C3","C4","C5")]))
say("bfi E1-E5, E1 and E2 opposite: n, %", strl(bfi[c("E1","E2","E3","E4","E5")]))
say("bfi O1,O3,O4 one way:", strl(bfi[c("O1","O3","O4")]), "; O1-O5 with O2,O5 opposite:", strl(bfi[c("O1","O2","O3","O4","O5")]))
cop <- efc |> select(c82cop1:c90cop9) |> map_dfc(as.numeric)
say("efc 9 coping items, 3 positive among 6 negative: n, %", strl(cop))
neg <- cop[c("c83cop2","c84cop3","c85cop4","c86cop5","c87cop6","c88cop7")]
say("efc 6 negative items only: n, %", strl(neg)); okn <- rowSums(is.na(neg)) == 0; same <- rowSums(neg == neg[[1]]) == 6
say("  of the same-answer cases, % who chose code 1 ('never'):", pc(mean(neg[[1]][okn & same] == 1)), " cases:", sum(okn & same)); print(attr(efc$c83cop2, "labels"))
say("\n== 4 round numbers ==")
hp <- function(x, step = 5) { x <- x[!is.na(x)]; int <- abs(x - round(x)) < 1e-8; c(n = length(x), whole = pc(mean(int)), at = pc(mean(int & round(x) %% step == 0)), near = pc(mean(round(x) %% step == 0))) }
kr <- filter(s, src == "krul")
say("weight, same people (n, whole %, at multiple of 5 %): reported", hp(kr$wr), "| measured, rounded to whole kg", hp(round(kr$wm)))
say("height, same people: reported", hp(kr$hr), "| measured, rounded", hp(round(kr$hm)))
say("mean weight reported, measured:", round(mean(kr$wr), 2), round(mean(kr$wm), 2), " mean height:", round(mean(kr$hr), 2), round(mean(kr$hm), 2))
h <- as.numeric(efc$c12hour); say("hours of care a week:", hp(h), "| at 168 (all hours in a week) %", pc(mean(h == 168, na.rm = TRUE)), "| multiple of 7 %", pc(mean(h %% 7 == 0, na.rm = TRUE)))
ed <- GSSvocab$educ; say("years of schooling: at 12 %", pc(mean(ed == 12, na.rm = TRUE)), " at 12 or 16 %", pc(mean(ed %in% c(12, 16)[1:2], na.rm = TRUE) ), " n", sum(!is.na(ed)))
say("\n== 5 a rate gives back its count ==")
say("bfi item with fewest missing above zero:", min(colSums(is.na(bfi[1:25]))[colSums(is.na(bfi[1:25])) > 0]), "of 2800, rate printed as", pc(min(colMeans(is.na(bfi[1:25]))[colSums(is.na(bfi[1:25])) > 0]), 2), "%")
g <- bfi |> mutate(o = cut(age, c(0, 20, 30, 40, 50, 60, 100))) |> group_by(o) |> summarise(n = n(), miss_n4 = sum(is.na(N4))); print(g); say("total", sum(g$miss_n4))
say("\n== 6 clusters: the same rate, survey package accepts a rate of zero ==")
z <- y |> mutate(none = 0); d0 <- update(des, none = 0); print(svymean(~none, d0)); say("interval at 0 of", nrow(y), pc(kg(0, 0, nrow(y), degf(des)), 3)); say("interval at 0 of 40", pc(kg(0, 0, 40, 10)))

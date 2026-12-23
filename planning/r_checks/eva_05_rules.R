# eva_05: universe check, random flags on a mixed questionnaire, precision table, filter unknown, profile file. Aggregates only.
suppressPackageStartupMessages({library(dplyr); library(purrr); library(tibble); library(survey); library(tidyr)})
say <- function(...) cat(..., "\n"); pc <- function(x, d = 1) round(100 * x, d)
data(efc, package = "sjlabelled"); data(boys, package = "mice"); data(selfreport, package = "mice"); data(bfi, package = "psych"); data(nhanes, package = "survey"); data(yrbs, package = "survey")
say("== 1 random flags on 18 questions of mixed kinds (efc) ==")
q <- efc |> select(c12hour:c175empl) |> map_dfc(as.numeric); M <- is.na(as.matrix(q)) * 1; n <- nrow(M); J <- ncol(M); say("n", n, "questions", J, " no answer % from", pc(min(colMeans(M)), 2), "to", pc(max(colMeans(M)), 2)); set.seed(5)
k <- colSums(M); say("spread between questions, logit SD: raw", round(sd(qlogis(k / n)), 2), " after removing sampling noise", round(sqrt(max(0, var(qlogis(k / n)) - mean(1 / (k * (1 - k / n))))), 2))
p_up <- function(f) { d <- rowMeans(M[, f, drop = FALSE]) - rowMeans(M[, -f, drop = FALSE]); mean(d) / (sd(d) / sqrt(n)) }
z <- map_dbl(1:4000, \(i) p_up(sample(J, 4))); say("4 flags at random: 'agrees' at p<.05", pc(mean(z > 1.96)), "%, 'contradicts'", pc(mean(z < -1.96)), "%")
say("\n== 2 universe check: some category at least 95% missing, another at most 50% ==")
find_filter <- function(d) { cand <- names(d)[map_lgl(d, \(x) n_distinct(x, na.rm = TRUE) %in% 2:12)]; v <- names(d)[map_lgl(d, \(x) mean(is.na(x)) > .05)]
  if (!length(setdiff(cand, v)) || !length(v)) return(tibble())   # no possible filter column, or nothing much missing
  expand_grid(item = v, by = cand) |> filter(item != by) |> pmap_dfr(\(item, by) { g <- d[[by]]; s <- table(g); r <- tapply(is.na(d[[item]]), g, mean)[s >= 30]; r <- r[!is.na(r)]
    tibble(item, by, max = max(r, 0), min = min(r, 1)) }) |> filter(max >= .95, min <= .5) }
b <- boys |> mutate(age_band = cut(age, c(-1, 8, 12, 16, 22))) |> select(-age); say("boys with an age band:"); print(find_filter(b))
say("boys without the age band: rows found", nrow(find_filter(select(b, -age_band))))
say("selfreport:"); print(find_filter(select(selfreport, -id)))
say("nhanes: rows found", nrow(find_filter(select(nhanes, HI_CHOL, race, agecat, RIAGENDR)))); say("efc:"); print(find_filter(efc |> mutate(across(everything(), as.numeric))))
say("yrbs: only design columns beside the item; rows found", nrow(find_filter(select(yrbs, qn8, stratum))), " bfi:", nrow(find_filter(bfi)))
say("\n== 3 when is a no-answer rate shown under 16 rule 1? Smallest n, by rate and design effect ==")
out <- function(p, n, deff, df = 30) { x <- p * n; v <- p * (1 - p) / n * deff; eff <- min(n, n / deff); ne <- min(n, p * (1 - p) / v * (qt(.975, n - 1) / qt(.975, df))^2)
  w <- qbeta(.975, p * ne + 1, ne - p * ne) - qbeta(.025, p * ne, ne - p * ne + 1); n >= 30 && eff >= 30 && w < .3 && (w <= .05 || w <= 1.3 * p) }
expand_grid(p = c(.02, .05, .1, .2), deff = c(1, 2, 4)) |> mutate(n = map2_dbl(p, deff, \(p, d) detect(seq(30, 6000, 10), \(n) out(p, n, d)))) |> pivot_wider(names_from = deff, values_from = n, names_prefix = "deff_") |> print()
say("\n== 4 the question that decides who is asked was itself skipped: bounds ==")
bounds <- function(miss, asked, unknown) c(low = miss / (asked + unknown), high = (miss + unknown) / (asked + unknown)); say("asked 500, no answer 25, eligibility unknown 40: rate among known", 25 / 500, " bounds", round(bounds(25, 500, 40), 3))
say("\n== 5 same item, two groups, joint estimate (nhanes, men and women) ==")
d <- svydesign(id = ~SDMVPSU, strata = ~SDMVSTRA, weights = ~WTMEC2YR, nest = TRUE, data = mutate(nhanes, miss = as.numeric(is.na(HI_CHOL))))
g <- svyby(~miss, ~RIAGENDR, d, svymean, covmat = TRUE); x <- svycontrast(g, c(1, -1)); say("difference, points", pc(coef(x), 2), " SE", pc(SE(x), 2), " df", degf(d), " SE if treated as separate", pc(sqrt(sum(SE(g)^2)), 2))
say("\n== 6 size and fingerprint of a profile ==")
row <- list(entry_id = "Q017.INR.dont_know", question_id = "Q017", variable = "v17", indicator = "item_nonresponse@1", part = "dont_know", status = "computed_with_caveat", reasons = c("few_clusters", "weights_not_declared"),
  value = 0.0312, se = 0.0041, low = 0.0236, high = 0.0405, df = 14, cases = 1240, basis = "weighted_design", group = NA, comparison = list(questions = 24, rank = 3, reading = "does_not_stand_out"), flags = c("unfamiliar_words"))
prof <- list(kind = "quality_profile", format = 2, contents = list(entries = rep(list(row), 200 * 4))); f <- tempfile(fileext = ".json"); jsonlite::write_json(prof, f, auto_unbox = TRUE, na = "null", digits = NA); say("800 entries:", round(file.size(f) / 1024), "KB; cap is 1024 KB")
t1 <- tempfile(fileext = ".csv"); t2 <- tempfile(fileext = ".csv"); readr::write_csv(bfi, t1); readr::write_csv(mutate(bfi, N4 = coalesce(N4, 3L)), t2)
h <- \(p) substr(digest::digest(file = p, algo = "sha256"), 1, 12); say("same names and rows:", identical(names(readr::read_csv(t1, show_col_types = FALSE)), names(readr::read_csv(t2, show_col_types = FALSE))), nrow(bfi), " hashes", h(t1), h(t2)); invisible(file.remove(f, t1, t2))
say("\n== 7 missing answers after imputation ==")
say("N4 no answer before", pc(mean(is.na(bfi$N4)), 2), "% and after the producer fills it in", pc(mean(is.na(coalesce(bfi$N4, 3L))), 2), "%")

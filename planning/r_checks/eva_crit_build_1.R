# eva_crit_build_1: can the tests of page 20 fail, and do the page's own words pass its ban? Public data only; aggregates only.
suppressPackageStartupMessages({library(purrr); library(dplyr); library(stringr); library(tibble)})
say <- function(...) cat(..., "\n")
data(bfi, package = "psych"); M <- is.na(as.matrix(bfi[, 1:25])) * 1; r <- colMeans(M)
say("== A. mutants of the rank rule against the random-flag test (5 random flags, 1000 draws, seeds 1..50) ==")
rules <- list(
  as_written       = \(r, f, j) (1 + sum(r[-f] >= r[j])) / (length(r) - length(f) + 1) <= .05,
  ties_favour_flag = \(r, f, j) (1 + sum(r[-f] >  r[j])) / (length(r) - length(f) + 1) <= .05,
  no_plus_one      = \(r, f, j) sum(r[-f] >= r[j]) / (length(r) - length(f)) <= .05,
  ten_percent      = \(r, f, j) (1 + sum(r[-f] >= r[j])) / (length(r) - length(f) + 1) <= .10,
  compare_with_all_others_incl_flagged = \(r, f, j) (1 + sum(r[-j] >= r[j])) / length(r) <= .05)
res <- imap(rules, \(rule, nm) map_dbl(1:50, \(s) { set.seed(s); mean(unlist(map(1:1000, \(i) { f <- sample(25, 5); map_lgl(f, \(j) rule(r, f, j)) }))) }))
iwalk(res, \(v, nm) say(sprintf("%-38s", nm), "share standing out: min", round(100 * min(v), 2), "max", round(100 * max(v), 2), "; seeds where 'fail if > 5%' fires:", sum(v > .05), "of 50"))
say("\n== B. banned words (section 4 and rule 1) found in text the page itself requires R to print ==")
ban <- c("agree", "confirm", "support", "validat", "valid", "prove", "evidence for", "significan", "bias", "error rate", "reliab", "good question")
p <- readLines("D:/repos/SurvAI_brainstorm/20_evaluatr_specification.md", encoding = "UTF-8", warn = FALSE)
pick <- function(from, to) p[which(p == from):(which(p == to) - 1)]
printed <- c(refusals = pick("## 9 · Refusals", "## 10 · EvaluatR's own rules"),
             start_here = keep(p, \(x) str_detect(x, "Text for Start here")),
             methodology_sentence = keep(p, \(x) str_detect(x, "the Methodology page says that")),
             indicator_names = keep(p, \(x) str_detect(x, "^\\| \\*\\*Agreeing regardless|^\\| Contradiction|^\\| Opposites")))
hits <- map(ban, \(w) sum(str_detect(str_to_lower(printed), fixed(w)))) |> set_names(ban); iwalk(hits, \(n, w) if (n > 0) say(w, ":", n, "lines"))
x <- readLines("D:/repos/SurvAI_brainstorm/18_flag_to_data_crosswalk.md", encoding = "UTF-8", warn = FALSE)
lab <- x[which(x == "## The crosswalk"):which(x == "## Counts")] |> keep(\(z) str_starts(z, "\\|")) |> map_chr(\(z) str_trim(str_split(z, "\\|")[[1]][2]))
say("page 18 flag labels holding a banned word:"); walk(keep(lab, \(z) any(str_detect(str_to_lower(z), fixed(ban)))), \(z) say("  -", z))
say("\n== C. Start here word count (template limit 70; template's start_words) ==")
t <- str_match(paste(p, collapse = "\n"), "Text for Start here\\*\\*[^\"]*\"([^\"]+)\"")[, 2]
say(length(strsplit(trimws(t), "\\s+")[[1]]))
say("\n== D. U1 as written (no minimum category size) against U1 as run (categories of 30 or more, 2..12 values) ==")
u1 <- function(d, min_n, kmax) { d <- as.data.frame(map(d, \(v) if (is.factor(v)) v else as.numeric(v)))
  cand <- names(d)[map_lgl(d, \(v) n_distinct(v, na.rm = TRUE) >= 2 && n_distinct(v, na.rm = TRUE) <= kmax)]
  flagged <- keep(names(d), \(item) any(map_lgl(setdiff(cand, item), \(by) { s <- table(d[[by]]); z <- tapply(is.na(d[[item]]), d[[by]], mean)[names(s)[s >= min_n]]; z <- z[!is.na(z)]; length(z) > 1 && max(z) >= .95 && min(z) <= .5 })))
  length(flagged) }
data(efc, package = "sjlabelled"); data(nhanes, package = "survey"); data(GSSvocab, package = "carData")
sets <- list(efc = efc, bfi = bfi, nhanes = select(nhanes, HI_CHOL, race, agecat, RIAGENDR), GSSvocab = GSSvocab)
iwalk(sets, \(d, nm) say(sprintf("%-10s", nm), "columns that STOP: with size floor 30 and <=12 values:", u1(d, 30, 12), "; as written (any size, any column):", u1(d, 1, Inf), "of", ncol(d)))

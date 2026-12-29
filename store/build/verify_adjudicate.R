# Steps 2 and 4 of the 2026-12-28 brief: the adjudication put together, and what it says. No model.
#   Reads the verdicts of the blind review (verify/adj_out/verdicts_long.csv: two judges and a final
#   adjudicator an item) and of the cross-check against the scorer (verify/adj_out/crosscheck_claims.csv).
#   A cross-check finding changes a verdict only when both checkers made it.
#   Writes verify/adjudication_fable.csv (a row an item and reader) and
#   ../planning/checks_2026-12-28/adjudication_step2_4.md. verify/adjudication.csv is not touched.
# Run from store/:  Rscript --no-init-file build/verify_adjudicate.R

suppressPackageStartupMessages({ library(tidyverse); library(survey) })

OUT <- "../planning/checks_2026-12-28/adjudication_step2_4.md"
LABEL <- c(existing = "existing", haiku = "Haiku 5.5", sonnet_5_6 = "Sonnet 5.6", sonnet = "Sonnet 5.5", local = "local Qwen4", qwen = "Qwen4 35B-A3B", gemma = "Gemma 4 31B")
RANK <- c(ok = 0L, cosmetic = 1L, substantive = 2L)

smp <- read_csv("verify/sample.csv", show_col_types = FALSE)
old <- read_csv("verify/scores.csv", show_col_types = FALSE) |> select(key, flagged_first = flagged)
key <- read_csv("verify/adjudication_fable_key.csv", show_col_types = FALSE)
long <- read_csv("verify/adj_out/verdicts_long.csv", show_col_types = FALSE)
cross <- read_csv("verify/adj_out/crosscheck_claims.csv", show_col_types = FALSE) |> filter(c1 == c2, c1 != "none") |>
  transmute(item, letter, cross = c1, cross_cause = cause, cross_reason = paste0("reading has ", reading_has, "; page: ", page_has))

judges <- long |> filter(src != "final") |> select(item, letter, src, status) |> pivot_wider(names_from = src, values_from = status)
adj <- long |> filter(src == "final") |> select(item, letter, status, cause, reason, unsure) |> left_join(judges, by = c("item", "letter")) |> left_join(cross, by = c("item", "letter")) |>
  mutate(raised = !is.na(cross) & status != "failed" & RANK[cross] > RANK[status],
         first_pass = status, status = if_else(raised, cross, status), cause = if_else(raised, cross_cause, cause), reason = if_else(raised, cross_reason, reason)) |>
  left_join(key, by = c("item", "letter")) |> left_join(transmute(smp, key, file = basename(markdown), page, stratum), by = "key") |>
  transmute(item, key, file, page, stratum, reader, correct = case_match(status, "ok" ~ "yes", "failed" ~ NA, .default = "no"), severity = case_match(status, "substantive" ~ "substantive", "cosmetic" ~ "cosmetic", .default = NA),
            cause = if_else(status %in% c("ok", "failed"), NA, cause), reason = str_squish(reason), status, judge_1 = j1, judge_2 = j2, first_pass, raised_by_cross_check = raised, unsure = str_squish(coalesce(unsure, ""))) |>
  arrange(item, match(reader, names(LABEL)))
stopifnot(nrow(adj) == 113 * 7, !anyNA(adj$reader))
write_csv(adj, "verify/adjudication_fable.csv", na = "")

# ---- error rates. The pack is every page the first scoring flagged, 30 of the 37 it did not, and the textbook pages. ----
d <- adj |> left_join(select(smp, key, side, weight), by = "key") |> left_join(old, by = "key") |>
  mutate(w = weight * if_else(stratum != "textbook" & !flagged_first, 37 / 30, 1), sub = status == "substantive", any = status %in% c("substantive", "cosmetic"), cell = paste(stratum, side))
exact <- function(x, n) { b = binom.test(x, n); sprintf("%.0f%% (%.0f to %.0f)", 100 * x / n, 100 * b$conf.int[1], 100 * b$conf.int[2]) }
rate <- function(d) {
  x = filter(d, status != "failed")
  if (sum(x$sub) == 0 || n_distinct(x$cell) < 2 && n_distinct(x$w) < 2) return(tibble(pages = nrow(x), errors = sum(x$sub), rate = exact(sum(x$sub), nrow(x))))
  des = svydesign(ids = ~1, strata = ~cell, weights = ~w, data = x)
  ci = svyciprop(~sub, des, method = "beta")
  tibble(pages = nrow(x), errors = sum(x$sub), rate = sprintf("%.0f%% (%.0f to %.0f)", 100 * as.numeric(ci), 100 * attr(ci, "ci")[1], 100 * attr(ci, "ci")[2]))
}
TYPES <- c("lecture", "lab", "assignment", "reading_slides", "textbook", "all")
by_type <- bind_rows(d, mutate(d, stratum = "all")) |> group_by(reader, stratum) |> group_modify(function(x, g) rate(x)) |> ungroup() |>
  mutate(cell = sprintf("%d of %d: %s", errors, pages, rate), stratum = factor(stratum, TYPES)) |> arrange(stratum) |> select(reader, stratum, cell) |> pivot_wider(names_from = stratum, values_from = cell) |>
  arrange(match(reader, names(LABEL))) |> mutate(reader = LABEL[reader])
overall <- d |> summarise(`pages read` = sum(status != "failed"), `no error` = sum(status == "ok"), `cosmetic only` = sum(status == "cosmetic"), substantive = sum(sub), `gave no reading` = sum(status == "failed"), .by = reader) |>
  left_join(d |> group_by(reader) |> group_modify(function(x, g) select(rate(x), `substantive, weighted to the library (95% interval)` = rate)) |> ungroup(), by = "reader") |>
  arrange(match(reader, names(LABEL))) |> mutate(reader = LABEL[reader])
causes <- d |> filter(sub) |> count(reader, cause) |> pivot_wider(names_from = cause, values_from = n, values_fill = 0) |> arrange(match(reader, names(LABEL))) |> mutate(reader = LABEL[reader])

# ---- the judges ----
jj <- adj |> filter(status != "failed")
agree <- tibble(`readings judged` = nrow(jj), `two judges gave the same verdict` = sum(jj$judge_1 == jj$judge_2), `same on substantive or not` = sum((jj$judge_1 == "substantive") == (jj$judge_2 == "substantive")),
                `final adjudicator overruled both` = sum(jj$judge_1 == jj$judge_2 & jj$first_pass != jj$judge_1), `raised by the cross-check` = sum(jj$raised_by_cross_check), `of these to substantive` = sum(jj$raised_by_cross_check & jj$status == "substantive"))
po <- mean((jj$judge_1 == "substantive") == (jj$judge_2 == "substantive")); p1 <- mean(jj$judge_1 == "substantive"); p2 <- mean(jj$judge_2 == "substantive")
kappa <- (po - (p1 * p2 + (1 - p1) * (1 - p2))) / (1 - (p1 * p2 + (1 - p1) * (1 - p2)))

# ---- the scorer against the adjudication: a second reader compared with the existing reading, new rules ----
pairs <- read_csv("verify/rescore_pairs.csv", show_col_types = FALSE) |> filter(rules == "new", a == "existing") |> select(key, reader = b, flagged, layout_only, failed)
ex <- adj |> filter(reader == "existing") |> transmute(key, existing_sub = status == "substantive")
sc <- adj |> filter(reader != "existing", status != "failed") |> left_join(ex, by = "key") |> left_join(pairs, by = c("key", "reader")) |> filter(!failed) |>
  mutate(real = status == "substantive" | existing_sub)
scorer <- sc |> summarise(pages = n(), `scorer says the two differ` = sum(flagged), `of these, a real substantive error in either` = sum(flagged & real), `substantive error in either` = sum(real),
                          `of these, scorer missed` = sum(real & !flagged), `of the missed, flagged as layout differs` = sum(real & !flagged & layout_only), .by = reader) |>
  arrange(match(reader, names(LABEL))) |> mutate(reader = LABEL[reader])
missed <- sc |> filter(real, !flagged, reader %in% c("haiku", "sonnet_5_6")) |> transmute(reader = LABEL[reader], item, file, page, whose = if_else(existing_sub, "existing", "second reader"), cause, reason = str_trunc(reason, 150))
claude <- adj |> filter(status == "substantive", reader %in% c("existing", "haiku", "sonnet_5_6", "sonnet")) |> transmute(reader = LABEL[reader], item, stratum, cause, reason = str_trunc(reason, 170))

md_table <- function(d) c(paste0("| ", paste(names(d), collapse = " | "), " |"), paste0("|", strrep("---|", ncol(d))),
                          pmap_chr(mutate(d, across(everything(), function(x) str_replace_all(coalesce(as.character(x), ""), "\\|", "/"))), function(...) paste0("| ", paste(c(...), collapse = " | "), " |")))
lines <- c("# Steps 2 and 4: the adjudication of the 113 items, and what it says", "",
  sprintf("Written %s by `store/build/verify_adjudicate.R`. Verdicts are in `store/verify/adjudication_fable.csv`, a row an item and reader; every error found, with the words of the reading and of the page, is in `store/verify/adj_out/errors_long.csv`.", Sys.Date()), "",
  "## How it was judged", "",
  "- Each item went to two judges working apart, then to a third who looked at every error either had claimed against the page image and kept only what it saw itself. The judges saw the page at a higher zoom than the readers had, the PDF's own text, and seven readings marked A to G in an order shuffled for each item. They did not see reader names, scores or flags.",
  "- Then a cross-check: wherever the scorer still saw a formula, a number or a table value differ between two readings both judged free of substantive error, two more checkers settled that place against the image. A verdict was raised only when both agreed.",
  "- All of these are Claude (Fable 5.2), the same maker as Haiku and Sonnet. The judging was blind to the reader; it is not independent of the maker. The 20-item spot-check by Kevin is the only outside check.",
  "- Strict standard: the reading must show what the page shows. A reading that silently mends a slip on the page (page `Fc`, reading `F_c`; page `GPT 40o`, reading `GPT 4o`) is counted as a substantive error.", "",
  "## Verdicts by reader", "", md_table(overall), "",
  "Weights: the sampling weight of the page, times 37/30 for a page outside the textbook that the first scoring did not flag (30 of those 37 are in the pack). Intervals are Korn-Graubard (`survey::svyciprop`, method beta), exact binomial on the plain count where there is no error. They are wide: 113 pages.", "",
  "## Pages with a substantive error, by document type: count, then weighted rate (95% interval)", "", md_table(by_type), "",
  "## Cause of the substantive errors (worst error on the page)", "", md_table(causes), "",
  "## Every substantive error of the existing reading and of the Claude readers", "", md_table(claude), "",
  "## How far the judges agreed", "", md_table(agree), "", sprintf("Kappa of the two judges on substantive or not: %.2f.", kappa), "",
  "## The scorer against the adjudication: each second reader compared with the existing reading", "",
  "A page counts as having a real error when the adjudication found a substantive error in the existing reading or in the second reader.", "", md_table(scorer), "",
  "## Substantive errors the scorer missed, Haiku 5.5 and Sonnet 5.6 against existing", "", if (nrow(missed)) md_table(missed) else "None.")
write_lines(lines, OUT)
cat(lines, sep = "\n")

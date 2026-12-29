# Part 4 of the conversion trust test: the scores of every sampled page that has been read. No model.
#   Writes store/verify/scores.parquet, and scores.csv for reading by eye. scores_v1.csv is the first
#   scoring, by how formulas were typed; it is kept for the comparison in the report.
# Run from store/:  Rscript --no-init-file build/verify_score.R
# Three readings: existing (store/markdown, without the added figure line), layer (pdftools::pdf_text)
#   and qwen (store/verify/qwen). Formulas, numbers and table cells are compared as what they render to
#   (verify_render.R). A share is of words, counting repeats; it is reported and flags nothing.

suppressPackageStartupMessages(library(tidyverse))
source("build/verify_text.R")
source("build/verify_render.R")

MIN_SHARE <- 0.95
SCANNED_CHARS <- 20L     # a text layer shorter than this is taken as a scanned page

# Words of three letters or more, for a count that is reported and flags nothing.
wordy <- function(seg) { w = as.character(unlist(seg$tok)); str_to_lower(str_subset(w, "^\\p{L}{3,}$")) }
# A cell a short row leaves out is an empty cell.
cell_text <- function(x) map_chr(x, function(x) stream_of(segments(x)))
score_page <- function(key, path, page, markdown, ...) {
  meta = jsonlite::read_json(file.path("verify/qwen", paste0(key, ".json")))
  r = readings(key, path, page, markdown)
  e = norm_text(r$e); q = norm_text(r$q); t = norm_text(r$t)
  scanned = nchar(str_trim(t)) < SCANNED_CHARS
  tw = words_of(t)
  se = segments(r$e); sq = segments(r$q)
  tn = numbers_in(unlist(prose_tokens(r$t)$tok)); en = numbers_in(unlist(se$tok)); qn = numbers_in(unlist(sq$tok))
  me = formulas_against(se, sq); mq = formulas_against(sq, se)
  te = cells_of(r$e, cell_text); tq = cells_of(r$q, cell_text)
  n_tables = c(n_distinct(te$table), n_distinct(tq$table))
  cells = if (n_tables[1] == n_tables[2]) full_join(te, tq, by = c("table", "row", "col"), suffix = c("_e", "_q"))
  same = if (is.null(cells)) NA_integer_ else sum(coalesce(cells$cell_e, cell_text("")) == coalesce(cells$cell_q, cell_text("")))
  na_if_scanned = function(x) if (scanned) NA else x
  tibble(key, page, seconds = meta$seconds, qwen_failed = !is.null(meta$error) || isTRUE(meta$truncated) || isTRUE(meta$empty), scanned,
    layer_words = length(tw),
    layer_in_existing = na_if_scanned(share_in(tw, words_of(whole_reading(e)))), layer_in_qwen = na_if_scanned(share_in(tw, words_of(whole_reading(q)))),
    existing_in_layer = na_if_scanned(share_in(words_of(prose_only(e)), tw)), qwen_in_layer = na_if_scanned(share_in(words_of(prose_only(q)), tw)),
    num_existing = length(en), num_qwen = length(qn), num_layer = length(tn),
    num_existing_not_layer = na_if_scanned(length(left_over(en, tn))), num_layer_not_existing = na_if_scanned(length(left_over(tn, en))),
    num_qwen_not_layer = na_if_scanned(length(left_over(qn, tn))), num_layer_not_qwen = na_if_scanned(length(left_over(tn, qn))),
    num_existing_only = length(left_over(en, qn)), num_qwen_only = length(left_over(qn, en)),
    math_existing = nrow(me), math_qwen = nrow(mq), math_existing_only = sum(me$differs), math_qwen_only = sum(mq$differs),
    katex_fail_existing = sum(is.na(me$html)), katex_fail_qwen = sum(is.na(mq$html)),
    tables_existing = n_tables[1], tables_qwen = n_tables[2], structure_differs = n_tables[1] != n_tables[2],
    words_existing_only = length(left_over(wordy(se), wordy(sq))), words_qwen_only = length(left_over(wordy(sq), wordy(se))),
    cells = if (is.null(cells)) NA_integer_ else nrow(cells), cells_agreed = same)
}

pages <- read_csv("verify/sample.csv", show_col_types = FALSE)
have <- pages |> filter(file.exists(file.path("verify/qwen", paste0(key, ".json"))))
s <- have |> select(id, stratum, side, weight, order, markdown, key) |>
  left_join(list_rbind(pmap(select(have, key, path, page, markdown), score_page)), by = "key") |>
  mutate(f_failed = qwen_failed, f_formula = math_existing_only + math_qwen_only > 0, f_structure = structure_differs,
         f_table = coalesce(cells_agreed < cells, FALSE), f_number = num_existing_only + num_qwen_only > 0,
         flagged = f_failed | f_formula | f_structure | f_table | f_number,
         low_prose = coalesce(pmin(layer_in_existing, layer_in_qwen, existing_in_layer, qwen_in_layer, na.rm = TRUE) < MIN_SHARE, FALSE))
if (requireNamespace("arrow", quietly = TRUE)) arrow::write_parquet(s, "verify/scores.parquet")
write_csv(s, "verify/scores.csv")
cat(nrow(s), "of", nrow(pages), "pages scored;", sum(s$flagged), "flagged\n")
print(s |> summarise(across(c(starts_with("f_"), low_prose), sum)))

# Step 1 of the 2026-12-28 brief: the 120 sampled pages scored again, for every cached reader, by the old
#   rules and by the new ones (verify_rules2.R). No model call. No file of the first test is changed.
# Writes verify/rescore_pairs.csv (a row a page, pair and rule set), verify/rescore_layer.csv (a row a page,
#   reader and rule set: numbers against the text layer), verify/rescore_furniture.csv (every line taken
#   out as furniture, to be checked by eye) and ../planning/checks_2026-12-28/rescore_step1.md.
# The old-rule rows are checked against verify/or_pairs.csv, the scores of the first test: they must be the same.
# Run from store/:  Rscript --no-init-file build/verify_rescore.R          # a few minutes

suppressPackageStartupMessages(library(tidyverse))
source("build/verify_text.R")
source("build/verify_render.R")
source("build/verify_rules2.R")

OUT <- "../planning/checks_2026-12-28/rescore_step1.md"
LABEL <- c(existing = "existing", local = "local Qwen4", gemma = "Gemma 4 31B", qwen = "Qwen4 35B-A3B", haiku = "Haiku 5.5", sonnet = "Sonnet 5.5", sonnet_5_6 = "Sonnet 5.6")
DIRS <- c(local = "verify/qwen", gemma = "verify/or_gemma", qwen = "verify/or_qwen", haiku = "verify/haiku", sonnet = "verify/sonnet", sonnet_5_6 = "verify/sonnet_5_6")
STRATA <- c("lecture", "lab", "assignment", "reading_slides", "first 90 pages", "textbook", "all sampled")

smp <- read_csv("verify/sample.csv", show_col_types = FALSE)
old_pairs <- read_csv("verify/or_pairs.csv", show_col_types = FALSE)
PAIRS <- distinct(old_pairs, a, b)

cell_text <- function(x) map_chr(x, function(x) stream_of(segments(x)))
NONE <- cell_text("")      # an empty cell, and a cell that a short row leaves out
prepare <- function(md, dots) {
  options(verify.dots = dots)
  seg = segments(md)
  list(seg = seg, num = numbers_in(unlist(seg$tok)), cells = cells_of(md, cell_text))
}
failed_of <- function(who, key) {
  if (who == "existing") return(FALSE)
  j = jsonlite::read_json(file.path(DIRS[[who]], paste0(key, ".json")))
  !is.null(j$error) || isTRUE(j$truncated) || isTRUE(j$empty)
}
score_pair <- function(a, b) {
  fa = formulas_against(a$seg, b$seg); fb = formulas_against(b$seg, a$seg)
  nt = c(n_distinct(a$cells$table), n_distinct(b$cells$table))
  j = if (nt[1] == nt[2]) full_join(a$cells, b$cells, by = c("table", "row", "col"), suffix = c("_a", "_b"))
  bind_cols(tibble(math_a = nrow(fa), math_b = nrow(fb), math_a_only = sum(fa$differs), math_b_only = sum(fb$differs),
         num_a = length(a$num), num_b = length(b$num), num_a_only = length(left_over(a$num, b$num)), num_b_only = length(left_over(b$num, a$num)),
         tables_a = nt[1], tables_b = nt[2], structure_differs = nt[1] != nt[2], cells = if (is.null(j)) 0L else nrow(j),
         cells_agreed = if (is.null(j)) 0L else sum(coalesce(j$cell_a, NONE) == coalesce(j$cell_b, NONE))), cell_sets(a$cells, b$cells, NONE))
}

furniture <- map(set_names(unique(smp$path)), function(p) { s = pdftools::pdf_pagesize(p); furniture_of(layer_of(p), s$width > s$height) })

one_page <- function(key, path, page, markdown, ...) {
  layer = layer_of(path)
  f = furniture[[path]][[page]]
  ks = counter_here(layer, page)
  raw = c(list(existing = store_pages(markdown) |> filter(page == !!page) |> pull(text) |> str_remove(FIGURE_RX)),
          map(DIRS, function(d) { g = file.path(d, paste0(key, ".md")); if (file.exists(g)) read_utf8(g) else "" }))
  failed = map_lgl(set_names(names(raw)), failed_of, key = key)
  # A reply cut off in a loop is not compared, as in the first test.
  raw = imap(raw, function(x, who) if (failed[[who]]) "" else x)
  cut_old = map(raw, drop_page_number, page = page, ks = ks)
  cut_new = map(raw, strip_furniture, f = f, page = page, ks = ks)
  lay_new = strip_layer(layer[page], f, page, ks)
  sets = list(old = list(md = cut_old, layer = drop_page_number(layer[page], page, ks), dots = FALSE),
              new = list(md = map(cut_new, "text"), layer = lay_new$text, dots = TRUE))
  scored = imap(sets, function(s, rules) {
    p = map(s$md, prepare, dots = s$dots)
    tn = numbers_in(unlist(prose_tokens(s$layer)$tok))
    list(pairs = pmap(PAIRS, function(a, b) bind_cols(tibble(key, rules, a, b, failed = failed[[a]] || failed[[b]]), score_pair(p[[a]], p[[b]]))) |> list_rbind(),
         layer = imap(p, function(x, who) tibble(key, rules, reader = who, failed = failed[[who]], num = length(x$num), num_layer = length(tn),
                                                 num_not_layer = length(left_over(x$num, tn)), layer_not_num = length(left_over(tn, x$num)))) |> list_rbind())
  })
  gone = bind_rows(list_rbind(imap(cut_new, function(x, who) mutate(x$gone, reader = who))), mutate(lay_new$gone, reader = "layer"))
  list(pairs = list_rbind(map(scored, "pairs")), layer = list_rbind(map(scored, "layer")), gone = mutate(gone, key = key, .before = 1))
}

r <- pmap(select(smp, key, path, page, markdown), one_page)
add <- function(d) left_join(d, select(smp, key, stratum, weight), by = "key")
pairs <- add(list_rbind(map(r, "pairs"))) |>
  mutate(scanned = key %in% smp$key[map2_lgl(smp$path, smp$page, function(p, n) nchar(str_trim(layer_of(p)[n])) < 20L)],
         f_formula = math_a_only + math_b_only > 0, f_number = num_a_only + num_b_only > 0,
         f_table = if_else(rules == "old", structure_differs | cells_agreed < cells, table_differs),
         flagged = failed | f_formula | f_number | f_table, layout_only = rules == "new" & !flagged & layout_differs)
write_csv(pairs, "verify/rescore_pairs.csv")
write_csv(add(list_rbind(map(r, "layer"))), "verify/rescore_layer.csv")
gone <- list_rbind(map(r, "gone")) |> left_join(transmute(smp, key, file = basename(markdown), page, stratum), by = "key") |> select(key, file, page, stratum, reader, zone, line)
write_csv(gone, "verify/rescore_furniture.csv")

# ---- the old rules give the scores of the first test --------------------------------------------------------------
same <- c("failed", "math_a", "math_b", "math_a_only", "math_b_only", "num_a", "num_b", "num_a_only", "num_b_only", "tables_a", "tables_b", "structure_differs", "cells", "cells_agreed", "flagged")
check <- pairs |> filter(rules == "old") |> select(key, a, b, all_of(same)) |> inner_join(select(old_pairs, key, a, b, all_of(same)), by = c("key", "a", "b"), suffix = c("", "_first"))
differs <- map_int(set_names(same), function(v) sum(check[[v]] != check[[paste0(v, "_first")]] | is.na(check[[v]]) | is.na(check[[paste0(v, "_first")]])))
reproduced <- nrow(check) == nrow(old_pairs) && sum(differs) == 0

# ---- the report -----------------------------------------------------------------------------------------------
md_table <- function(d) c(paste0("| ", paste(names(d), collapse = " | "), " |"), paste0("|", strrep("---|", ncol(d))),
                          pmap_chr(mutate(d, across(everything(), as.character)), function(...) paste0("| ", paste(c(...), collapse = " | "), " |")))
all_too <- function(d) bind_rows(d, mutate(filter(d, stratum != "textbook"), stratum = "first 90 pages"), mutate(d, stratum = "all sampled")) |> mutate(stratum = factor(stratum, STRATA))
n_pct <- function(x) sprintf("%d (%.0f%%)", sum(x), 100 * mean(x))
ok <- pairs |> summarise(ok = !any(failed), .by = key) |> filter(ok) |> pull(key)
wide <- pairs |> filter(key %in% ok) |> select(key, stratum, weight, rules, a, b, flagged, f_formula, f_number, f_table, layout_only, layout_differs, math_a_only, math_b_only, num_a_only, num_b_only, cells_a_only, cells_b_only) |>
  pivot_wider(names_from = rules, values_from = c(flagged, f_formula, f_number, f_table, layout_only, layout_differs, math_a_only, math_b_only, num_a_only, num_b_only, cells_a_only, cells_b_only))
by_pair <- function(d) d |> summarise(pages = n(), `differs, old` = n_pct(flagged_old), `differs, new` = n_pct(flagged_new), `new, weighted to the library` = sprintf("%.0f%%", 100 * sum(flagged_new * weight) / sum(weight)),
    `lost its flag` = sum(flagged_old & !flagged_new), `gained a flag` = sum(!flagged_old & flagged_new),
    `formula, old > new` = sprintf("%d > %d", sum(f_formula_old), sum(f_formula_new)), `number, old > new` = sprintf("%d > %d", sum(f_number_old), sum(f_number_new)),
    `table, old > new` = sprintf("%d > %d", sum(f_table_old), sum(f_table_new)), `layout differs, no other flag` = sum(layout_only_new), .by = c(a, b))
main <- wide |> filter(a == "existing") |> by_pair() |> mutate(reader = LABEL[b], .before = 1) |> select(-a, -b)
by_stratum <- wide |> filter(a == "existing", b %in% c("haiku", "sonnet_5_6", "local")) |> all_too() |> group_by(stratum) |> group_modify(function(d, g) by_pair(d)) |> ungroup() |>
  mutate(reader = LABEL[b]) |> select(reader, stratum, everything(), -a, -b) |> arrange(match(reader, LABEL), stratum)
others <- wide |> filter(a != "existing") |> by_pair() |> mutate(pair = paste(LABEL[a], "/", LABEL[b]), .before = 1) |> select(-a, -b)
items <- pairs |> filter(key %in% ok, a == "existing") |> summarise(formulas = sum(math_a_only + math_b_only), numbers = sum(num_a_only + num_b_only), .by = c(b, rules)) |>
  pivot_wider(names_from = rules, values_from = c(formulas, numbers)) |>
  left_join(pairs |> filter(key %in% ok, a == "existing", rules == "new") |> summarise(`pages with a table on either side` = sum(tables_a + tables_b > 0), `same shape` = sum(same_shape & tables_a > 0), `of these a cell differs` = sum(same_shape & tables_a > 0 & table_differs),
      `layout differs` = sum(layout_differs), `of these a value differs` = sum(layout_differs & table_differs), `of these a table on one side only` = sum(table_one_side), .by = b), by = "b") |>
  transmute(reader = LABEL[b], `formulas, old > new` = sprintf("%d > %d", formulas_old, formulas_new), `numbers, old > new` = sprintf("%d > %d", numbers_old, numbers_new), `pages with a table on either side`, `same shape`, `of these a cell differs`, `layout differs`, `of these a value differs`, `of these a table on one side only`)
lay <- read_csv("verify/rescore_layer.csv", show_col_types = FALSE) |> filter(key %in% ok, !key %in% pairs$key[pairs$scanned]) |>
  summarise(`numbers in the reading` = sum(num), `not in the layer` = sum(num_not_layer), `in the layer, not in the reading` = sum(layer_not_num), .by = c(reader, rules)) |>
  mutate(reader = LABEL[reader]) |> arrange(match(reader, LABEL), desc(rules))
taken <- gone |> summarise(lines = n(), pages = n_distinct(key), .by = c(reader, stratum)) |> pivot_wider(names_from = stratum, values_from = c(lines, pages), values_fill = 0)
moved <- wide |> filter(a == "existing", b == "haiku", !flagged_old & flagged_new | flagged_old & !flagged_new) |> left_join(transmute(smp, key, file = basename(markdown), page), by = "key") |>
  transmute(file, page, change = if_else(flagged_new, "gained a flag", "lost its flag"), formulas = sprintf("%d > %d", math_a_only_old + math_b_only_old, math_a_only_new + math_b_only_new),
            numbers = sprintf("%d > %d", num_a_only_old + num_b_only_old, num_a_only_new + num_b_only_new), `table, old > new` = sprintf("%s > %s", f_table_old, f_table_new), `layout differs` = layout_differs_new) |> arrange(change, file, page)

lines <- c("# Step 1: the scorer with furniture, dots and table layout dealt with. Old against new", "",
  sprintf("Written %s by `store/build/verify_rescore.R`. No model was called. Agreement is still not accuracy: nothing here says which reading is right.", Sys.Date()), "",
  sprintf("The same cached readings, scored twice. The old rules give the scores of the first test (`verify/or_pairs.csv`) again: %s (%d rows compared, %d values differ).", if (reproduced) "yes, exactly" else "NO", nrow(check), sum(differs)), "",
  "## What changed", "",
  "- Furniture is worked out from the text layer of the whole PDF, not from any reading: a line at the top or bottom of a page that stands at the same end of half the document's pages, or that carries the running page number, or (at the bottom) that stands on five or more pages spread through the document. It is taken out of every reading and of the text layer, from the edge of the page inwards only.",
  "- Three or more typed dots in a formula are the same as `\\ldots`.",
  "- Furniture is recognised only at the first 3 and last 4 lines of a page. Known to be left in: the navigation bar of some slide decks (\"1. Overview\") when it is not on half the pages, a logo's words, and a footer that is part of a picture.",
  "- Tables: when two readings have the same number of tables, rows and columns, cells are compared by place, as before. Otherwise `layout differs`, and the values of the cells are compared as a set, pooled over the page. A table that only one reading has is a layout difference with nothing to compare; its numbers are still in the page's number check, its words are in no check.",
  "- Old: a page differs when a formula, a number or a cell by position differs, or the number of tables differs. New: when a formula, a number, a cell by place (same shape) or a cell value (other shape) differs. `layout differs` by itself does not flag a page here.",
  "- Weighted figures use the sampling weights as they are, not rescaled for the 5 pages left out; rescaling moves them by at most half a point.", "",
  sprintf("## Each reader against the existing reading, on the %d pages every reader finished", length(ok)), "", md_table(main), "",
  "## By document type, for Haiku 5.5, Sonnet 5.6 and local Qwen4 against the existing reading", "", md_table(by_stratum), "",
  "## Items that differ from the existing reading", "", md_table(items), "",
  "## Pages whose flag changed, Haiku 5.5 against the existing reading", "", md_table(moved), "",
  "## Numbers against the text layer (scanned pages left out)", "", md_table(lay), "",
  "## Readers against each other", "", md_table(others), "",
  "## Furniture lines taken out, by reader and document type", "", "Every line is in `store/verify/rescore_furniture.csv`.", "", md_table(taken))
write_lines(lines, OUT)
cat(lines, sep = "\n")

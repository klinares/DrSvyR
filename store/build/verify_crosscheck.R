# Step 2, cross-check of the adjudication against the scorer. No model.
#   For every item, the readings the adjudication found free of substantive error are compared pair by pair
#   under the new rules (verify_rules2.R). Where the scorer still sees a formula, a number or a table value
#   that differs between two such readings, one of three things holds: the difference is one the rules do
#   not count, the scorer is wrong, or the adjudication missed an error. The differing items are written to
#   verify/adj/item_NNN/diffs.txt, by letter, for a second look at the page image.
#   Also writes verify/adj_out/crosscheck_pairs.csv.
# Run from store/:  Rscript --no-init-file build/verify_crosscheck.R

suppressPackageStartupMessages(library(tidyverse))
source("build/verify_text.R")
source("build/verify_render.R")
source("build/verify_rules2.R")
options(verify.dots = TRUE)

smp <- read_csv("verify/sample.csv", show_col_types = FALSE)
key <- read_csv("verify/adjudication_fable_key.csv", show_col_types = FALSE)
fin <- read_csv("verify/adj_out/verdicts_long.csv", show_col_types = FALSE) |> filter(src == "final") |> select(item, letter, status)
good <- inner_join(key, fin, by = c("item", "letter")) |> filter(status %in% c("ok", "cosmetic")) |> left_join(select(smp, key, path, page), by = "key")

cell_text <- function(x) map_chr(x, function(x) stream_of(segments(x)))
NONE <- cell_text("")
furniture <- map(set_names(unique(good$path)), function(p) { s = pdftools::pdf_pagesize(p); furniture_of(layer_of(p), s$width > s$height) })
prepare <- function(item, letter, path, page) {
  md = strip_furniture(read_utf8(file.path("verify/adj", sprintf("item_%03d", item), paste0(letter, ".md"))), furniture[[path]][[page]], page, counter_here(layer_of(path), page))$text
  seg = segments(md)
  list(seg = seg, num = numbers_in(unlist(seg$tok)), cells = cells_of(md, cell_text))
}
only <- function(x) if (length(x)) paste0("    ", x, collapse = "\n") else "    (none)"
pair <- function(la, lb, a, b) {
  fa = formulas_against(a$seg, b$seg); fb = formulas_against(b$seg, a$seg)
  ma = a$seg$text[fa$segment[fa$differs]]; mb = b$seg$text[fb$segment[fb$differs]]
  na = left_over(a$num, b$num); nb = left_over(b$num, a$num)
  cs = cell_sets(a$cells, b$cells, NONE)
  n = length(ma) + length(mb) + length(na) + length(nb) + cs$cells_a_only + cs$cells_b_only
  text = if (n > 0) paste0("== ", la, " against ", lb, " ==\n  formulas in ", la, " with no match in ", lb, ":\n", only(ma), "\n  formulas in ", lb, " with no match in ", la, ":\n", only(mb),
      "\n  numbers in ", la, " not in ", lb, ": ", paste(na, collapse = "  "), "\n  numbers in ", lb, " not in ", la, ": ", paste(nb, collapse = "  "),
      "\n  table cell values only in ", la, ": ", cs$cells_a_only, "; only in ", lb, ": ", cs$cells_b_only, if (cs$layout_differs) "; the tables are laid out differently" else "", "\n") else ""
  tibble(a = la, b = lb, formulas = length(ma) + length(mb), numbers = length(na) + length(nb), cells = cs$cells_a_only + cs$cells_b_only, layout_differs = cs$layout_differs, text)
}
one <- function(d, g) {
  p = pmap(select(d, letter, path, page), function(letter, path, page) prepare(g$item, letter, path, page)) |> set_names(d$letter)
  if (length(p) < 2) return(tibble())
  r = combn(sort(d$letter), 2, simplify = FALSE) |> map(function(x) pair(x[1], x[2], p[[x[1]]], p[[x[2]]])) |> list_rbind()
  if (any(nzchar(r$text))) write_file(paste(r$text[nzchar(r$text)], collapse = "\n"), file.path("verify/adj", sprintf("item_%03d", g$item), "diffs.txt"))
  select(r, -text)
}
out <- good |> group_by(item) |> group_modify(one) |> ungroup()
write_csv(out, "verify/adj_out/crosscheck_pairs.csv")
hit <- filter(out, formulas + numbers + cells > 0)
cat(nrow(out), "pairs of readings without substantive error;", nrow(hit), "pairs on", n_distinct(hit$item), "items where the scorer still sees a difference\n")
cat("items:", paste(sort(unique(hit$item)), collapse = " "), "\n")

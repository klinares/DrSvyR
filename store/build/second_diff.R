# Step 6 of the 2026-12-28 brief, first half: every page's existing reading against its second reading. No model.
#   The scorer of verify_rules2.R (formulas, numbers, table cells, furniture taken out) and, new here, the words:
#   the adjudication showed that the scorer alone misses errors in words, in code and by omission.
#   Then the rule of the text layer, for words and numbers of prose only: where the two readings differ in a
#   token, the PDF's own text says how often the page has it. A page on which every differing token stands in
#   the layer as often as in the existing reading is settled for the existing reading without a judge.
# Writes verify/full/diff/<sha12>.rds (a PDF at a time, so a stopped run goes on) and verify/full/diff_pages.csv:
#   a row a page with status same | layer_for_existing | to_settle | no_second, and what differs.
# For every page to settle, writes verify/full/settle/<key>/: A.md and B.md (the two readings in an order drawn
#   for the page; which is which is in diff_pages.csv only), diffs.txt, layer.txt, page.png, half1.png, half2.png.
# Run from store/:  Rscript --no-init-file build/second_diff.R [test]      # test: only the 120 pages of the trust test

suppressPackageStartupMessages(library(tidyverse))
source("build/verify_text.R")
source("build/verify_render.R")
source("build/verify_rules2.R")
options(verify.dots = TRUE)

ROOT <- "verify/full"
SECOND <- file.path(ROOT, "sonnet_5_6")
DIFF <- file.path(ROOT, "diff"); SETTLE <- file.path(ROOT, "settle")
LONG <- 2000; ZOOM <- 1.7
only_test <- identical(commandArgs(TRUE)[1], "test")
walk(c(DIFF, SETTLE), dir.create, recursive = TRUE, showWarnings = FALSE)

frame <- read_csv("verify/frame.csv", show_col_types = FALSE) |> distinct(sha256, path, markdown, page) |> mutate(key = sprintf("%s_p%04d", str_sub(sha256, 1, 12), page))
if (only_test) frame <- filter(frame, key %in% read_csv("verify/sample.csv", show_col_types = FALSE)$key)

cell_text <- function(x) map_chr(x, function(x) stream_of(segments(x)))
NONE <- cell_text("")
# Words, digits and identifiers outside formulas, case kept. Pictures and link targets are not words of the page.
word_tokens <- function(md) md |> str_remove_all("!\\[[^\\]]*\\]\\([^)]*\\)") |> str_replace_all("\\[([^\\]]*)\\]\\([^)]*\\)", "\\1") |> str_replace_all(DISPLAY_RX, " ") |> str_replace_all(INLINE_RX, " ") |>
  str_remove_all("</?[A-Za-z][^>\n]*>") |> stringi::stri_trans_nfkc() |> str_extract_all("[\\p{L}\\p{N}]+") |> pluck(1)
# What a formula holds in letters and digits, its LaTeX commands left out. One reading types CV as a word and the
#   other as $CV$: pooled with the words, the two agree; what a formula means is the formula check's business.
math_words <- function(seg) seg$text[seg$kind == "math"] |> str_remove_all("\\\\[A-Za-z]+") |> stringi::stri_trans_nfkc() |> str_extract_all("[\\p{L}\\p{N}]+") |> unlist() |> as.character()
prepare <- function(md) { seg = segments(md); list(seg = seg, num = numbers_in(unlist(seg$tok)), cells = cells_of(md, cell_text), words = c(word_tokens(md), math_words(seg))) }
n_of <- function(x, t) as.integer(table(factor(x, levels = t)))
show <- function(x) if (length(x)) paste0("    ", x, collapse = "\n") else "    (none)"

one_page <- function(key, page, e_raw, layer, f, ks) {
  g = file.path(SECOND, paste0(key, ".md"))
  if (!file.exists(g)) return(tibble(key, status = "no_second"))
  e_md = strip_furniture(e_raw, f, page, ks)$text; s_md = strip_furniture(read_utf8(g), f, page, ks)$text
  e = prepare(e_md); s = prepare(s_md)
  fe = formulas_against(e$seg, s$seg); fs = formulas_against(s$seg, e$seg)
  me = e$seg$text[fe$segment[fe$differs]]; ms = s$seg$text[fs$segment[fs$differs]]
  ne = left_over(e$num, s$num); ns = left_over(s$num, e$num)
  cs = cell_sets(e$cells, s$cells, NONE)
  we = left_over(e$words, s$words); ws = left_over(s$words, e$words)
  # The layer rule. Tokens that differ, and how often each stands in the existing reading, the second and the layer.
  t = unique(c(we, ws))
  lw = word_tokens(strip_layer(layer, f, page, ks)$text)
  scanned = nchar(str_trim(layer)) < 20L
  for_e = if (length(t)) n_of(lw, t) == n_of(e$words, t) else logical()
  for_s = if (length(t)) n_of(lw, t) == n_of(s$words, t) else logical()
  hard = length(me) + length(ms) + cs$cells_a_only + cs$cells_b_only + cs$table_one_side
  # A number that differs inside a formula is not a matter for the layer.
  num_in_words = all(c(ne, ns) %in% t)
  status = if (hard + length(ne) + length(ns) + length(t) == 0) "same" else if (hard == 0 && num_in_words && !scanned && all(for_e)) "layer_for_existing" else "to_settle"
  tibble(key, status, formulas = length(me) + length(ms), numbers = length(ne) + length(ns), cells = cs$cells_a_only + cs$cells_b_only, table_one_side = cs$table_one_side, layout_differs = cs$layout_differs,
         words_existing_only = length(we), words_second_only = length(ws), tokens = length(t), layer_for_existing = sum(for_e), layer_for_second = sum(for_s & !for_e), scanned,
         detail = list(list(me = me, ms = ms, ne = ne, ns = ns, we = we, ws = ws, cells = c(cs$cells_a_only, cs$cells_b_only), layout = cs$layout_differs,
                            layer_says = tibble(token = t, existing = n_of(e$words, t), second = n_of(s$words, t), layer = n_of(lw, t)))))
}
one_pdf <- function(d, g) {
  out = file.path(DIFF, paste0(str_sub(g$sha256, 1, 12), if (only_test) "_test", ".rds"))
  if (file.exists(out)) return(readRDS(out))
  layer = layer_of(g$path)
  s = pdftools::pdf_pagesize(g$path)
  fur = furniture_of(layer, s$width > s$height)
  ex = store_pages(d$markdown[1])
  r = map2(d$key, d$page, function(key, page) {
    e_raw = ex |> filter(page == !!page) |> pull(text) |> str_remove(FIGURE_RX)
    if (length(e_raw) != 1) return(tibble(key, status = "no_existing"))
    one_page(key, page, e_raw, layer[page], fur[[page]], counter_here(layer, page))
  }) |> list_rbind()
  saveRDS(r, out)
  r
}
res <- frame |> group_by(sha256, path) |> group_modify(one_pdf) |> ungroup()

# ---- the packets for the judge -------------------------------------------------------------------------------------
set.seed(20261229)
todo <- res |> filter(status == "to_settle") |> left_join(select(frame, key, markdown, page), by = "key") |> mutate(existing_is = sample(c("A", "B"), n(), replace = TRUE))
images <- function(dir, path, page) {
  s = pdftools::pdf_pagesize(path)[page, ]
  long = max(s$width, s$height)
  magick::image_read_pdf(path, pages = page, density = LONG * 72 / long) |> magick::image_write(file.path(dir, "page.png"), format = "png")
  big = magick::image_read_pdf(path, pages = page, density = ZOOM * LONG * 72 / long)
  i = magick::image_info(big)
  geo = if (i$height >= i$width) sprintf("%dx%d+0+%d", i$width, round(.56 * i$height), c(0L, round(.44 * i$height)))
        else sprintf("%dx%d+%d+0", round(.56 * i$width), i$height, c(0L, round(.44 * i$width)))
  walk2(geo, c("half1.png", "half2.png"), function(g, f) magick::image_write(magick::image_crop(big, g), file.path(dir, f), format = "png"))
}
packet <- function(key, path, page, markdown, existing_is, detail, ...) {
  dir = file.path(SETTLE, key)
  if (file.exists(file.path(dir, "diffs.txt"))) return(invisible())
  dir.create(dir, showWarnings = FALSE)
  images(dir, path, page)
  write_file(layer_of(path)[page], file.path(dir, "layer.txt"))
  e = store_pages(markdown) |> filter(page == !!page) |> pull(text) |> str_remove(FIGURE_RX)
  s = read_utf8(file.path(SECOND, paste0(key, ".md")))
  le = existing_is; ls = setdiff(c("A", "B"), le)
  write_file(e, file.path(dir, paste0(le, ".md"))); write_file(s, file.path(dir, paste0(ls, ".md")))
  x = detail
  ly = x$layer_says |> transmute(line = sprintf("    %s: %s has it %d times, %s %d times, the PDF text %d times", token, le, existing, ls, second, layer)) |> pull(line)
  write_file(paste0("formulas in ", le, " with no match in ", ls, ":\n", show(x$me), "\nformulas in ", ls, " with no match in ", le, ":\n", show(x$ms),
    "\nnumbers in ", le, " not in ", ls, ": ", paste(x$ne, collapse = "  "), "\nnumbers in ", ls, " not in ", le, ": ", paste(x$ns, collapse = "  "),
    "\ntable cell values only in ", le, ": ", x$cells[1], "; only in ", ls, ": ", x$cells[2], if (x$layout) "; the tables are laid out differently" else "",
    "\nwords, digits and identifiers outside formulas that the two do not share (case counts):\n", show(ly), "\n"), file.path(dir, "diffs.txt"))
}
pwalk(todo, packet)

flat <- res |> select(-any_of("detail")) |> left_join(select(todo, key, existing_is), by = "key") |> left_join(select(frame, key, markdown, page), by = "key")
write_csv(flat, file.path(ROOT, if (only_test) "diff_pages_test.csv" else "diff_pages.csv"), na = "")
print(count(flat, status))

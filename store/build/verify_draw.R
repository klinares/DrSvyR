# Part 2 of the conversion trust test: the frame of PDF pages and the draw. No model.
#   Writes store/verify/frame.csv (every page), frame_counts.csv and sample.csv (with weights).
# Run from store/:  Rscript --no-init-file build/verify_draw.R
# Each stratum has its own seed, so a stratum added later (the textbook) leaves the others as they are.

suppressPackageStartupMessages(library(tidyverse))
source("build/verify_text.R")

SEED <- 20261228L
TARGET <- c(textbook = 30L, lecture = 50L, lab = 15L, assignment = 15L, reading_slides = 10L)

docs <- read_csv("verify/originals.csv", show_col_types = FALSE) |> filter(ext == "pdf", status == "found")
frame <- docs |> select(id, doc_type, sha256, path, markdown, pages) |>
  mutate(p = map(markdown, store_pages), pdf_pages = map_int(path, function(f) pdftools::pdf_info(f)$pages)) |>
  unnest(p) |>
  mutate(stratum = if_else(doc_type %in% c("reading", "slides"), "reading_slides", doc_type),
         formula = has_formula(text), table = has_table(text), side = if_else(formula | table, "formula_table", "plain"),
         figure_line = str_detect(text, FIGURE_RX)) |> select(-text)
bad <- frame |> summarise(markdown = n(), .by = c(id, pages, pdf_pages)) |> filter(markdown != pages | markdown != pdf_pages)

# n from each side: half and half (the odd one to the formula side), the rest from the other side when one is short.
sides <- function(n, has) {
  ft = min(ceiling(n / 2), has[["formula_table"]])
  pl = min(n - ft, has[["plain"]])
  c(formula_table = min(n - pl, has[["formula_table"]]), plain = pl)
}
draw_stratum <- function(s, n) {
  f = frame |> filter(stratum == s) |> arrange(id, page)
  if (!nrow(f)) return(tibble())
  k = sides(n, c(formula_table = sum(f$side == "formula_table"), plain = sum(f$side == "plain")))
  set.seed(SEED + match(s, names(TARGET)))
  imap(k, function(m, sd) { g = f |> filter(side == sd); g |> slice(sample.int(nrow(g), m)) |> mutate(frame_n = nrow(g), sample_n = m) }) |> list_rbind()
}
sample_pages <- imap(TARGET, function(n, s) draw_stratum(s, n)) |> list_rbind() |>
  mutate(weight = frame_n / sample_n, key = sprintf("%s_p%04d", str_sub(sha256, 1, 12), page))
set.seed(SEED)
# The order pages are sent in; the pilot is the first 10. The textbook was added later and comes last, so
#   the order of the others is the one they were sent in.
late <- sample_pages$stratum == "textbook"
sample_pages <- bind_rows(sample_pages[late, ], sample_pages[!late, ] |> mutate(order = sample.int(n()))) |>
  mutate(order = if_else(stratum == "textbook", sum(!late) + row_number(), order))
counts <- frame |> count(stratum, side, name = "frame_pages") |>
  left_join(count(sample_pages, stratum, side, name = "sample_pages"), by = c("stratum", "side"))
write_csv(frame, "verify/frame.csv"); write_csv(counts, "verify/frame_counts.csv"); write_csv(sample_pages, "verify/sample.csv")
cat(nrow(frame), "pages in", nrow(docs), "PDFs;", nrow(bad), "with a page count that differs;", sum(frame$figure_line), "pages with an added figure line\n")
print(bad)
print(counts)
print(sample_pages |> filter(order <= 10) |> count(stratum, side))
cat("KaTeX renders x^2:", nchar(katex::katex_mathml("x^2")) > 0, "\n")

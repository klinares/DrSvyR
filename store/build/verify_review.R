# Part 5 of the conversion trust test: the review pack. No model.
#   Writes store/verify/review.html (self-contained) and store/verify/adjudication.csv.
# Run from store/:  Rscript --no-init-file build/verify_review.R
# The items are those of adjudication.csv, with their numbers and any answers kept: every page the first
#   scoring flagged and 30 it did not, in one shuffled order. Sampled pages of the textbook are added at
#   the end once they have been read. The page does not say which items are flagged; scores.csv does.

suppressPackageStartupMessages({ library(tidyverse); library(htmltools) })
source("build/verify_text.R")
source("build/verify_render.R")

ADJ <- "verify/adjudication.csv"

smp <- read_csv("verify/sample.csv", show_col_types = FALSE) |> mutate(file = basename(markdown))
s <- read_csv("verify/scores.csv", show_col_types = FALSE)
old <- read_csv(ADJ, col_types = cols(.default = "c")) |> mutate(item = as.integer(item), page = as.integer(page))
if (!"cause" %in% names(old)) old <- mutate(old, cause = NA_character_, .after = severity)
book <- smp |> filter(stratum == "textbook", key %in% s$key, !key %in% old$key) |> arrange(page)
adj <- bind_rows(old, book |> transmute(item = max(old$item) + row_number(), key, file, page = as.integer(page), stratum))
stopifnot(!anyDuplicated(adj$key), identical(adj$item[seq_len(nrow(old))], old$item))
pick <- adj |> select(item, key) |> left_join(smp, by = "key") |> left_join(select(s, key, tables_existing, tables_qwen), by = "key")

# Every segment of a reading in units: a formula is one unit, prose is cut into its tokens and what lies between.
units_of <- function(seg, differs) {
  if (!nrow(seg)) return(tibble(html = character(), tok = list(), math = logical(), off = logical()))
  imap(seq_len(nrow(seg)), function(i, ...) {
    r = seg[i, ]
    if (r$kind == "math") return(tibble(html = coalesce(r$html, paste0("<code class='bad'>", htmlEscape(r$text), "</code>")), tok = r$tok, math = TRUE, off = i %in% differs))
    p = prose_tokens(r$text, r$line_start)
    from = c(1L, p$end + 1L)
    gap = str_sub(r$text, from, c(p$start - 1L, nchar(r$text)))
    piece = str_sub(r$text, p$start, p$end)
    tibble(html = htmlEscape(str_replace_all(c(rbind(gap, c(piece, ""))), R_DOLLAR, "$")), tok = c(rbind(list(character()), c(p$tok, list(character())))), math = FALSE, off = FALSE)
  }) |> list_rbind() |> mutate(tok = map(tok, function(t) t[t != BREAK]))
}
# Marks: a formula that the score counts as different; a word, number or sign of the prose that the other
#   reading does not render at that place.
marked <- function(e, q) {
  se = segments(e); sq = segments(q)
  fe = formulas_against(se, sq); fq = formulas_against(sq, se)
  ue = units_of(se, fe$segment[fe$differs]); uq = units_of(sq, fq$segment[fq$differs])
  a = as.character(unlist(ue$tok)); b = as.character(unlist(uq$tok))
  ops = if (length(a) && length(b)) as.data.frame(diffobj::ses_dat(a, b, warn = FALSE)) else NULL
  left_a = if (is.null(ops)) seq_along(a) else ops$id.a[ops$op == "Delete"]
  left_b = if (is.null(ops)) seq_along(b) else which(ops$op[ops$op != "Delete"] == "Insert")
  side = function(u, left, tag) {
    unit = rep(seq_len(nrow(u)), lengths(u$tok))
    hit = u$off | (!u$math & seq_len(nrow(u)) %in% unit[left])
    paste0(if_else(hit, paste0("<", tag, ">", u$html, "</", tag, ">"), u$html), collapse = "")
  }
  list(a = side(ue, left_a, "del"), b = side(uq, left_b, "ins"))
}
source_html <- function(md) paste0("<details><summary>Markdown as typed</summary><pre>", htmlEscape(md), "</pre></details>")
one <- function(item, key, path, page, file, markdown, tables_existing, tables_qwen, ...) {
  r = readings(key, path, page, markdown)
  failed = !file.exists(file.path("verify/qwen", paste0(key, ".md")))
  d = marked(r$e, r$q)
  img = base64enc::base64encode(file.path("verify/png", paste0(key, ".png")))
  note = if (failed) "<p class='note'>Qwen gave no reading: the call failed.</p>" else if (tables_existing != tables_qwen)
    sprintf("<p class='note'>Table structure differs: existing has %d, Qwen has %d.</p>", tables_existing, tables_qwen) else ""
  paste0("<section id='i", item, "'><h2>", item, ". ", htmlEscape(file), ", page ", page, "</h2>", note, "<div class='row'><div class='img'><img loading='lazy' alt='Page image' src='data:image/png;base64,", img,
         "'></div><div><h3>Existing</h3><pre>", d$a, "</pre>", source_html(r$e), "</div><div><h3>Qwen</h3><pre>", d$b, "</pre>", source_html(r$q), "</div></div></section>")
}
css <- "body{font:15px/1.45 system-ui,sans-serif;margin:0 16px;background:#fff;color:#1a1a1a}h2{font-size:1.05rem;border-top:2px solid #444;padding-top:12px}h3{margin:.3em 0;font-size:.95rem}
.row{display:grid;grid-template-columns:minmax(0,1.2fr) minmax(0,1fr) minmax(0,1fr);gap:14px;align-items:start}.img{position:sticky;top:4px}img{width:100%;border:1px solid #bbb}
pre{white-space:pre-wrap;overflow-wrap:anywhere;font:13px/1.45 Consolas,monospace;background:#f6f6f6;padding:8px;margin:0}del{background:#ffd6d6;text-decoration:none}ins{background:#cfe8ff;text-decoration:none}
pre math{font-size:1.15em}[mathvariant^=bold]{font-weight:bold;-webkit-text-stroke:.5px currentColor}pre .katex{white-space:normal}del:has(math),ins:has(math){display:inline-block;max-width:100%;overflow-x:auto;padding:2px 5px;border:2px solid #d66}ins:has(math){border-color:#48c}
.note{background:#fff3cd;padding:4px 8px;margin:.3em 0}
.bad{color:#b00020}li{overflow-x:auto;margin:.3em 0}@media(max-width:900px){.row{grid-template-columns:1fr}.img{position:static}}"
top <- paste0("<h1>Conversion review: ", nrow(pick), " pages</h1><p>Each item shows the page image, the existing markdown and Qwen's reading, with formulas rendered. Red marks what only the existing reading renders; blue marks what only Qwen renders. ",
  "Not marked: spacing, headings, emphasis, bullets, code fences, and formulas typed differently that render the same. The slide or page number at the end of a page is left out. ",
  "Write your answers in <b>adjudication.csv</b>, on the row with the same item number: <b>existing_ok</b> and <b>qwen_ok</b> (yes or no, against the page image), <b>severity</b> (substantive or cosmetic), <b>cause</b> and <b>note</b>. ",
  "Added figure descriptions have been taken out of the existing reading.</p>")
body <- pmap_chr(select(pick, item, key, path, page, file, markdown, tables_existing, tables_qwen), one)
write_file(paste0("<!doctype html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width'><title>Conversion review</title><style>", css, "</style></head><body>",
                  top, paste(body, collapse = "\n"), "</body></html>"), "verify/review.html")
write_csv(adj, ADJ, na = "")
cat(nrow(pick), "items,", nrow(book), "of them new;", sum(str_detect(body, "<del>|<ins>")), "with a mark;", round(file.size("verify/review.html") / 1e6, 1), "MB\n")
cat("flagged now but not in the pack:", sum(s$flagged & !s$key %in% pick$key), "\n")

# Part 6 of the conversion trust test: the numbers, as markdown. No model, and no verdict on either reading.
#   Writes ../planning/checks_2026-12-28/conversion_test.md from the files in store/verify/.
# Run from store/:  Rscript --no-init-file build/verify_report.R

suppressPackageStartupMessages(library(tidyverse))

OUT <- "../planning/checks_2026-12-28/conversion_test.md"
rd <- function(f) read_csv(file.path("verify", f), show_col_types = FALSE)
orig <- rd("originals.csv"); src <- rd("sources.csv"); frame <- rd("frame.csv"); smp <- rd("sample.csv"); s <- rd("scores.csv"); v1 <- rd("scores_v1.csv")
rev <- rd("adjudication.csv")
meta <- map(file.path("verify/qwen", paste0(s$key, ".json")), jsonlite::read_json)

pct <- function(x) sprintf("%.0f%%", 100 * x)
num <- function(x, d = 2) if_else(is.na(x), "-", formatC(x, format = "f", digits = d))
md_table <- function(d) c(paste0("| ", paste(names(d), collapse = " | "), " |"), paste0("|", strrep("---|", ncol(d))),
                          pmap_chr(mutate(d, across(everything(), as.character)), function(...) paste0("| ", paste(c(...), collapse = " | "), " |")))
med <- function(x) num(median(x, na.rm = TRUE), 3)
wshare <- function(x, w) sum(x * w) / sum(w)

p0 <- orig |> mutate(kind = if_else(ext == "pdf", "PDF", "qmd, Rmd, md")) |>
  summarise(documents = n(), found = sum(status == "found"), changed = sum(status == "changed"), missing = sum(status == "missing"),
            pages_found = sum(pages[status == "found"], na.rm = TRUE), pages_missing = sum(pages[status != "found"], na.rm = TRUE), .by = kind)
p1 <- src |> filter(!known) |> transmute(document = id, `characters, markdown minus original` = chars_diff_known,
                                         `lines only in original` = lines_original_only, `lines only in markdown` = lines_markdown_only)
counts <- frame |> count(stratum, side, name = "frame pages") |> left_join(count(smp, stratum, side, name = "sampled"), by = c("stratum", "side"))

both <- s |> left_join(v1 |> select(key, old = flagged, old_formula = f_formula, old_table = f_table, old_number = f_number, old_prose = f_prose, old_failed = f_failed,
                                    old_e = math_existing_only, old_q = math_qwen_only, old_ne = num_existing_only, old_nq = num_qwen_only), by = "key")
# Rows for each stratum, for the first 90 pages (all but the textbook, which was added later) and for all.
STRATA <- c("lecture", "lab", "assignment", "reading_slides", "first 90 pages", "textbook", "all sampled")
all_too <- function(d) bind_rows(d, mutate(filter(d, stratum != "textbook"), stratum = "first 90 pages"), mutate(d, stratum = "all sampled")) |>
  mutate(stratum = factor(stratum, STRATA)) |> arrange(stratum)
no_old <- function(x) if_else(is.na(x), "-", as.character(x))
of_n <- function(x) if (anyNA(x)) "-" else sprintf("%d (%s)", sum(x), pct(mean(x)))
flags <- both |> all_too() |>
  summarise(pages = n(), `flagged, old` = of_n(old), `flagged, new` = of_n(flagged), `old, weighted to frame` = if (anyNA(old)) "-" else pct(wshare(old, weight)), `new, weighted to frame` = pct(wshare(flagged, weight)),
            `lost its flag` = no_old(sum(old & !flagged)), `gained a flag` = no_old(sum(!old & flagged)), .by = stratum)
new_n <- function(d) c(sum(d$f_formula), sum(d$f_table), sum(d$f_structure), sum(d$f_number), NA, sum(d$f_failed), sum(d$flagged))
first <- filter(both, stratum != "textbook")
why <- tibble(reason = c("formula", "table: cells differ", "table: structure differs", "number", "prose share under 0.95", "Qwen call failed", "any (pages flagged)"),
  `old, first 90` = c(sum(first$old_formula), sum(first$old_table), NA, sum(first$old_number), sum(first$old_prose), sum(first$old_failed), sum(first$old)),
  `new, first 90` = new_n(first), `new, textbook` = new_n(filter(both, stratum == "textbook")), `new, all` = new_n(both)) |>
  mutate(across(-reason, function(x) coalesce(as.character(x), "not a reason")))
# Checked by eye on 2026-12-28: on these pages the numbers only Qwen has are those of the running header.
book <- filter(s, stratum == "textbook")
header_only <- with(book, f_number & !f_formula & !f_table & !f_structure & !f_failed & num_existing_only == 0)
reasons <- s |> all_too() |>
  summarise(formula = sum(f_formula), `table cell` = sum(f_table), `structure differs` = sum(f_structure), number = sum(f_number), `Qwen call failed` = sum(f_failed), .by = stratum)
wording <- s |> mutate(w = words_existing_only + words_qwen_only > 0) |> all_too() |>
  summarise(pages = n(), `layer words in existing` = med(layer_in_existing), `layer words in Qwen` = med(layer_in_qwen), `existing prose in layer` = med(existing_in_layer), `Qwen prose in layer` = med(qwen_in_layer),
            `share under 0.95` = sum(low_prose), `of these not flagged` = sum(low_prose & !flagged), `some word differs` = sum(w), `of these not flagged ` = sum(w & !flagged), .by = stratum)
agree <- both |> all_too() |>
  summarise(`formulas existing / Qwen` = paste(sum(math_existing), "/", sum(math_qwen)), `existing differs, old` = no_old(sum(old_e)), `existing differs, new` = sum(math_existing_only), `Qwen differs, old` = no_old(sum(old_q)), `Qwen differs, new` = sum(math_qwen_only),
            `cells agreed` = sum(cells_agreed, na.rm = TRUE), `cells compared` = sum(cells, na.rm = TRUE), `pages where structure differs` = sum(f_structure), .by = stratum)
numbers <- s |> all_too() |>
  summarise(`numbers existing / Qwen / layer` = paste(sum(num_existing), "/", sum(num_qwen), "/", sum(num_layer)), `existing, not Qwen` = sum(num_existing_only), `Qwen, not existing` = sum(num_qwen_only),
            `existing, not layer` = sum(num_existing_not_layer, na.rm = TRUE), `layer, not existing` = sum(num_layer_not_existing, na.rm = TRUE),
            `Qwen, not layer` = sum(num_qwen_not_layer, na.rm = TRUE), `layer, not Qwen` = sum(num_layer_not_qwen, na.rm = TRUE), .by = stratum)
worst <- s |> filter(flagged) |> mutate(across(c(cells, cells_agreed), function(x) coalesce(x, 0)), differ = math_existing_only + math_qwen_only + (cells - cells_agreed) + num_existing_only + num_qwen_only,
                     low = pmin(layer_in_existing, layer_in_qwen, existing_in_layer, qwen_in_layer, na.rm = TRUE)) |>
  arrange(desc(f_failed), desc(differ), desc(f_structure), low) |> head(10) |>
  transmute(file = basename(markdown), page, `formulas in one only` = math_existing_only + math_qwen_only, `cells that differ` = if_else(f_structure, "structure", as.character(cells - cells_agreed)),
            `numbers in one only` = num_existing_only + num_qwen_only, `lowest prose share` = num(low), `Qwen failed` = if_else(f_failed, "yes", "no"))
sec <- s$seconds
rate <- wshare(sec, s$weight)
n_all <- sum(orig$pages, na.rm = TRUE)

lines <- c(
  "# Conversion trust test: numbers", "",
  sprintf("Written %s by `store/build/verify_report.R`. No verdict on which reading is right: the pages in `store/verify/review.html` are to be adjudicated first.", Sys.Date()), "",
  "## Raw files (Part 0)", "", md_table(p0), "",
  sprintf("%d of %d documents (%s) have no file with the recorded sha256 under `D:/repos`. They are the 12 `sampling` book chapters in markdown. The textbook PDF was not found at first; it was added later as `store/verify/raw/practical_tools_textbook.pdf`, with the recorded sha256. The search was by content, not only by name, except that in `DrSvyR/` and `scratchbuild/` only text files sharing a name with an original were hashed.",
          sum(orig$status != "found"), nrow(orig), sprintf("%.1f%%", 100 * mean(orig$status != "found"))), "",
  "## Text sources (Part 1)", "",
  sprintf("%d compared. %d are identical once the YAML headers and line endings are ignored. %d are identical once the converter's documented rewrites are also allowed for (chunk openers, email addresses, user folders, escaped dollar signs). The other %d:",
          nrow(src), sum(src$strict), sum(src$known), sum(!src$known)), "", md_table(p1), "",
  "In the first, one code fence was added. In the second, one `set.seed()` value differs from the original: the exercise asks for digits of a student ID, and the converter replaced private strings from a list, so this is probably a redaction (the list itself was not available to check).", "",
  "## Frame and sample (Part 2)", "", sprintf("%s pages in %d PDFs. %d pages drawn. The 30 textbook pages were drawn after the others were scored, with the seed set for that stratum from the start; the other 90 are unchanged.",
          format(nrow(frame), big.mark = ","), n_distinct(frame$id), nrow(smp)), "", md_table(counts), "",
  "## Pages flagged, old and new scoring", "",
  "Old: the first scoring, which compared formulas as typed and also flagged a low prose share. New: formulas, numbers and cells compared as what they render to. The readings are the same cached ones. The textbook was added after the change, so it has no old count; compare old with new on the first 90 pages.", "",
  md_table(flags), "", "By reason (a page can have several):", "", md_table(why), "", "New reasons by stratum:", "", md_table(reasons), "",
  sprintf("Of the %d textbook pages flagged, %d are flagged only because Qwen kept the running header at the top of the page (chapter, section and page number), which the existing reading left out. The rule for page numbers covers only the end of a page.",
          sum(book$flagged), sum(header_only)), "",
  "On textbook pages 312 and 361 most cells differ because the two readings lay out a two-level table header differently, which moves the rows or columns; cells are compared by position. On page 109 Qwen's text has a carriage return in place of `\\r` in two `\\right`, so those two formulas do not render. On page 409 one KaTeX failure comes from the scorer, which misreads a dollar sign inside maths; the page is flagged for other reasons too.", "",
  "## How the new scoring compares (Part 4)", "",
  "- Formulas are rendered with KaTeX to MathML. A formula agrees when its tokens, with sub- and superscripts, fractions, roots, accents and matrices, also appear as often in what the other page renders to; so splitting, `aligned` and maths typed as plain text make no difference.",
  "- Taken as the same: upright and italic letters, long and short arrows, `\\bar` and `\\overline`, `\\hat` and `\\widehat`, kinds of horizontal dots, all spacing, end punctuation. Kept as different: bold, letter case, a superscript set as plain text (7th).",
  "- Maths that is only a number counts as a number; unicode arrows and Greek letters count as their LaTeX forms; lines that parse as R are not searched for maths.",
  "- The slide or page number is dropped from both readings and the text layer when it stands at the end of the page, also just above a footer.",
  "- Table cells are compared by position, and only when both readings have the same number of tables. A table typed without outer pipes counts as a table.", "",
  "## Formulas and tables", "", "Old counts and new counts are of formulas in one reading that the other does not have.", "", md_table(agree), "",
  "## Words (reported, not flagged)", "",
  "Medians of word shares over pages. The text layer includes the words inside plots, which both readings were told to leave out. `some word differs` counts pages where a word of three letters or more is in one reading only; it includes headers, footers and words in pictures that one reading left out.", "", md_table(wording), "",
  "## Numbers", "",
  "Numbers, counting repeats:", "", md_table(numbers), "",
  sprintf("KaTeX does not render %d of %d formulas in the existing reading and %d of %d in Qwen's. Scanned pages (no text layer): %d of %d.",
          sum(s$katex_fail_existing), sum(s$math_existing), sum(s$katex_fail_qwen), sum(s$math_qwen), sum(s$scanned), nrow(s)), "",
  "## Qwen4 on this machine", "",
  sprintf("Digest `%s`. %d pages read, %d failed (error, empty or cut off). Seconds a page: median %.0f, mean %.0f, longest %.0f; the mean weighted to the frame is %.0f. At that rate all %s pages take %.0f hours.",
          paste(unique(map_chr(meta, "digest")), collapse = ", "), nrow(s), sum(s$qwen_failed), median(sec), mean(sec), max(sec), rate,
          format(n_all, big.mark = ","), n_all * rate / 3600), "",
  "Settings: 150 dpi, temperature 0, fixed seed, thinking off (`reasoning_effort = \"none\"`), 8,000 output tokens, one page a call.", "",
  "## Ten worst pages", "", "Ranked by failed calls, then by the count of formulas, cells and numbers on which the two readings differ, then by the lowest prose share.", "", md_table(worst), "",
  "## Run and not run", "",
  sprintf("- Run: Parts 0 to 5, the new scoring, then the textbook pages. The pack has %d items, the textbook from item 84 on: %d are flagged by the new scoring; %d flagged pages are not in it.",
          nrow(rev), sum(s$key[s$flagged] %in% rev$key), sum(!s$key[s$flagged] %in% rev$key)),
  "- Not run: the 12 `sampling` chapters, for want of the raw files; the adjudication; any page outside the sample.",
  sprintf("- The %d figure descriptions added to the existing markdown after conversion were taken out before scoring and are not judged here.", sum(frame$figure_line)))
dir.create(dirname(OUT), showWarnings = FALSE, recursive = TRUE)
write_lines(lines, OUT)
cat(lines, sep = "\n")

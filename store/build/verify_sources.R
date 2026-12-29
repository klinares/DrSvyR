# Part 1 of the conversion trust test: each found qmd, Rmd and md original against the body of its
#   markdown. No model. Writes store/verify/sources.csv.
# Run from store/:  Rscript --no-init-file build/verify_sources.R
# strict: same text once both YAML headers and line endings are ignored (and blank lines at the ends).
# known: same text once the converter's documented rewrites are also allowed for: chunk openers
#   ```{r ...} to ```r, [email], ~/ for a user folder, and \$ for a dollar sign.

suppressPackageStartupMessages(library(tidyverse))
source("build/verify_text.R")

trim_blank <- function(x) str_remove(str_remove(x, "^\\s*\n"), "\\s+$")
no_yaml <- function(x) str_remove(x, "(?s)^---[ \t]*\n.*?\n(---|\\.\\.\\.)[ \t]*(\n|$)")
rewrites <- function(x) x |>
  str_replace_all("(?m)^([ \t]*)(`{3,})[ \t]*\\{[ \t]*[=.]?([A-Za-z0-9_+-]+)[^}\n]*\\}[ \t]*$", function(m) {
    p = str_match(m, "^([ \t]*)(`{3,})[ \t]*\\{[ \t]*[=.]?([A-Za-z0-9_+-]+)")
    paste0(p[, 2], p[, 3], tolower(p[, 4])) }) |>
  str_replace_all(EMAIL_RX, "[email]") |> str_replace_all(USER_DIR_RX, "~/") |> str_replace_all(fixed("\\$"), "$")

# Lines on one side only, counting repeats.
only_in <- function(a, b) {
  k = full_join(count(tibble(l = a), l), count(tibble(l = b), l), by = "l", suffix = c("_a", "_b"))
  k |> mutate(d = coalesce(n_a, 0L) - coalesce(n_b, 0L)) |> filter(d > 0, str_trim(l) != "") |> uncount(d) |> pull(l)
}

compare <- function(path, markdown, ...) {
  a = trim_blank(no_yaml(str_remove(read_utf8(path), "^\ufeff")))
  b = trim_blank(store_body(markdown))
  a2 = rewrites(a)
  b2 = rewrites(b)
  la = str_split_1(a2, "\n")
  lb = str_split_1(b2, "\n")
  gone = only_in(la, lb)
  new = only_in(lb, la)
  tibble(strict = a == b, known = a2 == b2, chars_original = nchar(a), chars_markdown = nchar(b),
         chars_diff_known = nchar(b2) - nchar(a2), strict_lines = length(only_in(str_split_1(a, "\n"), str_split_1(b, "\n"))),
         lines_original_only = length(gone), lines_markdown_only = length(new),
         example = str_trunc(paste(c(head(gone, 1), head(new, 1)), collapse = " => "), 160))
}

docs <- read_csv("verify/originals.csv", show_col_types = FALSE) |> filter(ext != "pdf", status == "found")
res <- docs |> select(id, ext, path, markdown) |> bind_cols(list_rbind(pmap(docs, compare)))
write_csv(select(res, -path), "verify/sources.csv")
cat(nrow(res), "compared;", sum(res$strict), "strictly identical;", sum(res$known), "identical after the known rewrites\n")
print(count(res, ext, strict, known))
print(res |> filter(!known) |> select(id, chars_diff_known, lines_original_only, lines_markdown_only, example), n = 80, width = 260)

# Shared by the verify_*.R scripts of the conversion trust test: reading the store's markdown by page,
#   and the patterns the converter used (SurvAI_Expert/build/inbox.R and home/convert.R, git 8e1665d^).
# Function definitions and constants only.

INLINE_RX <- "(?<![\\\\$\\w])\\$(?!\\$|\\s)([^$\\n]+?)(?<!\\s)\\$(?!\\d)"
DISPLAY_RX <- "(?s)\\$\\$(.+?)\\$\\$"
CODE_RX <- "(?s)```.*?```|`[^`\n]+`"
EQN_RX <- "\\((\\d+(?:\\.\\d+)*[a-z]?)\\)"
EMAIL_RX <- "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}"
USER_DIR_RX <- "(?i)(?<![A-Za-z0-9])[A-Z]:(?:/|\\\\{1,2})Users(?:/|\\\\{1,2})[^/\\\\\\s\"'`]+(?:/|\\\\{1,2})"
# The figure descriptions added after conversion by a second model call: one last line of a page. They
#   are not on the page, so they are taken out before a page is compared.
FIGURE_RX <- "(?s)\\n*\\*\\[Figure: .*?\\]\\*\\s*$"
TABLE_RULE_RX <- "(?m)^\\s*\\|?\\s*:?-{2,}:?\\s*(\\|\\s*:?-{2,}:?\\s*)*\\|?\\s*$"

read_utf8 <- function(f) str_remove_all(read_file(f, locale = locale(encoding = "UTF-8")), "\r")

# The markdown below the YAML header.
store_body <- function(f) str_remove(read_utf8(f), "(?s)^---\n.*?\n---\n")

# One row per page of a converted PDF: page, text.
store_pages <- function(f) {
  b = store_body(f)
  at = str_locate_all(b, "<!-- page \\d+ -->")[[1]]
  if (!nrow(at)) return(tibble(page = integer(), text = character()))
  tibble(page = as.integer(str_extract(str_sub(b, at[, 1], at[, 2]), "\\d+")),
         text = str_trim(str_sub(b, at[, 2] + 1L, c(at[-1, 1] - 1L, nchar(b)))))
}

strip_code <- function(md) str_remove_all(md, CODE_RX)

has_formula <- function(md) { p = strip_code(md); str_detect(p, DISPLAY_RX) | str_detect(p, INLINE_RX) }
has_table <- function(md) { p = strip_code(md); str_detect(p, TABLE_RULE_RX) & str_detect(p, "(?m)^\\s*\\|.*\\|") }

# ---- pieces of a reading, for the scores ----------------------------------------------------------------------

# NFKC turns ligatures into letters; soft hyphens go; a word broken at a line end is joined.
norm_text <- function(x) x |> stringi::stri_trans_nfkc() |> str_remove_all("\u00ad") |>
  str_replace_all("[\u2018\u2019]", "'") |> str_replace_all("[\u201c\u201d]", "\"") |> str_replace_all("[\u2010\u2011\u2212]", "-") |>
  str_replace_all("(?<=\\p{L})-[ \t]*\n\\s*(?=\\p{Ll})", "") |> str_replace_all(EMAIL_RX, " ") |> str_remove_all(fixed("[email]"))
# The slide number a page ends with ("48 / 71"), which the store's assembly dropped.
drop_slide_number <- function(x) str_remove(x, "\n\\s*\\d{1,4}\\s*/\\s*\\d{1,4}\\s*$")
drop_marks <- function(x) x |> str_replace_all("!?\\[([^\\]]*)\\]\\([^)]*\\)", "\\1") |> str_remove_all("</?[A-Za-z][^>\n]*>") |>
  str_remove_all(fixed("\\$")) |> str_remove_all("[*`#|]")
flat_math <- function(x) x |> str_replace_all("\\{,\\}", ",") |> str_remove_all("\\\\(begin|end)\\{[^}]*\\}(\\{[lcr|]*\\})?") |>
  str_replace_all("\\\\[A-Za-z]+", " ") |> str_remove_all("[_^{}\\\\]")

# Words of two letters or more, lower case, hyphens, apostrophes and underscores inside a word taken out
#   (read_csv is one word in every reading).
words_of <- function(x) str_to_lower(x) |> str_replace_all("(?<=\\p{L})[-'_](?=\\p{L})", "") |> str_extract_all("\\p{L}{2,}") |> pluck(1)
numbers_of <- function(x) {
  n = str_extract_all(x, "\\d{1,3}(?:,\\d{3})+(?:\\.\\d+)?|\\d*\\.\\d+|\\d+")[[1]]
  str_replace(str_remove_all(n, ","), "^\\.", "0.")
}
prose_only <- function(md) md |> strip_code() |> str_replace_all(DISPLAY_RX, " ") |> str_replace_all(INLINE_RX, " ") |> drop_marks()
whole_reading <- function(md) md |> drop_marks() |> flat_math()
numbers_md <- function(md) md |> drop_marks() |> str_replace_all("\\{,\\}", ",") |> numbers_of()

# How many of a are also in b, counting repeats; and what is left over.
n_shared <- function(a, b) { i = intersect(a, b); if (!length(i)) 0L else sum(pmin(table(a)[i], table(b)[i])) }
left_over <- function(a, b) {
  u = unique(a)
  k = map_int(u, function(x) max(0L, sum(a == x) - sum(b == x)))
  rep(u, k)
}
share_in <- function(a, b) if (length(a)) n_shared(a, b) / length(a) else NA_real_

# Displayed and inline maths outside code, with the normalised form of inbox.R (formulas_of).
latex_norm <- function(x) x |> str_trim() |> str_remove_all("\\\\tag\\*?\\{[^}]*\\}") |>
  str_remove(paste0("(?:\\\\q?quad)?\\s*", EQN_RX, "\\s*$")) |> str_remove_all("\\\\(left|right)(?![A-Za-z])") |> str_remove_all("\\s+")
# Looser: also without spacing commands, font commands, braces and end punctuation. Reported beside, never used to flag.
latex_loose <- function(x) latex_norm(str_remove_all(x, "\\\\(,|;|:|!|quad|qquad|text|textrm|textit|mathrm|mathbf|mathit|boldsymbol|bm|displaystyle)(?![A-Za-z])|\\\\ ")) |>
  str_remove_all("[{}]") |> str_remove("[.,;]+$")
kx <- function(expr, display = FALSE)
  tryCatch(as.character(suppressWarnings(katex::katex_html(expr, displayMode = display, include_css = FALSE, preview = FALSE, output = "mathml"))),
           error = function(e) NA_character_)
math_of <- function(md) {
  prose = strip_code(md)
  d = str_match_all(prose, DISPLAY_RX)[[1]][, 2]
  i = str_match_all(str_replace_all(prose, DISPLAY_RX, " "), INLINE_RX)[[1]][, 2]
  tibble(tex = c(d, i), display = rep(c(TRUE, FALSE), c(length(d), length(i)))) |>
    mutate(norm = latex_norm(tex), loose = latex_loose(tex), html = map2_chr(tex, display, kx))
}

# A table may be typed without the outer pipes (a | b over ---|---): they are put in.
outer_pipes <- function(l) {
  piped = str_detect(l, "(?<!\\\\)\\|")
  rule = piped & str_detect(l, "^[\\s|:-]+$") & str_detect(l, "--")
  g = cumsum(piped != lag(piped, default = FALSE))
  bare = piped & g %in% g[rule] & !str_detect(l, "^\\s*\\|")
  if_else(bare, paste0("| ", str_remove(str_trim(l), "\\|$"), " |"), l)
}
# Markdown tables outside code: one row per cell (table, row, col, cell); the rule line is dropped.
#   clean turns the text of the cells into what is compared.
cells_of <- function(md, clean = str_trim) {
  l = outer_pipes(str_split_1(strip_code(md), "\n"))
  is_row = str_detect(l, "^\\s*\\|.*\\|\\s*$")
  g = cumsum(is_row & !lag(is_row, default = FALSE))
  t = tibble(l = str_trim(l), g, rule = str_detect(l, "^[\\s|:-]+$") & str_detect(l, "--")) |> filter(is_row) |>
    filter(any(rule), .by = g) |> filter(!rule)
  if (!nrow(t)) return(tibble(table = integer(), row = integer(), col = integer(), cell = character()))
  t |> mutate(table = dense_rank(g)) |> mutate(row = row_number(), .by = table) |>
    mutate(cell = map(l, function(x) str_split_1(str_sub(x, 2, -2), "(?<!\\\\)\\|"))) |> select(table, row, cell) |>
    unnest(cell) |> mutate(col = row_number(), cell = clean(cell), .by = c(table, row))
}

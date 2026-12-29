# Shared by verify_score.R and verify_review.R: a page of markdown as the tokens it renders to.
#   Prose gives words, numbers and signs; a formula gives the leaves of KaTeX's MathML with its
#   structure (sub- and superscripts, fractions, roots, accents, matrices). Two readings that render
#   alike give the same tokens however they were typed, split into formulas or wrapped in aligned.
# Function definitions and constants only. Needs verify_text.R.
# Taken as the same: upright and italic letters, long and short arrows, \bar and \overline, \hat and
#   \widehat, centred and low dots, letter variants that NFKC joins, and all spacing.
# Kept as different: bold, letter case, sub- and superscripts, a slash and a built-up fraction.

NUM_RX <- "\\d{1,3}(?:,\\d{3})+(?:\\.\\d+)?|\\d*\\.\\d+|\\d+"
SUPS <- "[\u2070\u00b9\u00b2\u00b3\u2074-\u2079]+"
# Not rendered at all: the opening of a code block with its language, a table or page rule, a comment.
UNSEEN_RX <- "```[^\n`]*|(?m:^[ \t|:-]*-{3,}[ \t|:-]*$)|<!--[^\n]*?-->"
PROSE_TOKEN_RX <- paste0(UNSEEN_RX, "|\\.(?:[ \t]?\\.){2,}|\\\\?\\[email\\\\?\\]|", EMAIL_RX, "|</?[A-Za-z][^>\n]*>|", SUPS, "|", NUM_RX, "|\\p{Latin}+|\\S")
SEGMENT_RX <- paste0("(?s)```.*?```|`[^`\n]+`|\\$\\$.+?\\$\\$|", INLINE_RX)
R_DOLLAR <- "\ue000"          # stands for the $ of R code while maths is looked for
BREAK <- "\ue001"             # a row of aligned, or a \quad: the formula is compared in parts there
SPACE <- "\ue002"             # stops letters on its two sides from joining into one word
CANON <- c("\u27f6" = "\u2192", "\u27f5" = "\u2190", "\u27f7" = "\u2194", "\u27f9" = "\u21d2", "\u27f8" = "\u21d0", "\u27fa" = "\u21d4",
           "\u22ef" = "...", "\u2026" = "...", "\u2223" = "|", "\u2212" = "-", "\u2010" = "-", "\u2011" = "-", "\u2013" = "-", "\u2014" = "-",
           "\u2217" = "*", "\u22c5" = "\u00b7", "\u25cb" = "\u25ef", "\u02c9" = "\u00af", "\u203e" = "\u00af", "\u02c6" = "^", "\u02dc" = "~",
           "\u2018" = "'", "\u2019" = "'", "\u2032" = "'", "\u201c" = "\"", "\u201d" = "\"", "\u2126" = "\u03a9", "\u223c" = "~")

canon <- function(x) {
  y = if_else(x %in% names(CANON), unname(CANON[x]), stringi::stri_trans_nfkc(x))
  if_else(str_detect(y, "^[\\d.,]*\\d$"), str_replace(str_remove_all(y, ","), "^\\.", "0."), y)
}

# ---- a formula ------------------------------------------------------------------------------------------------

ml_kids <- function(n) {
  k = xml2::xml_children(n)
  mo = map_chr(k, function(x) if (xml2::xml_name(x) == "mo") xml2::xml_text(x) else "")
  is_fence = str_detect(mo, "^[\\[\\](){}|\u2223\u2225]$")
  imap(as.list(k), function(x, i) ml_tokens(x, fenced = any(is_fence[intersect(c(i - 1L, i + 1L), seq_along(k))])))
}
ml_table <- function(n, fenced) {
  rows = map(as.list(xml2::xml_children(n)), ml_kids)
  layout = str_detect(coalesce(xml2::xml_attr(n, "columnalign"), ""), "^right( left)?")
  if (!fenced) return(unlist(map(rows, function(r) c(unlist(r), BREAK))))
  row = map(rows, function(r) if (layout) unlist(r) else unlist(map(r, function(cell) c(cell, "&"))))
  c("matrix(", unlist(map(row, function(r) c(r, ";"))), ")")
}
ml_tokens <- function(n, fenced = FALSE) {
  tag = xml2::xml_name(n)
  if (tag %in% c("annotation", "mphantom")) return(character())
  if (tag == "mspace") return(if (coalesce(parse_number(coalesce(xml2::xml_attr(n, "width"), "0")), 0) >= 1) BREAK else SPACE)
  if (tag %in% c("mi", "mo", "mn", "mtext") && !length(xml2::xml_children(n))) {
    x = str_remove_all(xml2::xml_text(n), "[\u2061-\u2064\u200b]")
    if (tag == "mtext") return(c(SPACE, prose_tokens(x, line_start = FALSE)$tok |> unlist(), SPACE))
    if (!nzchar(str_trim(x))) return(SPACE)
    v = str_extract(coalesce(xml2::xml_attr(n, "mathvariant"), ""), "bold|double-struck|script|fraktur")
    x = canon(x)
    if (tag == "mi" && nchar(x) > 1) x = c(SPACE, x, SPACE)
    return(if (is.na(v)) x else paste0(v, ":", x))
  }
  if (tag == "mtable") return(ml_table(n, fenced))
  k = ml_kids(n)
  sup = function(x) if (identical(x, "'")) "'" else c("^{", x, "}")
  switch(tag,
    msub = , munder = c(k[[1]], "_{", k[[2]], "}"),
    msup = c(k[[1]], sup(k[[2]])),
    mover = if (identical(xml2::xml_attr(n, "accent"), "true")) c("accent(", k[[1]], ",", k[[2]], ")") else c(k[[1]], sup(k[[2]])),
    msubsup = , munderover = c(k[[1]], "_{", k[[2]], "}", sup(k[[3]])),
    mfrac = c(if (identical(xml2::xml_attr(n, "linethickness"), "0px")) "binom(" else "frac(", k[[1]], ")(", k[[2]], ")"),
    msqrt = c("sqrt(", unlist(k), ")"),
    mroot = c("root(", k[[1]], ")(", k[[2]], ")"),
    as.character(unlist(k)))
}
# Letters side by side make one word (F P is FP); the spacing marks then go, the breaks stay.
join_letters <- function(tok) {
  one = str_detect(tok, "^\\p{Latin}$")
  g = cumsum(!(one & lag(one, default = FALSE)))
  t = unname(map_chr(split(tok, g), paste, collapse = ""))
  t[t != SPACE]
}
math_tokens <- function(tex, html) {
  if (is.na(html)) return(paste0("raw:", latex_norm(tex)))
  join_letters(ml_tokens(xml2::xml_find_first(xml2::read_xml(html), "//*[local-name()='semantics']")))
}

# ---- prose ----------------------------------------------------------------------------------------------------

# One row per piece of text: start, end, and tok, a list of the tokens it gives (none for a markdown sign).
#   line_start: whether x begins a line, where a - is a bullet and not a minus.
prose_tokens <- function(x, line_start = TRUE) {
  at = str_locate_all(x, PROSE_TOKEN_RX)[[1]]
  s = str_sub(x, at[, 1], at[, 2])
  first = map_lgl(at[, 1], function(i) str_detect(str_sub(x, max(1L, i - 60L), i - 1L), if (line_start || str_detect(str_sub(x, 1L, i - 1L), "\n")) "(^|\n)[ \t]*$" else "\n[ \t]*$"))
  tok = pmap(list(s, first), function(s, first) {
    if (str_detect(s, "^[*#`|\\\\\u00ad]$|^\\\\?\\[email|@") && s != "@") return(character())
    if (str_detect(s, paste0("^(?:", UNSEEN_RX, ")$"))) return(character())
    if (str_detect(s, "^\\.[. \t]+$")) return("...")
    if (first && s %in% c("-", "+", "\u2022", "\u2013", "\u25aa", "\u25e6")) return(character())
    if (str_detect(s, SUPS)) return(c("^{", stringi::stri_trans_nfkc(s), "}"))
    if (str_detect(s, "^<(sup|sub)>$")) return(if (s == "<sup>") "^{" else "_{")
    if (str_detect(s, "^</(sup|sub)>$")) return("}")
    if (str_detect(s, "^</?[A-Za-z]")) return(character())
    canon(if (s == R_DOLLAR) "$" else s)
  })
  tibble(start = at[, 1], end = at[, 2], tok)
}

# ---- a page ---------------------------------------------------------------------------------------------------

# Lines of R outside a code block keep their $ out of the maths. Maths that is only a number is a number.
is_r <- function(l) str_detect(l, "[\\w.\\])]\\$[A-Za-z.]") && !inherits(try(parse(text = l), silent = TRUE), "try-error")
tidy_dollars <- function(md) {
  l = str_split_1(md, "\n")
  r = map_lgl(l, is_r)
  l[r] = str_replace_all(l[r], fixed("$"), R_DOLLAR)
  paste(l, collapse = "\n") |> str_replace_all(fixed("\\$"), R_DOLLAR) |>
    str_replace_all("(?<![\\w$])\\$\\s*([-+]?(?:\\d[\\d,]*)?\\.?\\d+(?:\\\\?%)?)\\s*\\$(?![\\d$])", "\\1")
}
tidy_tex <- function(x) x |> str_replace_all("(?<=\\d)\\{,\\}(?=\\d{3})", "") |> str_replace_all("(?<![\\d,.])(\\d{1,3}),(\\d{3})(?![\\d,])", "\\1\\2") |>
  str_replace_all("(?<![\\d.])\\.(?=\\d)", "0.")

# One row per segment: kind (prose, code, math), text, tex, html, tok (a list), and of a formula parts.
segments <- function(md) {
  md = tidy_dollars(md)
  if (!nzchar(str_trim(md))) return(tibble(kind = character(), text = character(), tex = character(), html = character(), tok = list()))
  at = str_locate_all(md, SEGMENT_RX)[[1]]
  hit = str_sub(md, at[, 1], at[, 2])
  gap = str_sub(md, c(1L, at[, 2] + 1L), c(at[, 1] - 1L, nchar(md)))
  text = c(rbind(gap, c(hit, "")))
  tibble(text) |> mutate(kind = rep(c("prose", "hit"), length(gap)), line_start = row_number() == 1) |> filter(nzchar(text)) |>
    mutate(kind = case_when(kind == "prose" ~ "prose", str_starts(text, "`") ~ "code", TRUE ~ "math"),
           display = str_starts(text, fixed("$$")),
           tex = if_else(kind == "math", tidy_tex(str_remove_all(text, "^\\$\\$?|\\$\\$?$")), NA_character_),
           html = pmap_chr(list(kind, tex, display), function(kind, tex, display) if (kind == "math") kx(tex, display) else NA_character_),
           tok = pmap(list(kind, text, tex, html, line_start), function(kind, text, tex, html, line_start)
             if (kind == "math") math_tokens(tex, html) else as.character(unlist(prose_tokens(text, line_start)$tok))))
}
glue_tokens <- function(tok) paste0("\u0001", tok[tok != BREAK], "\u0002", collapse = "")
stream_of <- function(seg) glue_tokens(as.character(unlist(seg$tok)))
# The parts of a formula to look for: cut at its breaks, end punctuation off.
parts_of <- function(tok) {
  p = split(tok, cumsum(tok == BREAK)) |> map(function(p) p[p != BREAK]) |>
    map(function(p) p[seq_len(max(0L, which(!p %in% c(".", ",", ";"))))])
  unique(map_chr(keep(p, function(p) length(p) > 0), glue_tokens))
}
# The formulas of a, and whether each differs: a part of it appears less often in what b renders to than
#   in a. When copies of a formula are too many, the last ones are the ones that differ.
formulas_against <- function(a, b) {
  sa = stream_of(a); sb = stream_of(b)
  f = a |> mutate(segment = row_number()) |> filter(kind == "math") |> mutate(parts = map(tok, parts_of)) |> filter(lengths(parts) > 0)
  if (!nrow(f)) return(tibble(segment = integer(), html = character(), differs = logical()))
  f |> mutate(short = map_int(parts, function(p) max(pmax(0L, str_count(sa, fixed(p)) - str_count(sb, fixed(p)))))) |>
    mutate(differs = row_number() > n() - short, .by = parts) |> select(segment, tex, html, differs)
}
numbers_in <- function(tok) str_subset(as.character(tok), "^(?:\\d+\\.?\\d*|\\d*\\.\\d+)$")

# ---- the slide or page number a page ends with ----------------------------------------------------------------

# Dropped when it stands alone on the last line; when it is n / m, or the number of this page (p - 1 to
#   p + 1), or runs on from the numbers of the pages beside it (ks), also when it stands alone on one of
#   the last four lines (above a footer) or at either end of the last line.
drop_page_number <- function(x, page, ks = integer()) {
  l = str_split_1(str_trim(x), "\n")
  bare = str_squish(str_remove_all(l, "[*|_`$]"))
  full = which(nzchar(bare))
  if (!length(full)) return("")
  known = function(k) !is.na(k) & (abs(k - page) <= 1 | k %in% ks)
  of_m = str_detect(bare, "^\\d{1,4} ?/ ?\\d{1,4}$")
  k = as.integer(str_match(bare, "^(?:[Pp]age )?[-\u2013]? ?(\\d{1,4}) ?[-\u2013]?$")[, 2])
  gone = seq_along(l) %in% tail(full, 4) & (of_m | known(k)) | seq_along(l) == max(full) & !is.na(k)
  l = l[!gone]; bare = bare[!gone]
  i = suppressWarnings(max(which(nzchar(bare))))
  if (!is.finite(i)) return("")
  at_end = as.integer(str_match(bare[i], "[\\p{L}\\d)] (\\d{1,4})$")[, 2])
  l[i] = str_remove(l[i], "(?:^|(?<=[\\s|*]))\\d{1,4}\\s*/\\s*\\d{1,4}[*|_`\\s]*$") |> str_remove("^\\d{1,4}\\s*/\\s*\\d{1,4}(?=\\s)")
  if (known(at_end)) l[i] = str_remove(l[i], "\\d{1,4}[*|_`\\s]*$")
  str_trim(paste(l, collapse = "\n"))
}
# Numbers a slide counter would show on this page, from the last lines of the pages beside it.
counter_here <- function(layer, page) {
  ends = function(p) if (p < 1 || p > length(layer)) integer() else
    as.integer(str_match(tail(str_split_1(str_trim(layer[p]), "\n"), 2), "(\\d{1,4})\\s*$")[, 2])
  intersect(ends(page - 1L) + 1L, ends(page + 1L) - 1L) |> discard(is.na)
}

# The text layer of a whole PDF, kept in verify/layer/: the textbook has 787 pages.
layer_of <- function(path) {
  f = file.path("verify/layer", paste0(tools::file_path_sans_ext(basename(path)), "_", file.size(path), ".rds"))
  if (file.exists(f)) return(readRDS(f))
  dir.create(dirname(f), showWarnings = FALSE)
  x = pdftools::pdf_text(path)
  saveRDS(x, f)
  x
}
# The two readings and the text layer of a sampled page, ready to compare.
readings <- function(key, path, page, markdown) {
  layer = layer_of(path)
  ks = counter_here(layer, page)
  f = file.path("verify/qwen", paste0(key, ".md"))
  cut = function(x) drop_page_number(x, page, ks)
  list(e = store_pages(markdown) |> filter(page == !!page) |> pull(text) |> str_remove(FIGURE_RX) |> cut(),
       q = if (file.exists(f)) cut(read_utf8(f)) else "", t = cut(layer[page]))
}

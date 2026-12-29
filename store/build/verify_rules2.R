# Step 1 of the 2026-12-28 brief: the three changes to the scorer. No model.
#   1. Page furniture (running headers, footers, slide and page numbers at the top or bottom of a page)
#      is taken out of every reading and of the text layer before they are compared.
#   2. Three or more typed dots in a formula and \ldots are the same.
#   3. Tables laid out differently are compared as sets of cell values; "layout differs" is reported apart.
# Function definitions and constants only. Source it AFTER verify_text.R and verify_render.R: it replaces
#   two of their functions on purpose, kx (the same result, kept so that a formula is rendered once) and
#   math_tokens (rule 2). Those two files are not changed. options(verify.dots = FALSE) gives the old rule.
#
# What counts as furniture is worked out from the text layer of the whole PDF, never from a reading:
#   a. a line among the first 3 or last 4 of a page that stands, digits aside, at the same end of at
#      least half of the document's pages (a course footer, a slide counter);
#   b. a line that carries the running page number at its start or end: the pages beside it carry the
#      numbers before and after at the same end, and half the document's pages carry such a number at
#      that end (so the 1, 2, 3 of slide titles "Example - 1", "Example - 2" are not page numbers). On a
#      portrait page the whole first line goes (a running header); elsewhere only the number goes, and
#      only from the one line that carries it;
#   c. a line of three words or more among the last 4 that stands on 5 pages or more, spread through the
#      document (the footer of a chapter's first page).
#   Furniture is taken only from the edge inwards: a line goes only if every line outside it went too.
#   A line of a reading is furniture when its words are the furniture's; of four words or more, three
#   in four are enough, so that a footer a reader misread or labelled ("Footer: ...") still goes.
#   A scanned page has no text layer and so no furniture; the old rule for a bare page number still runs.

TOP_N <- 3L
BOTTOM_N <- 4L
HEADER_WORDS <- 12L       # a running header is no longer than this
EDGE_LINES <- 6L          # lines of a reading looked at from each end
NEAR <- 0.75              # share of the words of a line of four words or more that must be furniture

# ---- rule 2: dots ---------------------------------------------------------------------------------------------

kx_v1 <- kx
KX_CACHE <- new.env()
kx <- function(expr, display = FALSE) {
  k = rlang::hash(list(expr, display))
  if (is.null(KX_CACHE[[k]])) KX_CACHE[[k]] = kx_v1(expr, display)
  KX_CACHE[[k]]
}
# A run of three or more full stops (or centred dots), with or without spaces between, is one "...".
#   KaTeX puts dots typed after a digit into the number ("1...n" gives the number "1..."): they are cut off first.
join_dots <- function(tok) {
  tok = as.character(unlist(map(tok, function(t) if (t != "..." && str_detect(t, "\\.{3,}")) discard(str_split_1(str_replace_all(t, "\\.{3,}", "\u0001...\u0001"), "\u0001"), function(x) x == "") else t)))
  i = which(tok != SPACE)
  if (!length(i)) return(tok)
  r = rle(tok[i] %in% c(".", "\u00b7"))
  g = rep(seq_along(r$lengths), r$lengths)
  run = rep(r$values & r$lengths >= 3, r$lengths)
  first = run & !duplicated(g)
  tok[i[first]] = "..."
  gone = i[run & !first]
  if (length(gone)) tok[-gone] else tok
}
math_tokens <- function(tex, html) {
  if (is.na(html)) return(paste0("raw:", latex_norm(tex)))
  t = ml_tokens(xml2::xml_find_first(xml2::read_xml(html), "//*[local-name()='semantics']"))
  join_letters(if (isTRUE(getOption("verify.dots", TRUE))) join_dots(t) else t)
}

# ---- rule 1: furniture ----------------------------------------------------------------------------------------

page_lines <- function(x) { l = str_squish(str_split_1(x, "\n")); l[nzchar(l)] }
# Words and numbers of a line, lower case, without markdown signs, tags and LaTeX commands.
ftok <- function(x) x |> stringi::stri_trans_nfkc() |> str_replace_all("!?\\[([^\\]]*)\\]\\([^)]*\\)", "\\1") |> str_to_lower() |> str_remove_all("</?[a-z][^>\n]*>") |> str_remove_all("\\\\[a-z]+") |>
  str_extract_all("[\\p{L}\\p{N}]+") |> pluck(1)
has_run <- function(t, f) str_detect(paste0(" ", paste(f, collapse = " "), " "), fixed(paste0(" ", paste(t, collapse = " "), " ")))

# The furniture of every page of one PDF. layer: its text, a string a page. landscape: TRUE or FALSE a page.
#   Gives a list a page: top and bottom (each a list of token vectors, one a furniture line), rows (the
#   lines of the layer that are furniture: i, whole, k), ks (the running numbers found) and k_top and
#   k_bottom (the same, by the end of the page they stand at).
furniture_of <- function(layer, landscape) {
  layer = unname(layer)
  n_pages = length(layer)
  none = list(top = list(), bottom = list(), rows = tibble(i = integer(), whole = logical(), k = integer()), ks = integer(), k_top = integer(), k_bottom = integer())
  z = map2(layer, seq_along(layer), function(x, p) {
    l = page_lines(x); n = length(l)
    if (!n) return(NULL)
    bind_rows(tibble(zone = "top", i = seq_len(min(TOP_N, n)), edge = i), tibble(zone = "bottom", i = seq(max(1L, n - BOTTOM_N + 1L), n), edge = n - i + 1L)) |>
      mutate(page = p, line = l[i])
  }) |> list_rbind()
  if (is.null(z) || !nrow(z)) return(rep(list(none), n_pages))
  # A number at the start or end of a line ("50 / 68" is 50). Not the digits after a decimal point (0.24),
  #   but the page number set against a full stop is one ("limits.11").
  z = z |> mutate(masked = str_to_lower(str_replace_all(line, "\\d+", "#")), n_tok = map_int(line, function(x) length(ftok(x))),
                  bare = str_detect(line, "^\\d{1,4}( ?/ ?\\d{1,4})?$"),
                  k_start = as.integer(str_match(line, "^(\\d{1,4})(?: ?/ ?\\d{1,4})?(?![\\d.,/])")[, 2]),
                  k_end = as.integer(coalesce(str_match(line, "(?<![\\d,])(?<!\\d\\.)(\\d{1,4}) ?/ ?\\d{1,4}$")[, 2], str_match(line, "(?<![\\d,])(?<!\\d\\.)(\\d{1,4})$")[, 2])))
  # a: at the same end of half the pages. c: on 5 pages or more, spread out.
  seen = z |> distinct(zone, masked, page) |> arrange(page) |>
    summarise(pages = n(), gap = if (n() > 1) median(diff(page)) else 0, .by = c(zone, masked))
  # b: the running number. Of several numbers that run on from the pages beside, the one whose distance
  #   from the PDF's own page count is shared by most pages of the document is the page number.
  nums = z |> select(page, zone, k_start, k_end) |> pivot_longer(c(k_start, k_end), values_to = "k") |> filter(!is.na(k)) |> distinct(page, zone, k)
  best = nums |> cross_join(tibble(d = c(-2L, -1L, 1L, 2L))) |> mutate(page2 = page + d, k2 = k + d, there = page2 >= 1L & page2 <= n_pages) |>
    left_join(transmute(nums, page2 = page, zone, k2 = k, hit = TRUE), by = c("zone", "page2", "k2")) |>
    summarise(running = sum(there) > 0 & sum(coalesce(hit, FALSE)) >= min(2L, sum(there)), .by = c(page, zone, k)) |> filter(running) |>
    mutate(off = k - page) |> add_count(zone, off, name = "off_n") |> slice_max(off_n, n = 1, with_ties = FALSE, by = c(page, zone))
  # Only at an end where half the pages that have text carry a running number.
  numbered = best |> summarise(share = n() / n_distinct(z$page), .by = zone) |> filter(share >= 0.5) |> pull(zone)
  best = best |> filter(zone %in% numbered) |> select(page, zone, k_run = k)
  z = z |> left_join(seen, by = c("zone", "masked")) |> left_join(best, by = c("page", "zone")) |> arrange(page, zone, edge) |>
    # The number belongs to one line: of those that carry it, the one nearest the edge.
    mutate(carries = !is.na(k_run) & (coalesce(k_end == k_run, FALSE) | coalesce(k_start == k_run, FALSE)),
           k = if_else(carries & cumsum(carries) == 1L, k_run, NA_integer_), .by = c(page, zone)) |>
    mutate(half = n_tok > 0 & pages >= max(3, ceiling(n_pages / 2)),
           spread = zone == "bottom" & n_tok >= 3 & pages >= 5 & gap > 3,
           header = zone == "top" & edge == 1L & !is.na(k) & !landscape[page] & n_tok <= HEADER_WORDS,
           whole = half | spread | header, number = !is.na(k) & !whole) |>
    mutate(open = lag(cumall(whole | bare), default = TRUE), take = open & (whole | number), .by = c(page, zone))
  map(seq_len(n_pages), function(p) {
    f = filter(z, page == p, take)
    if (!nrow(f)) return(none)
    tok = function(d) pmap(list(d$line, d$whole, d$k), function(line, whole, k) if (whole) ftok(line) else as.character(k))
    # A line of a short page is in both ends: if either takes it whole, it goes whole.
    list(top = tok(filter(f, zone == "top")), bottom = tok(filter(f, zone == "bottom")),
         rows = f |> arrange(desc(whole)) |> distinct(i, .keep_all = TRUE) |> select(i, whole, k), ks = unique(f$k[!is.na(f$k)]),
         k_top = unique(f$k[!is.na(f$k) & f$zone == "top"]), k_bottom = unique(f$k[!is.na(f$k) & f$zone == "bottom"]))
  })
}

# One end of a reading: lines go from the edge inwards while they are made of the furniture's words.
#   A line of one or two words must stand in a furniture line as it is.
strip_end <- function(l, f, from_end) {
  if (!length(f) || !length(l)) return(integer())
  tk = map(l, function(x) if (str_detect(x, "^\\s*```")) character() else ftok(x))
  idx = which(lengths(tk) > 0)
  idx = head(if (from_end) rev(idx) else idx, EDGE_LINES)
  st = reduce(idx, function(st, i) {
    t = tk[[i]]
    n_in = length(t) - length(left_over(t, st$pool))
    fits = st$go && (length(t) >= 4 && n_in / length(t) >= NEAR || n_in == length(t) && (length(t) >= 3 || any(map_lgl(f, has_run, t = t))))
    if (!fits) return(list(go = FALSE, pool = st$pool, gone = st$gone))
    list(go = TRUE, pool = left_over(st$pool, t), gone = c(st$gone, i))
  }, .init = list(go = TRUE, pool = as.character(unlist(f)), gone = integer()))
  st$gone
}
# The running number of a page where a reader put it apart from the rest of the furniture: alone on one of
#   the first 3 lines with words (or the last 4), or at the end of such a line after a bar or dash
#   ("NORC | 24"), or at the start or end of the outermost such line when that line is short.
#   A number inside the page is never touched. l: lines.
#   Gives the lines, a bare number's line emptied, and which lines were touched.
strip_number <- function(l, k, from_end) {
  if (!length(k) || !length(l)) return(list(l = l, hit = integer()))
  full = which(lengths(map(l, ftok)) > 0 & !str_detect(l, "^\\s*```"))
  at = if (from_end) tail(full, BOTTOM_N) else head(full, TOP_N)
  ks = paste0("(?:", paste(k, collapse = "|"), ")")
  bare = at[str_detect(l[at], paste0("^[\\s*_`#>-]*", ks, "[\\s*_`]*$"))]
  outer = setdiff(if (from_end) tail(full, 1) else head(full, 1), bare)
  outer = outer[lengths(map(l[outer], ftok)) <= HEADER_WORDS]
  at_end = paste0("[\\s|]*(?<=[\\s|*_])", ks, "[\\s*|_`]*$")
  at_start = paste0("^([\\s*_`#>-]*)", ks, "(?=[\\s|*_])[\\s|]*")
  edge = outer[str_detect(l[outer], at_end) | str_detect(l[outer], at_start)]
  after_bar = paste0("\\s*[|\u2014\u2013-]\\s*", ks, "[\\s*|_`]*$")
  barred = setdiff(at[str_detect(l[at], after_bar)], c(bare, edge))
  l[bare] = ""
  l[edge] = str_replace(str_remove(l[edge], at_end), at_start, "\\1")
  l[barred] = str_remove(l[barred], after_bar)
  list(l = l, hit = c(bare, edge, barred))
}
# A reading without its furniture. f: the page's entry from furniture_of. ks: the page's running numbers,
#   for the old rule (drop_page_number), which runs first, on the reading as it was. Gives text and gone
#   (the lines taken, and the lines a running number was taken from, as they were).
strip_furniture <- function(x, f, page, ks = integer()) {
  ks = union(ks, f$ks)
  l0 = str_split_1(drop_page_number(x, page, ks), "\n")
  top = strip_end(l0, f$top, FALSE)
  bottom = setdiff(strip_end(l0, f$bottom, TRUE), top)
  gone = c(top, bottom)
  l = if (length(gone)) l0[-gone] else l0
  nt = strip_number(l, f$k_top, FALSE)
  nb = strip_number(nt$l, f$k_bottom, TRUE)
  list(text = str_trim(paste(nb$l, collapse = "\n")),
       gone = tibble(zone = c(rep(c("top", "bottom"), c(length(top), length(bottom))), rep(c("top number", "bottom number"), c(length(nt$hit), length(nb$hit)))),
                     line = c(l0[gone], l[nt$hit], nt$l[nb$hit])))
}
# The text layer of a page without its furniture: whole lines go, or only the running number of a line.
#   The old rule then runs only if no footer was taken: under a footer that went, a bare number that is
#   now the last line is content.
strip_layer <- function(x, f, page, ks = integer()) {
  ks = union(ks, f$ks)
  l = page_lines(x)
  r = f$rows
  part = r$i[!r$whole]
  l[part] = map2_chr(l[part], r$k[!r$whole], function(line, k)
    str_trim(str_remove(str_remove(line, paste0("(?<![\\d,])(?<!\\d\\.)", k, "( ?/ ?\\d{1,4})?$")), paste0("^", k, "(?: ?/ ?\\d{1,4})?(?![\\d.,/])"))))
  gone = r$i[r$whole]
  footer = any(gone > length(l) - BOTTOM_N)
  text = paste(if (length(gone)) l[-gone] else l, collapse = "\n")
  list(text = if (footer) str_trim(text) else drop_page_number(text, page, ks), gone = tibble(zone = "layer", line = page_lines(x)[r$i]))
}

# ---- rule 3: tables as sets of cells --------------------------------------------------------------------------

# a, b: the cells of two readings (cells_of). empty: what an empty cell is after cleaning (the scorer's
#   cell_text("") is not "").
#   same_shape: the same number of tables, and of rows and columns in each. Then cells are compared by
#   place, as before, so two values that changed places still count.
#   Otherwise the layout differs, and the values are compared as a set, pooled over the page, empty cells
#   left out: cells_a_only and cells_b_only are the values one reading has more often than the other.
#   A table on one side only is a layout difference with nothing to compare.
#   table_differs: a cell by place (same shape) or a value of the set (other shape) differs.
cell_sets <- function(a, b, empty = "") {
  nt = c(n_distinct(a$table), n_distinct(b$table))
  both = all(nt > 0)
  va = a$cell[a$cell != empty]; vb = b$cell[b$cell != empty]
  only = if (both) c(length(left_over(va, vb)), length(left_over(vb, va))) else c(0L, 0L)
  shape = function(x) if (!nrow(x)) NULL else x |> summarise(rows = n_distinct(row), cols = max(col), .by = table) |> arrange(table)
  same_shape = nt[1] == nt[2] && identical(shape(a), shape(b))
  j = if (nt[1] == nt[2]) full_join(a, b, by = c("table", "row", "col"), suffix = c("_a", "_b"))
  same_place = !is.null(j) && all(coalesce(j$cell_a, empty) == coalesce(j$cell_b, empty))
  tibble(cell_values_a = length(va), cell_values_b = length(vb), cells_a_only = only[1], cells_b_only = only[2], same_shape,
         layout_differs = any(nt > 0) && !same_shape, table_one_side = any(nt > 0) && !both,
         table_differs = if (same_shape) !same_place else sum(only) > 0L)
}

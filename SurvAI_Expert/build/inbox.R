# Adds files to the library, at home or at work: every file in inbox/ (.pdf, .R, .qmd, .Rmd, .md) is
#   converted to markdown in data/markdown/, cut into passages, formulas and code, labelled by the
#   profile's worker model, merged into data/catalog/ (manifest included), and the store is rebuilt
#   (build/store.R). Calls go through R/pipeline.R, one at a time; nothing else is called.
# Run from SurvAI_Expert/:  Rscript --no-init-file build/inbox.R
#   SURVAI_PROFILE names the profile (work when unset) and its key_env the key's variable.
# File names: a course number (SURV625) in the name makes it course material of that course, and a
#   word such as lecture, assignment, slides or notes its type; otherwise it is an added reading. A
#   name starting with private_ keeps it on the private side: committed in the SURVAI_PRIVATE_REPO clone, never here.
# PDFs: each page is rendered to an image (pdftools) and converted by the worker, one call a page,
#   cached in data/build/pages/ so a rerun pays nothing twice. Without pdftools, PDFs are left in the
#   inbox with a message. A finished file moves to inbox/done/.

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb) })
source("build/store.R")   # store_main(), store_setting() and the store's own reading helpers
invisible(list2env(list(MODEL_PROFILES = store_setting("MODEL_PROFILES"), RERANK = FALSE, PIPELINE_DIR = "www/pipeline",
              VOCAB_CSV = "data/catalog/vocabulary.csv", EMBED_PER_MINUTE = store_setting("EMBED_PER_MINUTE"),
              MODEL_PROFILE = local({ p = tolower(trimws(Sys.getenv("SURVAI_PROFILE"))); if (nzchar(p)) p else "work" })), globalenv()))
walk(c("R/pipeline.R", "R/render.R"), sys.source, envir = globalenv())

INBOX_DIR <- "inbox"
INBOX_DONE <- file.path(INBOX_DIR, "done")
INBOX_EXT <- c("pdf", "r", "qmd", "rmd", "md")
DOC_TYPES <- c("lecture", "assignment", "lab", "notes", "reading", "slides", "book")
OUT_DIR <- "data/markdown"
MANIFEST_CSV <- file.path(CAT_DIR, "manifest.csv")
PAGE_DIR <- "data/build/pages"
DPI <- 150
MIN_CHARS <- 800              # passages: at least this long before a heading closes one
MAX_CHARS <- 2000             # and never longer than this
TINY_CHARS <- 200             # a shorter group joins the next
SLIDE_MERGE_CHARS <- 1800     # slides with the same title are joined up to this
FURNITURE_SHARE <- 0.30       # a line on this share of a PDF's pages is a header or footer
FURNITURE_MIN_PAGES <- 4L
PER_CALL <- c(passage = 10L, formula = 8L, code = 10L)   # items labelled per worker call
TEXT_CHARS <- 3000L           # of each item's text sent for labelling
LIMITS <- list(tse = c(0, 2), stage = c(0, 2), design = c(0, 2), kind = c(1, 3), topic = c(1, 3))
CONVERT_PROMPT <- paste(
  "Convert this page image to markdown. Write all mathematics in LaTeX: inline as $...$, and each displayed",
  "equation as $$...$$ on its own lines. Copy any R code exactly into fenced ```r blocks, character for character,",
  "including every ~ (tilde); do not correct or complete it. Keep headings, bullet points and tables (as markdown",
  "tables). Add nothing that is not on the page: no summary, no commentary, no description of pictures. Output only the markdown.")
EMAIL_RX <- "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}"
USER_DIR_RX <- "(?i)(?<![A-Za-z0-9])[A-Z]:(?:/|\\\\{1,2})Users(?:/|\\\\{1,2})[^/\\\\\\s\"'`]+(?:/|\\\\{1,2})"
INLINE_RX <- "(?<![\\\\$\\w])\\$(?!\\$|\\s)([^$\\n]+?)(?<!\\s)\\$(?!\\d)"
DISPLAY_RX <- "(?s)\\$\\$(.+?)\\$\\$"

.calls <- new.env()
.calls$n <- 0L
.calls$usd <- 0

# ---- 1. the files ---------------------------------------------------------------------------------------------

# One row per file in the inbox, with what its name says.
inbox_files <- function() {
  f = list.files(INBOX_DIR)
  f = f[!dir.exists(file.path(INBOX_DIR, f))]
  if (!length(f)) return(tibble())
  name = str_remove(sub("[.][^.]+$", "", f), paste0("^", PRIVATE_PREFIX))
  course = str_match(toupper(name), "SURV[ _-]?(\\d{3})")[, 2]
  course = if_else(is.na(course), "", paste0("SURV", course))
  type = map_chr(str_split(tolower(name), "[^a-z]+"), function(t) detect(t, function(x) x %in% DOC_TYPES) %||% "reading")
  source = if_else(nzchar(course), "jpsm", "added")
  prefix = if_else(nzchar(course), course, source)
  stem = str_remove(str_remove_all(str_replace_all(name, "[^A-Za-z0-9._-]+", "_"), "^[._]+|[._]+$"), paste0("^", prefix, "_", type, "_"))
  private = str_starts(f, fixed(PRIVATE_PREFIX))
  tibble(path = file.path(INBOX_DIR, f), rel = f, ext = tolower(tools::file_ext(f)), source, course, doc_type = type, private,
         id = paste0(source, "/", if_else(nzchar(course), paste0(course, "/"), ""), stem),
         out = file.path(OUT_DIR, paste0(if_else(private, PRIVATE_PREFIX, ""), prefix, "_", type, "_", stem, ".md")),
         sha256 = map_chr(path, function(p) digest::digest(file = p, algo = "sha256")))
}

# ---- 2. markdown --------------------------------------------------------------------------------------------

# A model call with a page image: the reply text, with usage counted.
convert_page <- function(png, m, key) {
  chat = model_chat(m, "convert", CONVERT_PROMPT, key)
  t0 = Sys.time()
  txt = tryCatch(chat$chat("Convert this page.", ellmer::content_image_file(png, resize = "none")),
                 error = function(e) stop(call_error(e, key), call. = FALSE))
  u = chat_usage(chat, m, t0)
  .calls$n = .calls$n + 1L
  .calls$usd = .calls$usd + coalesce(u$usd, 0)
  m2 = str_match(str_trim(txt), "(?s)^```(?:markdown|md)[ \t]*\n(.*)\n```$")
  if (is.na(m2[1, 1])) str_trim(txt) else str_trim(m2[1, 2])
}

# A PDF's pages, each from the cache or converted now. A slide number ending a page ("48 / 71") is dropped.
pdf_body <- function(d, m, key) {
  n = pdftools::pdf_info(d$path)$pages
  dir.create(file.path(PAGE_DIR, d$sha256), recursive = TRUE, showWarnings = FALSE)
  pages = map_chr(seq_len(n), function(p) {
    f = file.path(PAGE_DIR, d$sha256, sprintf("p%04d.md", p))
    if (!file.exists(f)) {
      png = tempfile(fileext = ".png")
      on.exit(unlink(png), add = TRUE)
      pdftools::pdf_convert(d$path, format = "png", pages = p, filenames = png, dpi = DPI, verbose = FALSE)
      writeLines(enc2utf8(convert_page(png, m, key)), f, useBytes = TRUE)
      message(sprintf("  %s: page %d of %d converted", basename(d$path), p, n))
    }
    str_remove(paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n"), "\n\\s*\\d{1,4}\\s*/\\s*\\d{1,4}\\s*$")
  })
  list(body = paste0("<!-- page ", seq_len(n), " -->\n\n", pages, collapse = "\n\n"), pages = n,
       title = str_match(pages[1], "(?m)^#+\\s+(.+?)\\s*$")[, 2])
}

# An R script: a title from its name, then the code in fenced blocks, one per section between blank
#   lines; a section that does not parse on its own takes the next one.
r_body <- function(path, title) {
  l = readLines(path, warn = FALSE, encoding = "UTF-8")
  blank = !nzchar(str_trim(l))
  blocks = reduce(unname(split(l[!blank], cumsum(blank)[!blank])), function(acc, s) {
    n = length(acc)
    if (n && is.null(tryCatch(parse(text = acc[[n]], keep.source = FALSE), error = function(e) NULL))) { acc[[n]] = c(acc[[n]], "", s); acc }
    else c(acc, list(s))
  }, .init = list())
  paste(c(paste("#", title), "", unlist(map(blocks, function(b) c("```r", b, "```", "")))), collapse = "\n")
}

# .qmd and .Rmd: the YAML header dropped (its title kept), every chunk opener ```{r ...} made ```r.
qmd_body <- function(path) {
  l = readLines(path, warn = FALSE, encoding = "UTF-8")
  end = if (length(l) && trimws(l[1]) == "---") coalesce(which(trimws(l)[-1] %in% c("---", "..."))[1] + 1L, 0L) else 0L
  yaml = l[seq_len(end)]
  body = if (end) l[-seq_len(end)] else l
  m = str_match(body, "^(\\s*)(`{3,})\\s*\\{\\s*[=.]?([A-Za-z0-9_+-]+)[^}]*\\}\\s*$")
  list(body = paste(if_else(is.na(m[, 1]), body, paste0(m[, 2], m[, 3], tolower(m[, 4]))), collapse = "\n"),
       title = str_remove_all(str_match(yaml, "^title:\\s*(.+?)\\s*$")[, 2] |> discard(is.na) |> head(1) |> coalesce(""), "^[\"']|[\"']$"))
}

# A $ that is not maths (a dollar amount, df$var in prose) written as \$; code and maths that renders are kept.
escape_dollars <- function(md) {
  if (!str_detect(md, fixed("$"))) return(md)
  kept = new.env()
  kept$x = character()
  hide = function(m) { kept$x = c(kept$x, m); paste0("\u0001", length(kept$x) - length(m) + seq_along(m), "\u0002") }
  valid = function(m, display) {
    ok = !is.na(map_chr(str_sub(m, if (display) 3 else 2, if (display) -3 else -2), kx, display = display))
    m[ok] = hide(m[ok])
    m
  }
  esc = function(m) rep("\\$", length(m))
  t = str_replace_all(md, "(?s)```.*?```|`[^`\n]+`", hide)
  t = str_replace_all(t, DISPLAY_RX, function(m) valid(m, TRUE))
  t = str_replace_all(t, INLINE_RX, function(m) valid(m, FALSE))
  t = str_replace_all(t, "(?<!\\\\)\\$(?= ?\\d)", esc)
  if (str_count(t, "(?<!\\\\)\\$") %% 2) t = str_replace_all(t, "(?<!\\\\)\\$", esc)
  str_replace_all(t, "\u0001(\\d+)\u0002", function(m) kept$x[as.integer(str_sub(m, 2, -2))])
}

yaml_value <- function(v) if (is.numeric(v)) (if (is.na(v)) "" else format(v, scientific = FALSE)) else
  paste0("\"", str_replace_all(str_replace_all(coalesce(v, ""), fixed("\\"), "\\\\"), fixed("\""), "\\\""), "\"")

# Writes one file's markdown (emails and Windows user folders redacted) and returns its manifest row.
write_markdown <- function(d, m, key) {
  plain = str_replace_all(str_remove(sub("[.][^.]+$", "", d$rel), paste0("^", PRIVATE_PREFIX)), "_+", " ")
  x = switch(d$ext, pdf = pdf_body(d, m, key), r = list(body = r_body(d$path, plain)), md = list(body = paste(readLines(d$path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")),
             qmd_body(d$path))
  title = coalesce(na_if(x$title %||% "", ""), str_match(x$body, "(?m)^#\\s+(.+?)\\s*$")[, 2], plain)
  body = escape_dollars(x$body) |> str_replace_all(EMAIL_RX, "[email]") |> str_replace_all(USER_DIR_RX, "~/")
  f = list(id = d$id, source = d$source, course = d$course, course_title = "", doc_type = d$doc_type, title = title, original = d$rel,
           pages = x$pages %||% NA_integer_, sha256 = d$sha256, converted_by = if (d$ext == "pdf") m$id else "build/inbox.R (no model)",
           converted_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S"))
  writeLines(enc2utf8(c("---", paste0(names(f), ": ", map_chr(f, yaml_value)), "---", "", body)), d$out, useBytes = TRUE)
  tibble(id = d$id, source = d$source, course = d$course, doc_type = d$doc_type, pages = as.character(x$pages %||% ""),
         characters = as.character(nchar(body)), equations = as.character(str_count(body, fixed("$$")) %/% 2),
         code_blocks = as.character(str_count(body, "(?m)^\\s*```") %/% 2), problems = "0", usd = "0", sha256 = d$sha256,
         original = d$rel, markdown = d$out)
}

# ---- 3. passages, formulas and code (no model) ------------------------------------------------------------------

# Per line: kind (code, display, marker, heading, table, para) and the unit it belongs to.
classify <- function(lines) {
  n = nrow(lines)
  txt = lines$text
  fence = str_detect(txt, FENCE_RX)
  code_open = accumulate(fence, function(open, f) if (f) !open else open, .init = FALSE)[seq_len(n)]
  in_code = fence | code_open
  marker = !in_code & str_detect(txt, "^<!-- page \\d+ -->$")
  disp_open = accumulate(if_else(in_code, 0L, str_count(txt, fixed("$$"))) %% 2L == 1L, function(open, odd) if (odd) !open else open, .init = FALSE)[seq_len(n)]
  in_disp = !in_code & (disp_open | str_detect(str_trim(txt), "^\\$\\$"))
  heading = !in_code & !in_disp & str_detect(txt, "^#{1,6}\\s+\\S")
  kind = case_when(in_code ~ "code", in_disp ~ "display", marker ~ "marker", heading ~ "heading",
                   str_detect(txt, "^\\s*\\|") ~ "table", str_trim(txt) == "" ~ "blank", .default = "para")
  block = case_when(kind == "code" ~ paste0("c", cumsum(fence & !code_open)), kind == "display" ~ paste0("d", cumsum(in_disp & !disp_open)),
                    kind %in% c("marker", "heading", "para") ~ paste0(kind, lines$n), kind == "blank" ~ "", .default = kind)
  lines |> mutate(page = if_else(marker, as.integer(str_match(txt, "^<!-- page (\\d+) -->$")[, 2]), NA_integer_), kind = kind,
                  unit = cumsum(block != lag(block, default = "") | block == ""), level = if_else(heading, str_length(str_extract(txt, "^#+")), NA_integer_)) |>
    fill(page, .direction = "down") |> filter(kind != "blank")
}

# Units with their facts; code units get their language, body and whether they are printed output.
make_units <- function(cl) {
  u = cl |> group_by(unit) |> summarise(kind = first(kind), line_from = min(n), line_to = max(n), page = first(page), level = first(level),
                                        text = paste(text, collapse = "\n"), .groups = "drop") |> arrange(line_from)
  lang = if_else(u$kind == "code", tolower(coalesce(str_match(u$text, "^\\s*(?:[-*+]\\s+|\\d+[.)]\\s+)?`{3,}\\s*\\{?\\s*([A-Za-z0-9_+.-]*)")[, 2], "")), NA_character_)
  body = map_chr(u$text, function(t) paste(str_subset(str_split_1(t, "\n"), FENCE_RX, negate = TRUE), collapse = "\n"))
  hashed = map_lgl(body, function(b) { l = str_subset(str_split_1(b, "\n"), "\\S"); length(l) > 0 && all(str_detect(l, "^\\s*(##|\\[\\d+\\])")) })
  u |> mutate(lang = lang, body = body, is_output = kind == "code" & (hashed | (lang %in% c("", "text", "output", "console") & lag(kind == "code" & lang %in% "r", default = FALSE))),
              heading = if_else(kind == "heading", str_squish(str_remove(str_remove(text, "^#+\\s*"), "\\s*\\{[^}]*\\}\\s*$")), NA_character_))
}

heading_paths <- function(u) {
  st = accumulate(seq_len(nrow(u)), function(s, i) {
    if (u$kind[i] != "heading") return(s)
    s[u$level[i]] = u$heading[i]
    if (u$level[i] < 6) s[(u$level[i] + 1):6] = ""
    s
  }, .init = rep("", 6))[-1]
  map_chr(st, function(s) paste(str_trunc(s[nzchar(s)], 80), collapse = " > "))
}

# Lines of a PDF on FURNITURE_SHARE of its pages (headers, footers): left out of passages.
find_furniture <- function(cl, doc_id, n_pages) {
  if (is.na(n_pages) || n_pages < FURNITURE_MIN_PAGES) return(tibble())
  cand = cl |> filter(kind %in% c("para", "table"), !is.na(page)) |>
    mutate(norm = str_squish(tolower(str_replace_all(str_remove_all(text, "[*_`]"), "\\d+", "#")))) |> filter(nzchar(norm), str_length(norm) <= 120)
  hot = cand |> group_by(norm) |> filter(n_distinct(page) / n_pages >= FURNITURE_SHARE) |> ungroup()
  if (!nrow(hot)) return(tibble())
  hot |> group_by(norm) |> summarise(text = first(str_squish(text)), pages_with = n_distinct(page), lines = paste(n, collapse = ";"), .groups = "drop") |>
    transmute(doc_id, kind = "furniture", text, norm, pages_with, pages_total = n_pages, share = round(pages_with / n_pages, 3), lines)
}

# An R chunk that only loads packages or sets knitr options: left out of passages.
is_setup_chunk <- function(code) {
  ex = tryCatch(parse(text = code, keep.source = FALSE), error = function(e) NULL)
  ok = function(e) is.call(e) && (paste(deparse(e[[1]]), collapse = "") %in% c("library", "require", "p_load", "pacman::p_load", "knitr::opts_chunk$set", "opts_chunk$set") ||
                                    (paste(deparse(e[[1]]), collapse = "") %in% c("suppressPackageStartupMessages", "suppressMessages", "invisible") && length(e) == 2 && ok(e[[2]])))
  length(ex) > 0 && all(map_lgl(as.list(ex), ok))
}

# Greedy grouping: a group closes at a hard break, at a heading once it has MIN_CHARS, or before an
#   item that would take it past MAX_CHARS; never right after a heading. Tiny groups join the next.
pack <- function(chars, hard, soft, after_heading) {
  g = map_int(accumulate(seq_along(chars), function(s, i) {
    new = s$cur > 0 && !after_heading[i] && (hard[i] || (soft[i] && s$cur >= MIN_CHARS) || s$cur + chars[i] > MAX_CHARS)
    if (new) list(g = s$g + 1L, cur = chars[i]) else list(g = s$g, cur = s$cur + chars[i])
  }, .init = list(g = 1L, cur = 0))[-1], "g")
  gc = tapply(chars, g, sum)
  ids = as.integer(names(gc))
  target = rev(accumulate(rev(seq_along(ids)), function(nxt, i)
    if (i < length(ids) && gc[i] < TINY_CHARS && gc[i] + gc[[as.character(nxt)]] <= MAX_CHARS) nxt else ids[i], .init = NA_integer_)[-1])
  target[match(g, ids)]
}

title_key <- function(t) str_squish(str_remove(tolower(coalesce(t, "")), "\\s*(\\(?\\s*(cont(inued|'d|d)?\\.?|\\d+)\\s*\\)?|[-:]\\s*\\d+|\\.\\.\\.)\\s*$"))

# Units grouped into passages; slides by page, joining slides that share a title.
make_passages <- function(u, slides) {
  u = u |> mutate(atom = accumulate(seq_len(n()), function(a, i) if (i > 1 && is_output[i] && kind[i - 1] == "code") a else i))
  a = u |> group_by(atom) |> summarise(line_from = min(line_from[chars > 0], Inf), line_to = max(line_to[chars > 0], -Inf),
                                       page_from = suppressWarnings(min(page[chars > 0], na.rm = TRUE)), page_to = suppressWarnings(max(page[chars > 0], na.rm = TRUE)),
                                       page = first(page), chars = sum(chars), kind = first(kind), level = first(level), heading = first(heading),
                                       path = first(path), .groups = "drop")
  a$group = if (slides) {
    pg = a |> group_by(page) |> summarise(chars = sum(chars), title = first(na.omit(heading)), .groups = "drop")
    pk = accumulate(seq_len(nrow(pg)), function(s, i) {
      same = i > 1 && nzchar(title_key(pg$title[i])) && title_key(pg$title[i]) == s$key
      if (same && s$cur + pg$chars[i] <= SLIDE_MERGE_CHARS) list(g = s$g, cur = s$cur + pg$chars[i], key = s$key)
      else list(g = s$g + (i > 1), cur = pg$chars[i], key = title_key(pg$title[i]))
    }, .init = list(g = 1L, cur = 0, key = ""))[-1]
    map_int(pk, "g")[match(a$page, pg$page)]
  } else pack(a$chars, hard = a$kind == "heading" & a$level %in% suppressWarnings(min(a$level, na.rm = TRUE)), soft = a$kind == "heading",
              after_heading = lag(a$kind == "heading" & a$chars > 0, default = FALSE))
  int = function(x) suppressWarnings(as.integer(if_else(is.finite(x), x, NA_real_)))
  a |> filter(chars > 0) |> group_by(group) |>
    summarise(heading_path = first(path), page_from = int(min(page_from)), page_to = int(max(page_to)),
              line_from = min(line_from), line_to = max(line_to), chars = sum(chars), .groups = "drop") |> select(-group)
}

EQN_RX <- "\\((\\d+(?:\\.\\d+)*[a-z]?)\\)"

# Displayed equations that render, with their equation number and a normalised form (the group key).
formulas_of <- function(u) {
  cand = u |> filter(kind %in% c("display", "para"), str_detect(text, fixed("$$")))
  if (!nrow(cand)) return(tibble())
  f = pmap(list(cand$text, cand$line_from, cand$line_to, cand$page), function(t, lf, lt, pg) {
    loc = str_locate_all(t, DISPLAY_RX)[[1]]
    if (nrow(loc)) tibble(latex = str_trim(str_sub(t, loc[, 1] + 2L, loc[, 2] - 2L)), line_from = lf, line_to = lt, page = pg)
  }) |> list_rbind()
  if (!nrow(f)) return(f)
  f |> mutate(eq_number = coalesce(str_match(latex, "\\\\tag\\*?\\{([^}]*)\\}")[, 2], str_match(latex, paste0("(?:\\\\q?quad)?\\s*", EQN_RX, "\\s*$"))[, 2]),
              latex_norm = latex |> str_remove_all("\\\\tag\\*?\\{[^}]*\\}") |> str_remove(paste0("(?:\\\\q?quad)?\\s*", EQN_RX, "\\s*$")) |>
                str_remove_all("\\\\(left|right)(?![A-Za-z])") |> str_remove_all("\\s+")) |>
    filter(!is.na(map_chr(latex, kx, display = TRUE))) |>
    mutate(group_id = substr(map_chr(latex_norm, digest::digest, algo = "md5", serialize = FALSE), 1, 10))
}

# Code blocks with their packages and functions (from the parse when the R parses).
code_of <- function(u) {
  cu = u |> filter(kind == "code")
  if (!nrow(cu)) return(tibble())
  nm = map2(cu$body, cu$lang %in% "r" & !cu$is_output, function(b, isr) {
    ex = if (isr) tryCatch(parse(text = b, keep.source = TRUE), error = function(e) NULL)
    if (is.null(ex)) return(list(parses = if (isr) FALSE else NA, packages = "", functions = ""))
    pd = utils::getParseData(ex)
    lib = str_match_all(b, "(?:library|require)\\(\\s*['\"]?([A-Za-z][A-Za-z0-9.]*)")[[1]][, 2]
    list(parses = TRUE, packages = paste(unique(c(pd$text[pd$token == "SYMBOL_PACKAGE"], lib)), collapse = ";"),
         functions = paste(unique(pd$text[pd$token == "SYMBOL_FUNCTION_CALL"]), collapse = ";"))
  })
  tibble(language = if_else(nzchar(cu$lang), cu$lang, "none"), line_from = cu$line_from, line_to = cu$line_to, page = cu$page,
         is_output = cu$is_output, parses = map_lgl(nm, "parses"), packages = map_chr(nm, "packages"), functions = map_chr(nm, "functions"), body = cu$body)
}

# One document's passages, formulas, code and left-out lines, each with its ids and passage.
catalog_doc <- function(d) {
  l = readLines(d$markdown, warn = FALSE, encoding = "UTF-8")
  cl = classify(tibble(n = seq_along(l), text = l) |> filter(n > which(l == "---")[2]))
  is_pdf = d$ext == "pdf"
  fur = find_furniture(cl, d$id, if (is_pdf) as.integer(d$pages) else NA_integer_)
  u = make_units(cl)
  setup = if (d$ext %in% c("qmd", "rmd")) u |> filter(kind == "code", lang %in% "r", !is_output, map_lgl(body, is_setup_chunk)) else u[0, ]
  fur = bind_rows(fur, tibble(doc_id = d$id, kind = "setup chunk", text = str_trunc(str_squish(setup$body), 120),
                              lines = map2_chr(setup$line_from, setup$line_to, function(a, b) paste(a:b, collapse = ";"))))
  excl = as.integer(unlist(str_split(fur$lines, ";")))
  ch = cl |> mutate(ch = if_else(n %in% excl | kind == "marker", 0L, str_length(str_trim(text)))) |> group_by(unit) |> summarise(chars = sum(ch))
  u = u |> left_join(ch, by = "unit") |> mutate(path = heading_paths(u))
  slides = is_pdf && local({ s = pdftools::pdf_pagesize(d$path); stats::median(s$width) > stats::median(s$height) })
  p = make_passages(u, slides) |> mutate(passage_id = sprintf("%s#p%04d", d$id, row_number()), .before = 1)
  in_passage = function(x) map_chr(x, function(i) p$passage_id[p$line_from <= i & p$line_to >= i][1])
  f = formulas_of(u)
  if (nrow(f)) f = mutate(f, formula_id = sprintf("%s#f%03d", d$id, row_number()), passage_id = in_passage(line_from))
  k = code_of(u)
  if (nrow(k)) k = mutate(k, code_id = sprintf("%s#c%03d", d$id, row_number()), passage_id = in_passage(line_from))
  list(passages = p, formulas = f, code = k, furniture = fur, lines = cl |> mutate(excluded = n %in% excl | kind == "marker"))
}

# ---- 4. labels (the worker, PER_CALL items a call) --------------------------------------------------------------

vocab_block <- function(v, facets) paste(map_chr(facets, function(f)
  paste0(f, ":\n", paste0("  - ", v$value[v$facet == f], ": ", v$definition[v$facet == f], collapse = "\n"))), collapse = "\n")

# Replies for items in batches: list of objects with an id, from call_json(); a failed batch is left unlabelled.
label_batches <- function(items, kind, user_of, schema, m, key) {
  if (!length(items)) return(list())
  batches = split(items, ceiling(seq_along(items) / PER_CALL[[kind]]))
  unlist(map(batches, function(b) {
    r = tryCatch(call_json(m, "label", "You label survey methodology course materials for a searchable catalog. Use only the tag values listed, spelled exactly as listed.",
                           user_of(b), key, schema), error = function(e) { message("  a ", kind, " batch was not labelled: ", conditionMessage(e)); NULL })
    .calls$n = .calls$n + 1L
    .calls$usd = .calls$usd + coalesce(attr(r, "usage")$usd, 0)
    if (is.null(r)) list() else if (is.data.frame(r$items)) pmap(r$items, list) else r$items
  }), recursive = FALSE)
}

obj_schema <- function(props) list(type = "object", additionalProperties = FALSE, required = list("items"), properties = list(items = list(
  type = "array", items = list(type = "object", additionalProperties = FALSE, required = as.list(names(props)), properties = props))))
str_t <- list(type = "string")
arr_t <- list(type = "array", items = list(type = "string"))

# Tag values kept only when listed, at most as many as LIMITS allows; ";"-joined as the catalog holds them.
tags_of <- function(x, facet, v, n = LIMITS[[facet]][2] %||% 2) paste(head(intersect(as.character(unlist(x)), v$value[v$facet == facet]), n), collapse = ";")

label_passages <- function(P, lines, v, m, key) {
  items = map(seq_len(nrow(P)), function(i) list(id = P$passage_id[i], heading = P$heading_path[i],
    text = str_trunc(paste(lines$text[lines$n >= P$line_from[i] & lines$n <= P$line_to[i] & !lines$excluded], collapse = "\n"), TEXT_CHARS)))
  r = label_batches(items, "passage", function(b) paste0(
    "Tag vocabulary (facet: value: definition):\n", vocab_block(v, names(LIMITS)), "\n\nFor each passage give: id (as given); description (one ",
    "sentence, at most 25 words: what the passage lets a survey researcher do or know); tse, stage, design (up to 2 values each); kind and ",
    "topic (1 to 3 values each; topic \"other\" only when nothing fits); topic_free (up to 3 short noun phrases of your own).\n\nPassages:\n",
    jsonlite::toJSON(b, auto_unbox = TRUE)),
    obj_schema(list(id = str_t, description = str_t, tse = arr_t, stage = arr_t, design = arr_t, kind = arr_t, topic = arr_t, topic_free = arr_t)), m, key)
  tibble(passage_id = map_chr(r, function(x) as.character(x$id %||% "")), description = map_chr(r, function(x) str_squish(as.character(x$description %||% ""))),
         tse = map_chr(r, function(x) tags_of(x$tse, "tse", v)), stage = map_chr(r, function(x) tags_of(x$stage, "stage", v)),
         design = map_chr(r, function(x) tags_of(x$design, "design", v)), kind = map_chr(r, function(x) tags_of(x$kind, "kind", v)),
         topic = map_chr(r, function(x) tags_of(x$topic, "topic", v)), topic_free = map_chr(r, function(x) paste(head(as.character(unlist(x$topic_free)), 3), collapse = ";"))) |>
    filter(passage_id %in% P$passage_id) |> distinct(passage_id, .keep_all = TRUE)
}

# One label per formula group; a group labelled before (in any document) keeps its labels.
label_formulas <- function(Fm, P, lines, known, v, m, key) {
  todo = Fm |> filter(!group_id %in% known$group_id) |> distinct(group_id, .keep_all = TRUE)
  items = map(seq_len(nrow(todo)), function(i) { p = P[P$passage_id %in% todo$passage_id[i], ]
    list(id = todo$group_id[i], latex = todo$latex[i], passage = str_trunc(paste(lines$text[lines$n >= p$line_from[1] & lines$n <= p$line_to[1]], collapse = "\n"), 1500)) })
  r = label_batches(items, "formula", function(b) paste0(
    "Tag vocabulary (facet: value: definition):\n", vocab_block(v, c("role", "design", "tse")), "\n\nFor each displayed equation give: id (as given); ",
    "name (specific, at most 10 words); role (one value from role); f_design and f_tse (up to 2 values each); general (true for a symbolic ",
    "statement that holds beyond one example, false for a numeric worked instance); symbols (\"symbol = meaning\" strings, ONLY for symbols ",
    "whose meaning the passage states); condition (when it applies, only if stated, else \"\"). Never rewrite the equation.\n\nEquations:\n",
    jsonlite::toJSON(b, auto_unbox = TRUE)),
    obj_schema(list(id = str_t, name = str_t, role = str_t, f_design = arr_t, f_tse = arr_t, general = list(type = "boolean"), symbols = arr_t, condition = str_t)), m, key)
  bind_rows(known |> filter(group_id %in% Fm$group_id),
            tibble(group_id = map_chr(r, function(x) as.character(x$id %||% "")), f_model = m$id, name = map_chr(r, function(x) str_squish(as.character(x$name %||% ""))),
                   role = map_chr(r, function(x) tags_of(x$role, "role", v, 1)), f_design = map_chr(r, function(x) tags_of(x$f_design, "design", v)),
                   f_tse = map_chr(r, function(x) tags_of(x$f_tse, "tse", v)), general = map_lgl(r, function(x) isTRUE(as.logical(x$general))),
                   symbols = map_chr(r, function(x) paste(str_replace_all(as.character(unlist(x$symbols)), ";", ","), collapse = "; ")),
                   condition = map_chr(r, function(x) as.character(x$condition %||% ""))) |> filter(group_id %in% todo$group_id)) |>
    distinct(group_id, .keep_all = TRUE)
}

label_code <- function(K, m, key) {
  todo = K |> filter(!is_output, language %in% "r")
  r = label_batches(map2(todo$code_id, str_trunc(todo$body, TEXT_CHARS), function(i, b) list(id = i, code = b)), "code", function(b) paste0(
    "For each R code block give: id (as given) and task (one sentence: what the code does for a survey researcher).\n\nBlocks:\n",
    jsonlite::toJSON(b, auto_unbox = TRUE)), obj_schema(list(id = str_t, task = str_t)), m, key)
  tibble(code_id = map_chr(r, function(x) as.character(x$id %||% "")), task = map_chr(r, function(x) str_squish(as.character(x$task %||% "")))) |>
    filter(code_id %in% todo$code_id) |> distinct(code_id, .keep_all = TRUE)
}

# ---- 5. writing ---------------------------------------------------------------------------------------------------

# The records of a CSV file (a quoted field may hold a line break), each with its document id.
csv_records <- function(f) {
  txt = rawToChar(readBin(f, "raw", file.size(f)))
  Encoding(txt) = "UTF-8"
  l = str_remove(str_split_1(str_remove(txt, "\r?\n$"), "\n"), "\r$")
  open = cumsum(str_count(l, fixed("\""))) %% 2L == 1L
  r = unname(map_chr(split(l, cumsum(c(TRUE, !head(open, -1)))), paste, collapse = "\n"))
  list(header = r[1], body = r[-1], doc = str_remove(str_match(r[-1], "^\"([^\"]*)\"")[, 2], "#.*$"))
}

# The rows of documents ids in f replaced by new (columns as in f); every other record kept as it is.
merge_records <- function(f, new, ids) {
  tmp = tempfile(fileext = ".csv")
  on.exit(unlink(tmp), add = TRUE)
  old_cols = if (file.exists(f)) names(utils::read.csv(f, nrows = 1, check.names = FALSE)) else names(new)
  if (!file.exists(f) && !nrow(new)) return(invisible())
  utils::write.csv(mutate(new[, intersect(old_cols, names(new)), drop = FALSE], across(everything(), as.character)), tmp, row.names = FALSE, na = "", fileEncoding = "UTF-8")
  n = if (nrow(new)) csv_records(tmp) else list(body = character())
  old = if (file.exists(f)) csv_records(f) else list(header = n$header, body = character(), doc = character())
  if (nrow(new) && !identical(old$header, n$header)) stop("The columns differ from ", f, ":\n  ", old$header, "\n  ", n$header, call. = FALSE)
  writeBin(charToRaw(enc2utf8(paste0(paste(c(old$header, old$body[!old$doc %in% ids], n$body), collapse = "\n"), "\n"))), f)
}

# Catalogs and labels documents d (manifest rows with ext) and merges them into data/catalog/.
catalog_docs <- function(d, m, key) {
  v = read_vocab()
  known = read_cat("formulas.csv") |> filter(!doc_id %in% d$id, nzchar(name)) |> distinct(group_id, .keep_all = TRUE) |>
    select(group_id, f_model, name, role, f_design, f_tse, general, symbols, condition) |> mutate(general = as.logical(general))
  walk(seq_len(nrow(d)), function(i) {
    x = d[i, ]
    c1 = catalog_doc(x)
    message(sprintf("  %s: %d passages, %d formulas, %d code blocks", x$id, nrow(c1$passages), nrow(c1$formulas), nrow(c1$code)))
    both = function(df) mutate(df, doc_id = x$id, source = x$source, .after = 1)
    P = c1$passages |> both() |> mutate(course = x$course, doc_type = x$doc_type, .after = source) |> left_join(label_passages(c1$passages, c1$lines, v, m, key), by = "passage_id")
    Fm = if (nrow(c1$formulas)) both(c1$formulas) |> left_join(label_formulas(c1$formulas, c1$passages, c1$lines, known, v, m, key), by = "group_id") else tibble()
    K = if (nrow(c1$code)) both(c1$code) |> left_join(label_code(c1$code, m, key), by = "code_id") |> select(-body) else tibble()
    pre = if (x$private) PRIVATE_PREFIX else ""
    fur = bind_rows(tibble(doc_id = character(), source = character(), kind = character(), text = character(), norm = character(),
                           pages_with = integer(), pages_total = integer(), share = double(), lines = character()), both(c1$furniture))
    walk2(list(P, Fm, K, fur), c("passages.csv", "formulas.csv", "code.csv", "furniture.csv"),
          function(t, nm) if (nrow(t) || file.exists(file.path(CAT_DIR, paste0(pre, nm)))) merge_records(file.path(CAT_DIR, paste0(pre, nm)), t, x$id))
  })
}

# The private side of the files just added goes to the clone of the private repository named by
#   SURVAI_PRIVATE_REPO (same layout under SurvAI_Expert/) and is committed there; nothing private is
#   ever staged in this repository. The originals leave inbox/; with no clone they wait, unstaged, in
#   data/build/private_inbox/ (data/ is ignored by git) for the next run.
send_private <- function(todo, rows) {
  if (!any(todo$private)) return(invisible())
  local = "data/build/private_inbox"
  dir.create(local, showWarnings = FALSE, recursive = TRUE)
  file.rename(todo$path[todo$private], file.path(local, basename(todo$path[todo$private])))
  repo = Sys.getenv("SURVAI_PRIVATE_REPO")
  if (!nzchar(repo) || !dir.exists(file.path(repo, ".git")))
    return(message("SURVAI_PRIVATE_REPO names no git clone: the private originals wait in ", local, "/, unstaged."))
  orig = list.files(local, full.names = TRUE)
  from = c(rows$markdown[todo$private], keep(file.path(CAT_DIR, paste0(PRIVATE_PREFIX, c("passages.csv", "formulas.csv", "code.csv", "furniture.csv"))), file.exists), orig)
  rel = c(head(from, -length(orig)), file.path(INBOX_DONE, basename(orig)))
  walk(unique(dirname(file.path(repo, "SurvAI_Expert", rel))), dir.create, recursive = TRUE, showWarnings = FALSE)
  file.copy(from, file.path(repo, "SurvAI_Expert", rel), overwrite = TRUE)
  git = function(...) system2("git", c("-C", paste0('"', repo, '"'), ...), stdout = TRUE, stderr = TRUE)   # " quotes work in sh and cmd
  git("add", "-A", "SurvAI_Expert")
  out = git("commit", "-q", "-m", paste0('"SurvAI inbox: add ', str_remove_all(paste(basename(orig), collapse = ", "), '"'), '"'))
  if (is.null(attr(out, "status"))) { unlink(orig); message("Private side committed in ", repo, " (not pushed).") }
  else message("The commit in ", repo, " failed; the originals stay in ", local, "/: ", paste(out, collapse = " "))
}

inbox_main <- function() {
  t0 = Sys.time()
  files = inbox_files()
  if (!nrow(files)) return(message("The inbox, ", INBOX_DIR, "/, is empty."))
  skip = case_when(!files$ext %in% INBOX_EXT ~ "file type not handled (only .pdf, .R, .qmd, .Rmd, .md)",
                   files$ext == "pdf" & !requireNamespace("pdftools", quietly = TRUE) ~ "a PDF, and pdftools is not installed here",
                   duplicated(files$out) ~ "another file in the inbox gets the same name", .default = NA_character_)
  walk(which(!is.na(skip)), function(i) message("Left in the inbox: ", files$rel[i], " (", skip[i], ")"))
  todo = files[is.na(skip), ]
  if (!nrow(todo)) return(invisible())
  m = profile_model(MODEL_PROFILE, "worker")
  key = profile_key(MODEL_PROFILE)
  message(sprintf("Inbox: %d file(s); worker %s (%s profile).", nrow(todo), m$id, MODEL_PROFILE))
  rows = map(seq_len(nrow(todo)), function(i) write_markdown(todo[i, ], m, key)) |> list_rbind()
  merge_records(MANIFEST_CSV, rows, rows$id)
  catalog_docs(rows |> mutate(ext = todo$ext, private = todo$private, path = todo$path), m, key)
  store_main()
  send_private(todo, rows)
  dir.create(INBOX_DONE, showWarnings = FALSE, recursive = TRUE)
  file.rename(todo$path[!todo$private], file.path(INBOX_DONE, basename(todo$path[!todo$private])))
  message(sprintf("Inbox done in %.1f min: %d file(s) added; %d worker calls, about %.4f USD.",
                  as.numeric(difftime(Sys.time(), t0, units = "mins")), nrow(todo), .calls$n, .calls$usd))
  invisible(list(added = rows$id, calls = .calls$n, usd = .calls$usd))
}

if (sys.nframe() == 0L) inbox_main()

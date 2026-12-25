# doc_read.R: reading an uploaded report. A technical report (.md, .txt, .pdf, .docx) as chunks with their
# heading and page, and a small keyword search over them, for the design search (which also takes a Word file);
# a PDF or Word file as whole pages, for a report's summary. No model and no network.
# THE LIMITS. A PDF has no marked headings: a short line standing alone is taken as one, so `heading`
# from a PDF is a guess (every line is also in `text`, so nothing is lost by a wrong guess). Tables are
# run together into lines of text (a Word file's are read cell by cell, and its headings are guessed the
# same way). A word hyphenated across two lines stays split. A scanned PDF has no text and is refused.
# Numbers are not searched.

DOC_CHUNK_CHARS <- 1500L
DOC_HEADING_CHARS <- 80L
DOC_WORD_MAX_BYTES <- 5e7   # a Word file's text, unpacked; more is refused
DOC_TYPES <- c("md", "txt", "pdf", "docx")
REPORT_UPLOAD_TYPES <- c("pdf", "docx")   # what both upload boxes take for a technical report

doc_squash <- function(x) trimws(gsub("[[:space:]]+", " ", x))

# Lines of one page (or one whole text file) to blocks: one per paragraph, one per heading line.
doc_blocks <- function(lines, markdown) {
  if (!length(lines)) return(tibble::tibble(text = character(), is_heading = logical()))
  fenced <- markdown & cumsum(grepl("^[[:space:]]*```", lines)) %% 2 == 1
  is_heading <- markdown & !fenced & grepl("^#{1,6}[[:space:]]+[^[:space:]]", lines)
  blank <- !nzchar(trimws(lines))
  after_heading <- c(FALSE, utils::head(is_heading, -1))
  group <- cumsum(blank | is_heading | after_heading)
  keep <- !blank
  lines[is_heading] <- sub("^#{1,6}[[:space:]]+", "", lines[is_heading])
  tibble::tibble(line = lines[keep],
                 group = group[keep], is_heading = is_heading[keep]) |>
    dplyr::summarise(text = doc_squash(paste(line, collapse = " ")),
                     is_heading = any(is_heading), .by = group) |>
    dplyr::select(text, is_heading)
}

# In a PDF: one line on its own, short, with words, and no end punctuation.
doc_pdf_headings <- function(lines) {
  blank <- !nzchar(trimws(lines))
  alone <- !blank & c(TRUE, utils::head(blank, -1)) & c(blank[-1], TRUE)
  text <- doc_squash(lines)
  alone & nchar(text) <= DOC_HEADING_CHARS & grepl("[[:alpha:]]{3}", text) &
    grepl("^[[:upper:][:digit:]]", text) & !grepl("[.:;,?!)]$", text)
}

# Blocks of the whole document with the heading they stand under and their page.
doc_text_pages <- function(path, markdown) {
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  lines <- gate_utf8(lines)
  if (length(lines)) lines[1] <- sub("^\ufeff", "", lines[1])
  doc_blocks(lines, markdown) |> dplyr::mutate(page = NA_integer_)
}

# The text of a PDF, one string per page, or NULL when it cannot be read.
doc_pdf_text <- function(path) {
  tryCatch(suppressMessages(suppressWarnings(pdftools::pdf_text(path))), error = function(e) NULL)
}

doc_pdf_pages <- function(path) {
  pages <- doc_pdf_text(path)
  if (is.null(pages)) stop("The PDF could not be read.", call. = FALSE)
  purrr::imap(pages, function(page, number) {
    doc_plain_blocks(strsplit(page, "\r?\n")[[1]]) |> dplyr::mutate(page = as.integer(number))
  }) |> purrr::list_rbind()
}

# Blocks of lines that mark no headings, with a short line standing alone taken as one.
doc_plain_blocks <- function(lines) {
  headings <- doc_squash(lines[doc_pdf_headings(lines)])
  doc_blocks(lines, markdown = FALSE) |> dplyr::mutate(is_heading = text %in% headings)
}

# The text of a Word file, one string per paragraph that has any, or NULL when it cannot be read. A tab, a
# line break, a paragraph of a text box, or the lower or raised part of an equation becomes a space, so
# that numbers beside each other stay apart. A text box, which Word stores twice, is read once, with the
# paragraph it hangs on.
doc_word_paragraphs <- function(path) {
  dir <- tempfile()
  on.exit(unlink(dir, recursive = TRUE))
  part <- "word/document.xml"
  tryCatch(suppressWarnings({
    inside <- utils::unzip(path, list = TRUE)
    size <- inside$Length[inside$Name == part]
    if (length(size) != 1L || size > DOC_WORD_MAX_BYTES) return(NULL)
    x <- xml2::read_xml(utils::unzip(path, files = part, exdir = dir))
    xml2::xml_remove(xml2::xml_find_all(x, ".//*[local-name()='Fallback']"))
    ns <- xml2::xml_ns(x)
    # Text as typed (an equation's too), a hyphen for Word's non-breaking hyphen, and a space for the rest.
    math <- "namespace-uri()='http://schemas.openxmlformats.org/officeDocument/2006/math'"
    pieces <- paste(".//w:t | .//w:noBreakHyphen | .//w:tab[not(parent::w:tabs)] | .//w:ptab | .//w:br | .//w:cr | .//w:p",
                    sprintf("| .//*[%s and (local-name()='t' or local-name()='num' or local-name()='den' or local-name()='sup' or local-name()='sub')]", math))
    paras <- purrr::map_chr(xml2::xml_find_all(x, ".//w:p[not(ancestor::w:p)]", ns), function(p) {
      nodes <- xml2::xml_find_all(p, pieces, ns)
      kind <- xml2::xml_name(nodes)
      paste(ifelse(kind == "t", xml2::xml_text(nodes), ifelse(kind == "noBreakHyphen", "-", " ")), collapse = "")
    })
    paras[nzchar(doc_squash(paras))]
  }), error = function(e) NULL)
}

# A Word file has no pages: each paragraph is a block.
doc_word_blocks <- function(path) {
  paras <- doc_word_paragraphs(path)
  if (is.null(paras)) stop("The Word file could not be opened.", call. = FALSE)
  doc_plain_blocks(as.vector(rbind(paras, rep("", length(paras))))) |> dplyr::mutate(page = NA_integer_)
}

# A block too long for one chunk, cut at sentence ends, and a sentence too long cut between words.
doc_pieces <- function(text, max_chars = DOC_CHUNK_CHARS) {
  if (nchar(text) <= max_chars) return(text)
  sentences <- strsplit(text, "(?<=[.!?])[[:space:]]+", perl = TRUE)[[1]]
  unlist(purrr::map(sentences, function(s) {
    if (nchar(s) <= max_chars) s else strwrap(s, width = max_chars)
  }), use.names = FALSE)
}

# Which chunk each piece goes into: filled in order up to max_chars.
doc_fill <- function(sizes, max_chars = DOC_CHUNK_CHARS) {
  filled <- purrr::accumulate(sizes[-1], function(so_far, size) {
    if (so_far$size + 1 + size > max_chars) list(chunk = so_far$chunk + 1L, size = size)
    else list(chunk = so_far$chunk, size = so_far$size + 1 + size)
  }, .init = list(chunk = 1L, size = sizes[1]))
  purrr::map_int(filled, "chunk")
}

# `name` is what the chunk ids carry; give the uploaded file's own name when `path` is a temporary one.
doc_read <- function(path, name = basename(path)) {
  type <- tolower(tools::file_ext(path))
  if (!type %in% DOC_TYPES) {
    stop("The document type is not supported: use .md, .txt, .pdf or .docx.", call. = FALSE)
  }
  if (!file.exists(path)) stop("The document was not found.", call. = FALSE)
  blocks <- switch(type, pdf = doc_pdf_pages(path), docx = doc_word_blocks(path), doc_text_pages(path, type == "md"))
  if (!nrow(blocks) || !any(nzchar(blocks$text))) {
    stop("No text could be read from the document. A PDF may be a scan.", call. = FALSE)
  }
  name <- gsub("[^A-Za-z0-9._-]+", "_", name)
  heads <- which(blocks$is_heading)
  blocks$heading <- c("", blocks$text[heads])[findInterval(seq_len(nrow(blocks)), heads) + 1L]
  pieces <- blocks |>
    dplyr::mutate(piece = purrr::map(text, doc_pieces)) |>
    dplyr::select(heading, page, piece) |>
    tidyr::unnest(piece)
  place <- paste(pieces$page, pieces$heading, sep = "\r")
  run <- cumsum(place != dplyr::lag(place, default = place[1]))
  pieces$run <- run
  pieces$part <- unsplit(purrr::map(split(nchar(pieces$piece), run), doc_fill), run)
  pieces |>
    dplyr::summarise(heading = dplyr::first(heading), page = dplyr::first(page),
                     text = paste(piece, collapse = " "), .by = c(run, part)) |>
    dplyr::mutate(chunk_id = sprintf("%s#c%03d", name, dplyr::row_number())) |>
    dplyr::select(chunk_id, heading, page, text)
}

# BM25 over the chunks, words cut as the store cuts them (tokenize() in retrieve.R). Returns the best
# k chunks that share a word with the query, with a score column; no row when none does.
doc_search <- function(chunks, query, k = 3L) {
  terms <- query_terms(query)
  words <- tokenize(chunks$text)
  n <- length(words)
  size <- lengths(words)
  average <- max(mean(size), 1)
  score <- purrr::reduce(terms, function(total, term) {
    tf <- purrr::map_int(words, function(w) sum(w == term))
    df <- sum(tf > 0)
    idf <- log(1 + (n - df + 0.5) / (df + 0.5))
    total + idf * tf * (BM25_K1 + 1) / (tf + BM25_K1 * (1 - BM25_B + BM25_B * size / average))
  }, .init = numeric(n))
  best <- utils::head(order(-score, seq_len(n)), k)
  best <- best[score[best] > 0]
  chunks[best, ] |> dplyr::mutate(score = score[best])
}

# ---- an uploaded report as whole pages (ExpeRt's report reader, R/report_reader.R) ----

WORD_PAGE_CHARS <- 3000L      # a Word file has no pages: its paragraphs are grouped into parts this long
REPORT_MIN_CHARS <- 200L      # less text than this in a PDF: taken to be a scan

# Lines as markdown, so that a model is sent no more than the words: the spaces that lay a PDF page
# out are squeezed to one, a blank line is not repeated, and with headings = TRUE a short line standing
# alone is marked "## ". The lines stay lines, so the rows of a table stay apart.
report_markdown <- function(lines, headings) {
  text <- doc_squash(lines)
  head <- headings & doc_pdf_headings(lines)
  text[head] <- paste("##", text[head])
  blank <- !nzchar(text)
  trimws(paste(text[!(blank & c(TRUE, utils::head(blank, -1)))], collapse = "\n"))
}

# list(pages = markdown per page, paged = TRUE for a PDF, note = a message when there is no text).
# A Word file's paragraphs are set apart by a blank line; its headings are not marked.
report_text <- function(path, name) {
  ext = tolower(tools::file_ext(name))
  if (ext == "pdf") {
    if (!requireNamespace("pdftools", quietly = TRUE))
      return(list(pages = character(), paged = TRUE, note = "Reading a PDF needs the pdftools package, which is not installed here. Upload the Word version."))
    p = as.character(doc_pdf_text(path))
    if (sum(nchar(str_squish(p))) < REPORT_MIN_CHARS)
      return(list(pages = character(), paged = TRUE, note = "This PDF has no text layer (it looks like a scan), so it cannot be read here."))
    return(list(pages = map_chr(strsplit(p, "\r?\n"), report_markdown, headings = TRUE), paged = TRUE, note = NULL))
  }
  if (ext == "docx") {
    paras = doc_word_paragraphs(path)
    if (is.null(paras)) return(list(pages = character(), paged = FALSE, note = "This Word file could not be opened, or is too large."))
    if (!length(paras)) return(list(pages = character(), paged = FALSE, note = "This Word file has no text."))
    grp = c(0, utils::head(cumsum(nchar(paras)), -1)) %/% WORD_PAGE_CHARS
    return(list(pages = map_chr(split(paras, grp), function(g) report_markdown(as.vector(rbind(g, "")), headings = FALSE)),
                paged = FALSE, note = NULL))
  }
  list(pages = character(), paged = FALSE, note = "Upload a PDF or a Word (.docx) file.")
}

page_text <- function(pages, paged) paste0(if (paged) paste0("[Page ", seq_along(pages), "]\n") else "", pages, collapse = "\n\n")

# doc_read.R: a technical report (.md, .txt, .pdf) as chunks with their heading and page, and a small
# keyword search over them. No model and no network.
# THE LIMITS. A PDF has no marked headings: a short line standing alone is taken as one, so `heading`
# from a PDF is a guess (every line is also in `text`, so nothing is lost by a wrong guess). Tables are
# run together into lines of text. A word hyphenated across two lines stays split. A scanned PDF has
# no text and is refused. Numbers are not searched.

DOC_CHUNK_CHARS <- 1500L
DOC_HEADING_CHARS <- 80L
DOC_TYPES <- c("md", "txt", "pdf")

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

doc_pdf_pages <- function(path) {
  refuse <- "The PDF could not be read."
  pages <- tryCatch(suppressMessages(suppressWarnings(pdftools::pdf_text(path))),
                    error = function(e) stop(refuse, call. = FALSE))
  purrr::imap(pages, function(page, number) {
    lines <- strsplit(page, "\r?\n")[[1]]
    headings <- doc_squash(lines[doc_pdf_headings(lines)])
    doc_blocks(lines, markdown = FALSE) |>
      dplyr::mutate(is_heading = text %in% headings, page = as.integer(number))
  }) |> purrr::list_rbind()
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
    stop("The document type is not supported: use .md, .txt or .pdf.", call. = FALSE)
  }
  if (!file.exists(path)) stop("The document was not found.", call. = FALSE)
  blocks <- if (type == "pdf") doc_pdf_pages(path) else doc_text_pages(path, type == "md")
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

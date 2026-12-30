# library_vectors.R: the library's pieces with their vectors, as a ragnar store beside the others.
# Run from inside store/, after build/library_store.R <set> and the embedding of its pieces:
#   Rscript --no-init-file build/library_vectors.R [all] [cache/build/e5_large_v2/pieces]
# Reads library/<set>/pieces.duckdb (the documents cut by markdown_chunk, 1,600 characters) and the
#   vectors made for exactly those pieces (<stem>.f32, .json, and the texts in <stem>.csv), and writes
#   library/<set>/vectors.duckdb: ragnar version 2, the same documents and pieces, each piece with its
#   vector, keyword index and vector index. Stops if a piece's text is not the text that was embedded.
# The store's embed function only looks up options(survey_library.embed_query): no key, no endpoint and
#   no model call is saved in the file. The model, its dimensions and both prefixes are written to
#   lib_meta in passages.duckdb and to the table lib_embed in vectors.duckdb. No model is called here.

suppressPackageStartupMessages({ library(tidyverse); library(DBI); library(duckdb); library(ragnar) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("R/library_embed.R")

vectors_main <- function(set = "all", stem = "cache/build/e5_large_v2/pieces") {
  dir = file.path("library", set)
  meta = jsonlite::fromJSON(paste0(stem, ".json"))
  stopifnot(meta$model == LIB_EMBED_MODEL, meta$dimensions == LIB_EMBED_DIM, meta$prefix == LIB_PASSAGE_PREFIX)
  done = readBin(paste0(stem, ".done"), "logical", n = meta$rows, size = 1L)
  if (length(done) != meta$rows || !all(done)) stop("The embedding is not complete: ", sum(done), " of ", meta$rows, ".", call. = FALSE)
  v = matrix(readBin(paste0(stem, ".f32"), "numeric", n = meta$rows * LIB_EMBED_DIM, size = 4L), ncol = LIB_EMBED_DIM, byrow = TRUE)
  src = read_csv(paste0(stem, ".csv"), col_types = "icc", progress = FALSE, trim_ws = FALSE, na = character())
  con = dbConnect(duckdb(), file.path(dir, "pieces.duckdb"), read_only = TRUE)
  ch = dbGetQuery(con, "select * from chunks order by chunk_id") |> as_tibble()
  docs = dbGetQuery(con, "select doc_id, origin, text from documents") |> as_tibble()
  dbDisconnect(con, shutdown = TRUE)
  embedded = if_else(is.na(ch$context) | !nzchar(ch$context), ch$text, paste(ch$context, ch$text, sep = "\n"))
  same = nrow(ch) == nrow(src) && identical(ch$chunk_id, src$id) && all(str_remove_all(embedded, "\r") == str_remove_all(src$text, "\r"))
  if (!same) stop("The pieces in ", dir, " are not the texts that were embedded: embed again.", call. = FALSE)
  if (any(abs(rowSums(v^2) - 1) > 1e-3)) stop("A vector does not have length 1.", call. = FALSE)

  path = file.path(dir, "vectors.duckdb")
  unlink(c(path, paste0(path, ".wal")))
  extra = tibble(pid = character(), doc = character(), doc_type = character(), section = character(), kind = character(), checked = character())
  st = ragnar_store_create(path, embed = lib_store_embed, embedding_size = LIB_EMBED_DIM, overwrite = TRUE, extra_cols = extra,
                           name = "survey_library_vectors", title = "Survey methods library", version = 2)
  walk(split(seq_len(nrow(ch)), ch$doc_id), function(i) {
    x = ch[i, ]
    d = docs[docs$doc_id == x$doc_id[1], ]
    rows = x |> select(start, end, context, all_of(names(extra)))
    rows$embedding = v[i, , drop = FALSE]
    ragnar_store_insert(st, MarkdownDocumentChunks(rows, MarkdownDocument(d$text, origin = d$origin)))
  })
  ragnar_store_build_index(st)
  setting = tibble(embed_model = meta$model, embed_dimensions = as.integer(meta$dimensions), query_prefix = LIB_QUERY_PREFIX, passage_prefix = meta$prefix,
                   max_tokens = as.integer(meta$max_tokens), pooling = meta$pooling, piece_chars = 1600L, pieces = nrow(ch),
                   cut_at_limit = as.integer(meta$cut_at_limit), embedded_text = "headings above the piece, a line break, the piece", made_by = "build/embed_e5_local.py, on this machine")
  dbWriteTable(st@con, "lib_embed", as.data.frame(setting), overwrite = TRUE)
  n = dbGetQuery(st@con, "select count(*) n from chunks")$n
  dbDisconnect(st@con, shutdown = TRUE)
  con = dbConnect(duckdb(), file.path(dir, "passages.duckdb"))
  m = dbReadTable(con, "lib_meta")
  m$embed_model = setting$embed_model; m$embed_dimensions = setting$embed_dimensions; m$query_prefix = setting$query_prefix; m$passage_prefix = setting$passage_prefix
  dbWriteTable(con, "lib_meta", m, overwrite = TRUE)
  dbDisconnect(con, shutdown = TRUE)
  message(sprintf("vectors.duckdb: %d pieces with a vector of %d numbers (%s); %d were cut at %d tokens; %.0f MB.",
                  n, LIB_EMBED_DIM, meta$model, setting$cut_at_limit, setting$max_tokens, file.size(path) / 2^20))
}

if (sys.nframe() == 0L) { a = commandArgs(trailingOnly = TRUE); do.call(vectors_main, as.list(a)) }

# Run from inside store/, after build/build_v2.R:
#   Rscript --no-init-file build/export_e5.R texts     writes the texts to embed (cache/build/e5_large_v2/store.csv)
#   python build/embed_e5_local.py cache/build/e5_large_v2/store.csv cache/build/e5_large_v2/store passage
#   Rscript --no-init-file build/export_e5.R           writes export_v2_e5/full: export_v2/full with e5 vectors
# The e5 export: the tables of export_v2/full, unchanged, with one vector for each passage, formula
#   group and usable code block, in the form the current search reads (R/memory.R). The embedded texts
#   are the build's own (vector_texts() in build/build.R). No paid call, no key: the vectors are made on
#   this machine by build/embed_e5_local.py from intfloat/e5-large-v2.
# What a search needs to use them: a vector for the question from the same model, the text sent as
#   "query: " + question, mean pooled and of length 1. meta.rds records model, dimensions, both prefixes,
#   the token limit and how many texts were cut at it; it holds no endpoint and no key.
# export_v2/ is never changed. Refuses to write over an export_v2_e5/full that is there.

suppressPackageStartupMessages(library(tidyverse))
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/build.R")   # vector_texts(), MEM_VECTORS; functions and constants only when sourced

E5_FROM <- "export_v2/full"
E5_TO <- "export_v2_e5/full"
E5_STEM <- "cache/build/e5_large_v2/store"
E5_QUERY_PREFIX <- "query: "
E5_PASSAGE_PREFIX <- "passage: "

# One table of every text to embed: table, id, text, in the order of the vector tables.
e5_texts <- function(dir = E5_FROM) imap(vector_texts(dir), function(x, table) mutate(x, table = table, .before = 1)) |> list_rbind()

e5_write_texts <- function() {
  x = e5_texts()
  dir.create(dirname(E5_STEM), recursive = TRUE, showWarnings = FALSE)
  write_csv(x, paste0(E5_STEM, ".csv"), eol = "\n")
  message(nrow(x), " texts written to ", E5_STEM, ".csv: ", paste(sprintf("%s %d", names(table(x$table)), table(x$table)), collapse = ", "))
}

e5_main <- function() {
  if (dir.exists(E5_TO)) stop(E5_TO, " is already there: move it aside first.", call. = FALSE)
  x = e5_texts()
  sent = read_csv(paste0(E5_STEM, ".csv"), col_types = "ccc", progress = FALSE, trim_ws = FALSE, na = character())
  meta = jsonlite::fromJSON(paste0(E5_STEM, ".json"))
  done = readBin(paste0(E5_STEM, ".done"), "logical", n = nrow(x), size = 1L)
  d = as.integer(meta$dimensions)
  stopifnot("the embedded texts are not the texts of the export" = identical(sent$id, x$id) && identical(sent$table, x$table) && all(sent$text == x$text),
            "the embedding run is not complete" = length(done) == nrow(x) && all(done), meta$rows == nrow(x),
            "the passage prefix is not the model card's" = identical(meta$prefix, E5_PASSAGE_PREFIX),
            file.size(paste0(E5_STEM, ".f32")) == nrow(x) * d * 4)
  v = matrix(readBin(paste0(E5_STEM, ".f32"), "numeric", n = nrow(x) * d, size = 4L, endian = "little"), nrow = d)   # one column per text
  stopifnot("a vector is not of length 1" = all(abs(colSums(v * v) - 1) < 1e-3))
  tmp = paste0(E5_TO, ".tmp")
  unlink(tmp, recursive = TRUE)
  dir.create(tmp, recursive = TRUE)
  stopifnot(all(file.copy(list.files(E5_FROM, full.names = TRUE), tmp)))
  rows = imap(set_names(names(MEM_VECTORS)), function(table, i) {
    at = which(x$table == table)
    saveRDS(x$id[at], file.path(tmp, paste0(table, "_ids.rds")))
    writeBin(as.vector(v[, at]), file.path(tmp, paste0(table, ".f32")), size = 4L, endian = "little")
    length(at)
  })
  m = readRDS(file.path(tmp, "meta.rds"))
  m$rows = c(m$rows[setdiff(names(m$rows), names(rows))], rows)
  m$dimensions = d
  m$model = meta$model
  m$embedding = list(query_prefix = E5_QUERY_PREFIX, passage_prefix = E5_PASSAGE_PREFIX, max_tokens = meta$max_tokens, pooling = meta$pooling,
                     cut_at_limit = meta$cut_at_limit, made_by = "build/embed_e5_local.py, on the build machine")
  m$source = "build/export_e5.R"
  saveRDS(m, file.path(tmp, "meta.rds"))
  stopifnot(file.rename(tmp, E5_TO))
  message(sprintf("%s written: %s; model %s, %d dimensions, %d of %d texts cut at %d tokens.", E5_TO,
                  paste(sprintf("%s %d", names(rows), unlist(rows)), collapse = ", "), meta$model, d, meta$cut_at_limit, nrow(x), meta$max_tokens))
}

if (sys.nframe() == 0L) {
  if (identical(commandArgs(trailingOnly = TRUE), "texts")) e5_write_texts() else e5_main()
}

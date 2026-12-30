# Run from inside store/:  Rscript --no-init-file build/retitle.R
# A title in a header of markdown_v2/ that still names a course or a school (SCHOOL_RX, which now also
#   reads a name joined by an underscore, as in a file name used as a title) is made neutral by
#   neutral_title(). Only the title line of the header changes: no passage, marker or hash. The file's
#   checksum in catalog_v2/receipt.csv is renewed and the document is listed in
#   catalog_v2/titles_changed.csv (id and new title; the old title is not written anywhere).
# Run build/build_v2.R afterwards. With nothing to change it says so and writes nothing.

suppressPackageStartupMessages(library(tidyverse))
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/library_store.R")   # SCHOOL_RX, neutral_title(); definitions only when sourced

retitle_main <- function() {
  files = list.files("markdown_v2", pattern = "^D\\d{3}[.]md$", full.names = TRUE)
  heads = map(files, function(f) readLines(f, n = 6L, warn = FALSE, encoding = "UTF-8"))
  field = function(h, name) str_match(h[str_detect(h, paste0("^", name, ": "))][1], '^[a-z_]+: "(.*)"$')[, 2]
  x = tibble(file = files, doc = map_chr(heads, field, "id"), title = map_chr(heads, field, "title"), doc_type = map_chr(heads, field, "doc_type")) |>
    filter(str_detect(title, SCHOOL_RX)) |> mutate(new = neutral_title(title, doc_type, doc))
  if (!nrow(x)) return(message("No title names a course or a school: nothing changed."))
  pwalk(x, function(file, doc, title, doc_type, new) {
    raw = readBin(file, "raw", file.size(file))
    text = rawToChar(raw); Encoding(text) = "UTF-8"
    was = sprintf('title: "%s"', str_replace_all(title, fixed('"'), '\\"'))
    stopifnot(str_count(str_sub(text, 1L, 400L), fixed(was)) == 1L)
    writeBin(charToRaw(enc2utf8(str_replace(text, fixed(was), sprintf('title: "%s"', str_replace_all(new, fixed('"'), '\\"'))))), file)
  })
  rc = read_csv("catalog_v2/receipt.csv", col_types = cols(.default = col_character()), progress = FALSE)
  at = match(str_replace_all(x$file, fixed("\\"), "/"), rc$file)
  stopifnot(!anyNA(at))
  rc$sha256[at] = map_chr(x$file, function(f) digest::digest(f, algo = "sha256", file = TRUE))
  write_csv(rc, "catalog_v2/receipt.csv", eol = "\n", na = "")
  log = "catalog_v2/titles_changed.csv"
  write_csv(bind_rows(if (file.exists(log)) read_csv(log, col_types = "ccc", progress = FALSE), tibble(doc = x$doc, title = x$new, changed = as.character(Sys.Date()))), log, eol = "\n")
  message(nrow(x), " title(s) made neutral: ", paste(x$doc, collapse = ", "))
}

if (sys.nframe() == 0L) retitle_main()

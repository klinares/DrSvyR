# extend.R: export/full = export/base plus theme tag rows, parent sections, the theme tree and doc_type.
# Run from inside store/, after build/build.R:  Rscript --no-init-file build/extend.R
# No table that the keyword score reads is changed; only docs (one column) and passage_tags (rows) are
#   rewritten, every other file is copied. No DuckDB, no model. Prints counts, never passage text.

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(stringr)
  library(tibble)
})

source("build/themes.R")
source("build/sections.R")

BASE_DIR <- "export/base"
FULL_DIR <- "export/full"
MANIFEST_CSV <- "catalog/manifest.csv"
FULL_FORMAT <- 1L   # MEMORY_FORMAT of R/memory.R: what is added here does not change what it reads

# A plain tibble, without the parse record readr leaves on what it reads.
plain <- function(x) tibble(!!!as.list(x))

# docs with the manifest's doc_type, matched by id.
add_doc_type <- function(docs, manifest = MANIFEST_CSV) {
  man = readr::read_csv(manifest, col_types = readr::cols(.default = readr::col_character()), progress = FALSE)
  if (anyDuplicated(man$id)) stop("An id is twice in ", manifest, call. = FALSE)
  docs$doc_type = man$doc_type[match(docs$id, man$id)]
  gone = docs$id[is.na(docs$doc_type)]
  if (length(gone)) stop("No doc_type in ", manifest, " for: ", toString(gone), call. = FALSE)
  docs
}

# md5 of the base version and of what this file adds, as CSV text.
full_version <- function(base_version, docs, theme_rows, themes, theme_alias, sections, passage_section) {
  added = list(docs[c("id", "doc_type")], theme_rows, themes, theme_alias, sections, passage_section)
  digest::digest(paste(c(base_version, map_chr(added, readr::format_csv)), collapse = "\n"), algo = "md5", serialize = FALSE)
}

# Writes the full export to `dir`. It is made in dir.tmp and swapped in only when complete, so a failure
#   leaves the old export as it was.
extend_export <- function(base = BASE_DIR, dir = FULL_DIR) {
  if (!file.exists(file.path(base, "meta.rds"))) stop("No export in ", base, ": run build/build.R", call. = FALSE)
  if (identical(normalizePath(base, mustWork = FALSE), normalizePath(dir, mustWork = FALSE)))
    stop("The full export cannot be written over the base export.", call. = FALSE)
  read = function(table) readRDS(file.path(base, paste0(table, ".rds")))
  meta = read("meta")
  if (!identical(meta$format, FULL_FORMAT)) stop("The base export has format ", meta$format, ", not ", FULL_FORMAT, call. = FALSE)

  docs = add_doc_type(read("docs"))
  tags = read("passage_tags")
  if ("theme" %in% tags$facet) stop("The base export already holds theme tags: run build/build.R", call. = FALSE)
  theme_rows = theme_tags(tags, "themes")
  t = read_themes("themes")
  themes = plain(t$theme)
  theme_alias = plain(t$alias)
  passages = read("passages")
  passage_section = section_map(passages)
  sections = section_table(passages, passage_section)
  added = list(sections = sections, passage_section = passage_section, themes = themes, theme_alias = theme_alias)

  meta$store = "full"
  meta$source = "build/extend.R"
  meta$version = full_version(meta$version, docs, theme_rows, themes, theme_alias, sections, passage_section)
  meta$exported = Sys.time()
  tags = bind_rows(tags, theme_rows)
  meta$rows$docs = nrow(docs)
  meta$rows$passage_tags = nrow(tags)
  meta$extra = map(added, nrow)

  tmp = paste0(dir, ".tmp")
  old = paste0(dir, ".old")
  unlink(tmp, recursive = TRUE)
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE))   # gone already once it has been renamed

  copy = setdiff(list.files(base), c("docs.rds", "passage_tags.rds", "meta.rds"))
  if (!all(file.copy(file.path(base, copy), file.path(tmp, copy)))) stop("A file of ", base, " was not copied.", call. = FALSE)
  iwalk(c(list(docs = docs, passage_tags = tags), added, list(meta = meta)),
        function(x, name) saveRDS(x, file.path(tmp, paste0(name, ".rds"))))

  unlink(old, recursive = TRUE)
  if (dir.exists(dir) && !file.rename(dir, old)) stop("Could not move the old export ", dir, " aside.", call. = FALSE)
  if (!file.rename(tmp, dir)) {
    if (dir.exists(old)) file.rename(old, dir)
    stop("Could not move the new export into ", dir, ".", call. = FALSE)
  }
  unlink(old, recursive = TRUE)

  message(sprintf("Export %s: %d files; %d theme tag rows, %d sections over %d passages, %d themes, %d aliases.",
                  dir, length(list.files(dir)), nrow(theme_rows), nrow(sections), nrow(passage_section),
                  nrow(themes), nrow(theme_alias)))
  invisible(meta)
}

if (sys.nframe() == 0L) {
  stopifnot("run from inside store/" = basename(getwd()) == "store")
  extend_export()
}

# The public app's files, staged in a folder outside this repository: the working tree of the
#   deploy repository Connect Cloud publishes from (README, "Deploy"), or a folder for another host.
#   Only what the app reads at run time goes: app.R, R/ (the engine's shared files with the tool's
#   own), www/ (drsvyr.css, survai.css, the chat's reflexes and the pipeline's), the vocabulary and the
#   PUBLIC memory export, the folder data/store/mem/public (101 MB in 23 files; the largest is 54 MB,
#   so no file nears GitHub's limit of 100 MB). The app loads that folder at startup and needs no database
#   package. No markdown, no catalog but the vocabulary, no full export, no DuckDB file, no private_ file, no key.
# Run from SurvAI_Expert/:  Rscript --no-init-file build/public_bundle.R D:/repos/survai-public
#   Build the public store and its export first: SURVAI_PROFILE=public Rscript --no-init-file build/store.R public
#   (or, from a public store already built: Rscript --no-init-file build/store.R public export).
# Stops, staging nothing, when the export is missing, is older than the public DuckDB file, is not marked
#   "public", holds a private document, holds a file the export does not make, or has a file over 100 MB.
# Writes manifest.json (rsconnect::writeManifest(), what Connect Cloud installs from), a .gitignore
#   that keeps .Renviron out, Dockerfile and README.md (for a Hugging Face Space). Rerun it after any
#   change to the app or the store, then commit and push the deploy repository.

suppressPackageStartupMessages({ library(purrr); library(stringr); library(dplyr); library(tibble) })

PUBLIC_EXPORT <- "data/store/mem/public"
PUBLIC_DUCKDB <- "data/store/survai_public.duckdb"
# Connect Cloud runs R 4.0.0 to 4.6.0 (docs, checked 2026-12-10); a newer local R is written as this.
CLOUD_R_MAX <- "4.6.0"
MAX_FILE_MB <- 100   # GitHub warns above 50 MB and refuses above 100 MB

public_files <- function()
  c("app.R", list.files("R", full.names = TRUE), list.files("www", recursive = TRUE, full.names = TRUE),
    "data/catalog/vocabulary.csv")

SPACE_README <- c(
  "---", "title: SurvAI Expert", "emoji: 📊", "colorFrom: blue", "colorTo: gray", "sdk: docker", "app_port: 7860",
  "pinned: false", "---", "",
  "Kevin Linares's AI assistant for survey methodology: answers in his voice, written by an AI model from his",
  "coursework. It can be wrong. Source: https://github.com/klinares/drsvyr (SurvAI_Expert).")

# The files of the public export, relative to its folder, after the checks: stops with a plain message otherwise.
export_files <- function(export = PUBLIC_EXPORT, store = PUBLIC_DUCKDB) {
  fix = "Run build/store.R public export first."
  meta_file = file.path(export, "meta.rds")
  if (!file.exists(meta_file)) stop("The public export ", export, " is missing: ", fix, call. = FALSE)
  if (file.exists(store) && file.mtime(meta_file) < file.mtime(store))
    stop("The public export ", export, " is older than ", store, ": ", fix, call. = FALSE)
  meta = readRDS(meta_file)
  if (!is.list(meta) || !identical(meta$store, "public"))
    stop("The export ", export, " is not marked public (store: ", paste(meta$store, collapse = ""), "): ", fix, call. = FALSE)
  lib = new.env(parent = globalenv())   # R/memory.R and R/retrieve.R: the app's own loader and private-document check
  walk(c("R/retrieve.R", "R/memory.R"), sys.source, envir = lib)
  n = length(lib$store_private_docs(lib$memory_store(export)))
  if (n) stop("The export ", export, " holds ", n, " private document(s): rebuild it with build/store.R public export.", call. = FALSE)
  known = c("meta.rds", paste0(lib$MEMORY_TABLES, ".rds"),
            if (!is.null(meta$dimensions)) c(paste0(lib$MEMORY_VECTORS, ".f32"), paste0(lib$MEMORY_VECTORS, "_ids.rds")))
  found = list.files(export, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  odd = setdiff(found, known)
  if (length(odd)) stop("The export ", export, " holds files the export does not make: ", paste(odd, collapse = ", "), call. = FALSE)
  found
}

# manifest.json from the staged files, its R version capped at CLOUD_R_MAX.
write_manifest <- function(to) {
  rsconnect::writeManifest(appDir = to, appPrimaryDoc = "app.R", appMode = "shiny", verbose = FALSE)
  f = file.path(to, "manifest.json")
  m = jsonlite::read_json(f)
  if (package_version(m$platform) > CLOUD_R_MAX) {
    m$platform = CLOUD_R_MAX
    jsonlite::write_json(m, f, auto_unbox = TRUE, pretty = TRUE, digits = NA, null = "null")
  }
  m
}

# The app needs no database package, so a manifest that lists one means a file still names it. Nothing
#   private, no DuckDB file and no full export may be in the manifest either.
check_manifest <- function(m) {
  db = intersect(c("DBI", "duckdb"), names(m$packages))
  if (length(db)) stop("The manifest lists ", paste(db, collapse = " and "), ": a staged file still names it.", call. = FALSE)
  bad = str_subset(names(m$files), "private_|[.]duckdb|[.]gz$|mem/full|[.]Renviron")
  if (length(bad)) stop("The manifest lists files that must not be deployed: ", paste(bad, collapse = ", "), call. = FALSE)
  invisible(m)
}

stage_public <- function(to, export = PUBLIC_EXPORT, store = PUBLIC_DUCKDB) {
  if (str_starts(normalizePath(to, "/", mustWork = FALSE), fixed(normalizePath("..", "/"))))
    stop("Stage outside this repository, so the bundle can never be committed here: ", to, call. = FALSE)
  e = export_files(export, store)
  f = public_files()
  bad = f[str_detect(basename(f), "^private_")]
  if (length(bad)) stop("Private files would be staged: ", paste(bad, collapse = ", "), call. = FALSE)
  size = set_names(file.size(c(f, file.path(export, e))) / 2^20, c(f, file.path(export, e)))
  big = names(size)[size > MAX_FILE_MB]
  if (length(big)) stop("Over ", MAX_FILE_MB, " MB, which GitHub refuses: ", paste(big, collapse = ", "), call. = FALSE)
  # An older stage: its DuckDB files go (those two only) and its public export is replaced whole.
  unlink(file.path(to, c(PUBLIC_DUCKDB, paste0(PUBLIC_DUCKDB, ".gz"))))
  unlink(file.path(to, PUBLIC_EXPORT), recursive = TRUE)
  from = c(f, file.path(export, e))
  dest = c(f, file.path(PUBLIC_EXPORT, e))
  walk(unique(file.path(to, dirname(dest))), dir.create, recursive = TRUE, showWarnings = FALSE)
  ok = map2_lgl(from, file.path(to, dest), function(x, y) file.copy(x, y, overwrite = TRUE, copy.date = TRUE))
  if (!all(ok)) stop("Not copied: ", paste(from[!ok], collapse = ", "), call. = FALSE)
  file.copy("build/Dockerfile.public", file.path(to, "Dockerfile"), overwrite = TRUE)
  writeLines(SPACE_README, file.path(to, "README.md"), useBytes = TRUE)
  writeLines(c(".Renviron", ".Rhistory", "rsconnect/", "data/store/*.duckdb", "data/store/*.duckdb.gz", "data/store/mem/full/"),
             file.path(to, ".gitignore"))
  m = check_manifest(write_manifest(to))
  message(sprintf("Staged %d files and the public export (%d files, %.0f MB) in %s, with manifest.json (R %s, %d packages), Dockerfile, README.md, .gitignore.",
                  length(f), length(e), sum(size[file.path(export, e)]), to, m$platform, length(m$packages)))
}

if (sys.nframe() == 0L) {
  to = commandArgs(trailingOnly = TRUE)[1]
  if (is.na(to)) stop("Name the folder: Rscript --no-init-file build/public_bundle.R <folder outside this repository>", call. = FALSE)
  stage_public(to)
}

# The public app's files, staged in a folder outside this repository: the working tree of the
#   deploy repository Connect Cloud publishes from (README, "Deploy"), or a folder for another host.
#   Only what the app reads at run time goes: app.R, R/ (the engine's shared files with the tool's
#   own), www/ (drsvyr.css, survai.css, the chat's reflexes and the pipeline's), the vocabulary and the PUBLIC store,
#   gzipped (63 MB: GitHub refuses files over 100 MB, and the plain store is 135 MB; app.R unpacks it
#   at startup). No markdown, no catalog but the vocabulary, no full store, no private_ file, no key.
# Run from SurvAI_Expert/:  Rscript --no-init-file build/public_bundle.R D:/repos/survai-public
#   Build the public store first: SURVAI_PROFILE=public Rscript --no-init-file build/store.R public
# Writes manifest.json (rsconnect::writeManifest(), what Connect Cloud installs from), a .gitignore
#   that keeps .Renviron out, Dockerfile and README.md (for a Hugging Face Space). Rerun it after any
#   change to the app or the store, then commit and push the deploy repository.

suppressPackageStartupMessages({ library(purrr); library(stringr) })

PUBLIC_STORE <- "data/store/survai_public.duckdb"
# Connect Cloud runs R 4.0.0 to 4.6.0 (docs, checked 2026-12-10); a newer local R is written as this.
CLOUD_R_MAX <- "4.6.0"

public_files <- function()
  c("app.R", list.files("R", full.names = TRUE), list.files("www", recursive = TRUE, full.names = TRUE),
    "data/catalog/vocabulary.csv")

SPACE_README <- c(
  "---", "title: SurvAI Expert", "emoji: 📊", "colorFrom: blue", "colorTo: gray", "sdk: docker", "app_port: 7860",
  "pinned: false", "---", "",
  "Kevin Linares's AI assistant for survey methodology: answers in his voice, written by an AI model from his",
  "coursework. It can be wrong. Source: https://github.com/klinares/drsvyr (SurvAI_Expert).")

# The store, gzipped, at <to>/<PUBLIC_STORE>.gz.
gzip_store <- function(to) {
  out = file.path(to, paste0(PUBLIC_STORE, ".gz"))
  bytes = readBin(PUBLIC_STORE, "raw", n = file.size(PUBLIC_STORE))
  con = gzfile(out, "wb", compression = 6)
  writeBin(bytes, con)
  close(con)
  unlink(file.path(to, PUBLIC_STORE))   # an older stage's plain copy
  out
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

stage_public <- function(to) {
  if (!file.exists(PUBLIC_STORE)) stop(PUBLIC_STORE, " is missing: run build/store.R public first.", call. = FALSE)
  if (str_starts(normalizePath(to, "/", mustWork = FALSE), fixed(normalizePath("..", "/"))))
    stop("Stage outside this repository, so the bundle can never be committed here: ", to, call. = FALSE)
  f = public_files()
  bad = f[str_detect(basename(f), "^private_")]
  if (length(bad)) stop("Private files would be staged: ", paste(bad, collapse = ", "), call. = FALSE)
  walk(unique(file.path(to, c(dirname(f), dirname(PUBLIC_STORE)))), dir.create, recursive = TRUE, showWarnings = FALSE)
  ok = map_lgl(f, function(x) file.copy(x, file.path(to, x), overwrite = TRUE, copy.date = TRUE))
  if (!all(ok)) stop("Not copied: ", paste(f[!ok], collapse = ", "), call. = FALSE)
  gz = gzip_store(to)
  file.copy("build/Dockerfile.public", file.path(to, "Dockerfile"), overwrite = TRUE)
  writeLines(SPACE_README, file.path(to, "README.md"), useBytes = TRUE)
  writeLines(c(".Renviron", ".Rhistory", "rsconnect/", "data/store/*.duckdb"), file.path(to, ".gitignore"))
  m = write_manifest(to)
  message(sprintf("Staged %d files and the store (%.0f MB gzipped) in %s, with manifest.json (R %s, %d packages), Dockerfile, README.md, .gitignore.",
                  length(f), file.size(gz) / 2^20, to, m$platform, length(m$packages)))
}

if (sys.nframe() == 0L) {
  to = commandArgs(trailingOnly = TRUE)[1]
  if (is.na(to)) stop("Name the folder: Rscript --no-init-file build/public_bundle.R <folder outside this repository>", call. = FALSE)
  stage_public(to)
}

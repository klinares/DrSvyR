# Checks the machine before anything is built: packages, KaTeX (V8), poppler for pdftools, DuckDB with
#   array similarity and no extension, the files the build needs, and the memory export the app reads
#   (that it exists, loads and is not older than the store). No model calls, no network.
# Run from SurvAI_Expert/:  Rscript --no-init-file tests/check_env.R
#   With the argument app it checks only what the deployed app needs: its packages (no DBI, no duckdb),
#   KaTeX and a loadable memory export (mem/public when SURVAI_PROFILE is public, mem/full otherwise).
#   Rscript --no-init-file tests/check_env.R app
# Pass: the last line is "Environment ready." Each line starts "ok", "--" (optional, explained) or "FAIL".

stopifnot("Run from inside SurvAI_Expert/" = file.exists("app.R") && dir.exists("www/reflexes"))
app_only <- "app" %in% commandArgs(trailingOnly = TRUE)
need_app <- c("shiny", "bslib", "dplyr", "purrr", "stringr", "tibble", "tidyr", "commonmark",
              "ellmer", "htmltools", "httr2", "jsonlite", "katex", "V8", "rlang", "xml2", "shinychat", "S7")   # shinychat, S7: the docked chat
need <- if (app_only) need_app else c(need_app, "readr", "tidyverse", "DBI", "duckdb", "digest")
res <- list()
line <- function(status, what) { res[[length(res) + 1L]] <<- status; cat(sprintf("%-5s %s\n", status, what)) }
check <- function(what, expr) line(if (isTRUE(tryCatch(expr, error = function(e) FALSE))) "ok" else "FAIL", what)

missing <- need[!vapply(need, requireNamespace, logical(1), quietly = TRUE)]
line(if (length(missing)) "FAIL" else "ok", if (length(missing)) paste("packages missing:", paste(missing, collapse = ", ")) else
  paste(length(need), if (app_only) "packages the app needs are installed (DBI and duckdb are not needed)" else "packages installed"))
check(sprintf("ellmer %s has chat_openai_compatible() (0.4.2 or later)", tryCatch(as.character(packageVersion("ellmer")), error = function(e) "?")),
      packageVersion("ellmer") >= "0.4.2" && "chat_openai_compatible" %in% getNamespaceExports("ellmer"))
check("KaTeX renders through V8", grepl("<math", katex::katex_html("\\bar{y} = \\frac{1}{n}\\sum y_i", preview = FALSE, output = "mathml")))
if (requireNamespace("pdftools", quietly = TRUE)) {
  check(sprintf("pdftools with poppler %s", pdftools::poppler_config()$version), nzchar(pdftools::poppler_config()$version))
} else line("--", "pdftools not installed: the inbox and the Report reader skip PDFs (everything else works)")

# The memory export: loaded with the app's own loader (R/memory.R), which checks its files, sizes and row counts.
export_dir <- function(profile) file.path("data/store/mem", profile)
loads <- function(dir) {
  suppressPackageStartupMessages({ library(dplyr); library(purrr); library(stringr); library(tibble) })
  lib = new.env(parent = globalenv())
  sys.source("R/memory.R", envir = lib)
  inherits(lib$memory_store(dir), "memory_store")
}
check_export <- function(profile, store) {
  dir = export_dir(profile)
  if (!file.exists(file.path(dir, "meta.rds"))) return(line(if (app_only) "FAIL" else "--", sprintf("no memory export in %s: it is made by build/store.R%s",
                                                       dir, if (profile == "public") " public export" else " export")))
  check(sprintf("the memory export %s loads", dir), loads(dir))
  if (!app_only && file.exists(store) && file.mtime(file.path(dir, "meta.rds")) < file.mtime(store))
    line("--", sprintf("%s is older than %s: export it again with build/store.R%s export", dir, store, if (profile == "public") " public" else ""))
}

if (app_only) {
  check_export(if (identical(tolower(trimws(Sys.getenv("SURVAI_PROFILE"))), "public")) "public" else "full", "")
} else {
  check("DuckDB opens with extensions turned off, and array_cosine_similarity works", local({
    con = DBI::dbConnect(duckdb::duckdb(allow_extensions = FALSE, shared_home = FALSE))
    on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
    s = DBI::dbGetQuery(con, "SELECT array_cosine_similarity([1, 0, 0]::FLOAT[3], [1, 0, 0]::FLOAT[3]) AS s")$s
    abs(s - 1) < 1e-6
  }))
  check(sprintf("the library's text is here: %d markdown files, the catalog and the manifest",
                length(list.files("data/markdown", "[.]md$"))),
        length(list.files("data/markdown", "[.]md$")) > 0 && all(file.exists(file.path("data/catalog", c("manifest.csv", "passages.csv", "formulas.csv", "code.csv", "vocabulary.csv")))))
  line(if (file.exists("data/store/survai.duckdb")) "ok" else "--",
       if (file.exists("data/store/survai.duckdb")) "the store is built" else "no store yet: build it with build/store.R (set-up step 4)")
  check_export("full", "data/store/survai.duckdb")
  if (file.exists("data/store/survai_public.duckdb") || file.exists(file.path(export_dir("public"), "meta.rds")))
    check_export("public", "data/store/survai_public.duckdb")
}
if (any(res == "FAIL")) stop("Not ready: fix the FAIL lines above.", call. = FALSE)
cat("Environment ready.\n")

# Checks the machine before anything is built: packages, KaTeX (V8), poppler for pdftools, DuckDB with
#   array similarity and no extension, and the files the build needs. No model calls, no network.
# Run from SurvAI_Expert/:  Rscript --no-init-file tests/check_env.R
# Pass: the last line is "Environment ready." Each line starts "ok", "--" (optional, explained) or "FAIL".

stopifnot("Run from inside SurvAI_Expert/" = file.exists("app.R") && dir.exists("www/reflexes"))
need <- c("shiny", "bslib", "dplyr", "purrr", "stringr", "tibble", "tidyr", "readr", "tidyverse", "DBI", "duckdb", "commonmark",
          "ellmer", "htmltools", "httr2", "jsonlite", "katex", "V8", "xml2", "digest")
res <- list()
line <- function(status, what) { res[[length(res) + 1L]] <<- status; cat(sprintf("%-5s %s\n", status, what)) }
check <- function(what, expr) line(if (isTRUE(tryCatch(expr, error = function(e) FALSE))) "ok" else "FAIL", what)

missing <- need[!vapply(need, requireNamespace, logical(1), quietly = TRUE)]
line(if (length(missing)) "FAIL" else "ok", if (length(missing)) paste("packages missing:", paste(missing, collapse = ", ")) else
  paste(length(need), "packages installed"))
check(sprintf("ellmer %s has chat_openai_compatible() (0.4.2 or later)", tryCatch(as.character(packageVersion("ellmer")), error = function(e) "?")),
      packageVersion("ellmer") >= "0.4.2" && "chat_openai_compatible" %in% getNamespaceExports("ellmer"))
check("KaTeX renders through V8", grepl("<math", katex::katex_html("\\bar{y} = \\frac{1}{n}\\sum y_i", preview = FALSE, output = "mathml")))
line(if (requireNamespace("shinychat", quietly = TRUE)) "ok" else "--",
     if (requireNamespace("shinychat", quietly = TRUE)) sprintf("shinychat %s (the public profile's chat)", packageVersion("shinychat"))
     else "shinychat not installed: needed only under the public profile (SURVAI_PROFILE=public)")
if (requireNamespace("pdftools", quietly = TRUE)) {
  check(sprintf("pdftools with poppler %s", pdftools::poppler_config()$version), nzchar(pdftools::poppler_config()$version))
} else line("--", "pdftools not installed: the inbox and the Report reader skip PDFs (everything else works)")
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
if (any(res == "FAIL")) stop("Not ready: fix the FAIL lines above.", call. = FALSE)
cat("Environment ready.\n")

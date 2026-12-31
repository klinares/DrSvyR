# The one command, from inside store/:  Rscript --no-init-file tests/run_all.R
# Runs every store test in order, one Rscript process each, one after another; prints one line each and
#   exits 1 if any fails. No model call. Then two checks of the published numbers: eval_sections.R gives
#   the committed eval_sections.csv again, and the numbers block of README.md is that file's.
# With a folder as argument, only the test_*.R files of that folder run (still from store/).

suppressPackageStartupMessages({ library(purrr) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("tests/eval_sections.R")   # definitions only here

# Build order: the build against its catalog, themes, sections, the full export, search, gold labels.
ORDER <- paste0("test_", c("build", "themes", "sections", "full", "search", "gold_sections"), ".R")
RSCRIPT <- file.path(R.home("bin"), "Rscript")

# Runs one script. ok: exit status 0, the line "All checks passed.", and then() true.
run_one <- function(name, script, args = character(), then = function() TRUE) {
  log = tempfile(fileext = ".log")
  t0 = proc.time()[["elapsed"]]
  status = if (file.exists(script))
    system2(RSCRIPT, c("--no-init-file", shQuote(script), shQuote(args)), stdout = log, stderr = log) else 127L
  lines = if (file.exists(log)) readLines(log, warn = FALSE) else character()
  ok = status == 0 && "All checks passed." %in% lines && isTRUE(then())
  why = if (ok) "" else {
    hit = grep("FAILED|^Error", lines)
    paste0("  | ", if (!file.exists(script)) "the file is missing"
                   else if (length(hit)) paste(trimws(lines[hit[1]:min(length(lines), hit[1] + 1L)]), collapse = " ")
                   else if (status != 0) paste("exit status", status)
                   else "the check after the script did not hold")
  }
  report(name, ok, sprintf("%.0f s%s", proc.time()[["elapsed"]] - t0, why))
}

# What a test reads that the build does not make: the ragnar trial stores (build/library_store.R slice,
#   then all: no model) and, for the last, the pieces' vectors (build/library_vectors.R all, which needs
#   the e5 vectors of the pieces in cache/build/e5_large_v2). A test whose file is not there is skipped
#   and said so; it is not counted as passed.
NEEDS <- c("test_library_app.R" = "library/slice/passages.duckdb", "test_library_tools.R" = "library/slice/passages.duckdb",
           "test_library_vectors.R" = "library/all/vectors.duckdb")
skipped <- function(test) test %in% names(NEEDS) && !file.exists(NEEDS[[test]])

report <- function(name, ok, note = "") {
  cat(sprintf("%s  %-28s %s\n", if (ok) "PASS" else "FAIL", name, note))
  ok
}

# The lines as one string with single spaces.
one_line <- function(x) gsub("[[:space:]]+", " ", paste(x, collapse = " "))

run_all <- function(args = commandArgs(trailingOnly = TRUE)) {
  dir = if (length(args)) args[1] else "tests"
  here = list.files(dir, pattern = "^test_.*[.]R$")
  tests = if (length(args)) c(intersect(ORDER, here), setdiff(here, ORDER)) else c(ORDER, setdiff(here, ORDER))
  skip = keep(tests, skipped)
  walk(skip, function(t) cat(sprintf("SKIP  %-28s %s is not there (BUILD.md, step 2)\n", t, NEEDS[[t]])))
  tests = setdiff(tests, skip)
  results = map_lgl(tests, function(t) run_one(t, file.path(dir, t)))
  if (!length(tests)) results = report(dir, FALSE, "no test_*.R in this folder")

  if (!length(args)) {
    fresh = tempfile(fileext = ".csv")
    same = function() file.exists(EVAL_CSV) && identical(readLines(fresh), readLines(EVAL_CSV))
    results = c(results, run_one("eval_sections.R = its csv", "tests/eval_sections.R", fresh, same))
    readme = file.exists(README) && file.exists(EVAL_CSV) &&
      identical(readme_now(), readme_block()) &&
      grepl(SMALL_SENTENCE, one_line(readLines(README, encoding = "UTF-8")), fixed = TRUE)   # the text wraps
    results = c(results, report("README.md = eval csv", readme,
                                if (readme) "" else "the numbers block or the small-comparison sentence differs"))
  }
  cat(sprintf("%d of %d passed%s.\n", sum(results), length(results), if (length(skip)) sprintf(", %d skipped", length(skip)) else ""))
  all(results)
}

if (sys.nframe() == 0L) quit(status = if (run_all()) 0L else 1L)

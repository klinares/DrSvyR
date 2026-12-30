# The one command, from inside SurvAI/:  Rscript --no-init-file tests/run_all.R
# Runs tests/smoke.R and every tests/test_*.R, one Rscript process each, several at a time; prints one
#   line each and exits 1 if any fails. No model call.
# Arguments: file names to run only those (test_find.R smoke.R), and --workers=N (default 8; 1 runs
#   them one after another). The longest files start first, so the whole run takes about as long as
#   the longest one.

suppressPackageStartupMessages({ library(purrr) })
stopifnot("run from inside SurvAI/" = basename(getwd()) == "SurvAI")

RSCRIPT <- file.path(R.home("bin"), "Rscript")
# Longest first (seconds on a quiet machine, to order the start only; a file not named here starts last).
SLOW_FIRST <- c("test_run.R", "smoke.R", "test_app_fields.R", "test_score.R", "test_faults.R")

args <- commandArgs(trailingOnly = TRUE)
workers_arg <- grep("^--workers=", args, value = TRUE)
workers <- if (length(workers_arg)) as.integer(sub("^--workers=", "", workers_arg[1])) else 8L
named <- setdiff(args, workers_arg)
every <- c("smoke.R", sort(list.files("tests", pattern = "^test_.*[.]R$"), method = "radix"))
unknown <- setdiff(named, every)
if (length(unknown)) stop("Not a test file in tests/: ", paste(unknown, collapse = ", "), call. = FALSE)
scripts <- if (length(named)) intersect(every, named) else every
scripts <- c(intersect(SLOW_FIRST, scripts), setdiff(scripts, SLOW_FIRST))

# Runs one file in its own process. ok: exit status 0. Returns the line to print.
run_one <- function(script, rscript) {
  log = tempfile(fileext = ".log")
  t0 = proc.time()[["elapsed"]]
  status = system2(rscript, c("--no-init-file", shQuote(file.path("tests", script))), stdout = log, stderr = log)
  lines = if (file.exists(log)) readLines(log, warn = FALSE) else character()
  unlink(log)
  hit = grep("FAILED|^Error", lines)
  why = if (status == 0) "" else paste0("  | ", if (length(hit)) {
    paste(trimws(lines[hit[1]:min(length(lines), hit[1] + 1L)]), collapse = " ")
  } else {
    paste("exit status", status)
  })
  list(script = script, ok = status == 0,
       line = sprintf("%s  %-28s %.0f s%s", if (status == 0) "PASS" else "FAIL", script, proc.time()[["elapsed"]] - t0, why))
}

# smoke.R runs test_app_fields.R and the contract itself when it is run alone; here they run once.
Sys.setenv(SURVAI_RUN_ALL = "1")
t0 <- proc.time()[["elapsed"]]
n <- max(1L, min(workers, length(scripts)))
# Several at a time: a cluster of plain R processes, each handing its next file to Rscript.
run_many <- function(scripts, n) {
  cluster = parallel::makePSOCKcluster(n)
  on.exit(parallel::stopCluster(cluster), add = TRUE)
  parallel::clusterApplyLB(cluster, scripts, run_one, rscript = RSCRIPT)
}
results <- if (n == 1L) map(scripts, run_one, rscript = RSCRIPT) else run_many(scripts, n)
walk(results, function(r) cat(r$line, "\n", sep = ""))
failed <- map_chr(discard(results, "ok"), "script")
cat(sprintf("%d of %d test files passed, in %.0f s with %d at a time.%s\n", length(scripts) - length(failed), length(scripts),
            proc.time()[["elapsed"]] - t0, n, if (length(failed)) paste0(" Failed: ", paste(failed, collapse = ", "), ".") else ""))
if (length(failed)) quit(status = 1L)

# make.R: the one command that builds the store the tools read, from inside store/:
#   Rscript --no-init-file build/make.R
# It runs, one process each and in this order, stopping at the first that fails:
#   1. build/build_v2.R        export_v2/base and export_v2/full from markdown_v2/ and catalog_v2/, by marker;
#                              stops when a text no longer has the hash the catalog records
#   2. tests/test_build_v2.R   the export against the catalog
#   3. tests/test_export_e5.R  whether export_v2_e5/full (the same tables with e5 vectors, which the app's
#                              copy is made from) still holds the tables just built
# No model, no key, no embedding. When step 3 says the vectors' export is behind, the texts changed: this
# file then prints the three commands that make the vectors again on this machine, and does not run them
# (they take hours on a processor, and build/export_e5.R never writes over an export that is there).
# build/build.R still builds the first store (export/), which some tests read; it is not part of this.

suppressPackageStartupMessages(library(purrr))
stopifnot("run from inside store/" = basename(getwd()) == "store")

RSCRIPT <- file.path(R.home("bin"), "Rscript")
STEPS <- c("build/build_v2.R", "tests/test_build_v2.R", "tests/test_export_e5.R")
E5_AGAIN <- c("The export with vectors is behind the store just built. To make it again, from inside store/:",
              "  move export_v2_e5/full aside (it is never written over)",
              "  Rscript --no-init-file build/export_e5.R texts",
              "  python build/embed_e5_local.py cache/build/e5_large_v2/store.csv cache/build/e5_large_v2/store passage",
              "  Rscript --no-init-file build/export_e5.R",
              "Then, from inside SurvAI/:  Rscript --no-init-file build/copy_store.R")

# Runs one script; TRUE when its exit status is 0. Its last lines are shown when it fails.
make_step <- function(script) {
  log = tempfile(fileext = ".log")
  t0 = proc.time()[["elapsed"]]
  status = system2(RSCRIPT, c("--no-init-file", shQuote(script)), stdout = log, stderr = log)
  lines = readLines(log, warn = FALSE)
  unlink(log)
  cat(sprintf("%s  %-26s %.0f s\n", if (status == 0) "DONE" else "STOP", script, proc.time()[["elapsed"]] - t0))
  if (status != 0) cat(paste0("      ", utils::tail(lines[nzchar(lines)], 4L)), sep = "\n")
  status == 0
}

# Each step runs only when every step before it held.
held <- accumulate(STEPS, function(before, script) before && make_step(script), .init = TRUE)[-1]
if (all(held)) {
  cat("The store is built and the export with vectors holds the same tables.\n")
} else if (all(held[1:2])) {
  cat(E5_AGAIN, sep = "\n")
  quit(status = 1L)
} else {
  quit(status = 1L)
}

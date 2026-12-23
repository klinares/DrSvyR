# Planted wrong designs, scored by R. No model is called. From inside Surv_estimatoR/:
#   Rscript --no-init-file tests/run_faults.R [--out <folder>]
# Prints the tables and writes fault_table.csv, fault_totals.csv, match_power.csv,
# match_power_totals.csv, one_figure.csv and one_figure_totals.csv to the folder
# (default: a temporary one).
source("tests/load.R")
source("tests/faults.R")

local({
  args <- commandArgs(trailingOnly = TRUE)
  at <- match("--out", args)
  out <- if (is.na(at)) tempdir() else args[at + 1L]
  if (is.na(out)) stop("--out needs a folder.", call. = FALSE)
  dir.create(out, showWarnings = FALSE, recursive = TRUE)

  cases <- fault_read_cases()
  cache <- new.env()
  table <- fault_table(cases, cache = cache)
  power <- match_power_table(cases, cache = cache)
  one <- fault_one_figure(cases, cache = cache)
  fault_print(table)
  fault_print_one(one)
  fault_print_power(power)

  files <- list(fault_table = table, fault_totals = fault_totals(table), match_power = power,
                match_power_totals = fault_power_totals(power), one_figure = one,
                one_figure_totals = fault_one_totals(one))
  iwalk(files, function(x, name) {
    utils::write.csv(x, file.path(out, paste0(name, ".csv")), row.names = FALSE)
  })
  cat("\nCSV files written to", out, "\n")
})

# load.R: what every test starts with. Run from inside Surv_estimatoR/:
#   source("tests/load.R")

local({
  side <- "C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix"
  if (dir.exists(side)) .libPaths(c(side, .libPaths()))
})

suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
  library(dplyr)
  library(purrr)
  library(stringr)
  library(tibble)
})

invisible(lapply(sort(list.files("R", pattern = "[.]R$", full.names = TRUE), method = "radix"),
                 sys.source, envir = globalenv()))

ok <- function(label, cond) {
  if (!isTRUE(cond)) stop("FAILED: ", label, call. = FALSE)
  cat("ok ", label, "\n")
}

ok_error <- function(label, expr, pattern) {
  message <- tryCatch({
    expr
    NULL
  }, error = function(e) conditionMessage(e))
  ok(label, !is.null(message) && grepl(pattern, message))
}

# The NHANES course file is read where it lies and never copied here.
nhanes_path <- function() {
  path <- Sys.getenv("EST_NHANES",
    "D:/repos/UMD_JPSM_coursework/complex_sample_data_SURV701/final/nhanes_2015_2016.sas7bdat")
  if (file.exists(path)) return(path)
  cat("SKIPPED: no NHANES file\n")
  NULL
}

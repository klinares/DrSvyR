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

# Every test reads the app's own copy of the library, unless EST_STORE_DIR names a folder.
if (!nzchar(Sys.getenv("EST_STORE_DIR")) && !file.exists("data/store/files.csv")) {
  stop("Run build/copy_store.R once: the tests read data/store.", call. = FALSE)
}

invisible(lapply(sort(list.files("R", pattern = "[.]R$", full.names = TRUE), method = "radix"),
                 sys.source, envir = globalenv()))

# The settings, as app.R sets them, then APP_LLM from the profile. The search is by words and nothing
# is re-ranked.
invisible(lapply(Filter(function(e) is.call(e) && identical(e[[1]], as.name("<-")) && is.symbol(e[[2]]) &&
                          as.character(e[[2]]) %in% c("MODEL_PROFILES", "MODEL_PROFILE", "STORE_VERSION",
                                                      "RETRIEVAL_MODE", "RERANK", "AGENT_MAX_SEARCHES",
                                                      "AGENT_MAX_SECONDS", "AGENT_MAX_USD", "AGENT_MAX_TOKENS",
                                                      "EMBED_PER_MINUTE", "SHOW_SOURCES", "CALLS_PER_WINDOW",
                                                      "CALLS_WINDOW_HOURS", "CALLS_PER_DAY", "PIPELINE_DIR"),
                        as.list(parse("app.R"))), eval, envir = globalenv()))
assign("APP_LLM", profile_chat_llm(MODEL_PROFILE), envir = globalenv())
invisible(list2env(list(RETRIEVAL_MODE = "keyword", RERANK = FALSE), envir = globalenv()))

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

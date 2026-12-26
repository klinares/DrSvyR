# load.R: what the skill and role tests start with. Run from inside QuestionR/:
#   source("tests/load.R")

local({
  side <- "C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix"
  if (dir.exists(side)) .libPaths(c(side, .libPaths()))
})

stopifnot("Run from inside QuestionR/" = file.exists("app.R") && dir.exists("www/reviewer"))

suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
})

invisible(lapply(sort(list.files("R", pattern = "[.]R$", full.names = TRUE), method = "radix"),
                 sys.source, envir = globalenv()))

# The settings, as app.R sets them.
invisible(lapply(Filter(function(e) is.call(e) && identical(e[[1]], as.name("<-")) && is.symbol(e[[2]]) &&
                          grepl("^APP_", as.character(e[[2]])) && !identical(as.character(e[[2]]), "APP_MODEL"),
                        as.list(parse("app.R", keep.source = FALSE))),
                 function(e) if (!"APP_LLM" %in% all.names(e)) eval(e, envir = globalenv())))
assign("APP_MODEL", questionr_model(APP_LLM, APP_CALLS), envir = globalenv())

ok <- function(label, cond) {
  if (!isTRUE(cond)) stop("FAIL: ", label, call. = FALSE)
  .checks$n <- .checks$n + 1L
  cat("ok  ", label, "\n", sep = "")
}
.checks <- new.env()
.checks$n <- 0L
done <- function() cat("All", .checks$n, "checks passed.\n")

ok_error <- function(label, expr, pattern) {
  message <- tryCatch({
    expr
    NULL
  }, error = function(e) conditionMessage(e))
  ok(label, !is.null(message) && grepl(pattern, message))
}

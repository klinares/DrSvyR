p <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/commons_dict/"
out <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/ver_commons_demo/"
file.copy(paste0(p, c("apistrat.parquet", "data-dict.yaml", "apistrat.sav")), out, overwrite = TRUE); setwd(out)
r <- \(...) tryCatch({x <- datadict::dd_run(c(...)); cat("\n$", c(...), "status", x$status, "\n", substr(x$stdout, 1, 1800), x$stderr)}, error = \(e) cat("\n$", c(...), "\nERR", substr(conditionMessage(e), 1, 900), "\n"))
r("--version"); r("draft", "--help"); r("draft", "apistrat.parquet"); r("draft", "apistrat.sav"); r("validate-spec", "data-dict.yaml"); r("validate-data", "data-dict.yaml")

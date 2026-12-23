setwd("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/ver_commons_demo")
r <- \(...) { cat("\n$", c(...), "\n"); tryCatch({x <- datadict::dd_run(c(...), echo = TRUE); str(x, nchar.max = 300)}, error = \(e) cat("ERR", substr(conditionMessage(e), 1, 500), "\n")) }
r("draft", "-o", "-", "apistrat.sav"); r("draft", "-o", "-", "apistrat.parquet")

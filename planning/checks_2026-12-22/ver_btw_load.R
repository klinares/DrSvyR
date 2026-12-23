options(width=180); S <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad"
Sys.setenv(RSTUDIO_PANDOC="C:/Program Files/Quarto/bin/tools", BTW_HISTORY_RETENTION_DAYS="")
suppressWarnings(suppressMessages(pkgload::load_all(file.path(S,"ver_btw_src"), export_all=FALSE, helpers=FALSE, attach_testthat=FALSE, quiet=TRUE)))
nm <- \(x) unname(purrr::map_chr(x, \(t) t@name)); msg <- \(e) tryCatch(e, error=\(c) paste("ERROR:", conditionMessage(c)))

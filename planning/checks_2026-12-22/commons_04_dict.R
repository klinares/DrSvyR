sc <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/commons_dict"
dir.create(sc, showWarnings = FALSE)
cat("nanoparquet:", requireNamespace("nanoparquet", quietly = TRUE), "arrow:", requireNamespace("arrow", quietly = TRUE), "\n")
suppressPackageStartupMessages(library(survey))
data(api, package = "survey")
# SPSS round trip with variable + value labels
d <- apistrat[, c("cds", "stype", "api00", "enroll", "pw", "fpc")]
d$stype_c <- haven::labelled(as.integer(factor(d$stype, levels = c("E","H","M"))),
  labels = c(Elementary = 1L, High = 2L, Middle = 3L), label = "School type")
d$stype <- NULL
attr(d$api00, "label") <- "API score in 2000"
attr(d$pw, "label") <- "Sampling weight"
haven::write_sav(d, file.path(sc, "apistrat.sav"))
s <- haven::read_sav(file.path(sc, "apistrat.sav"))
str(s$stype_c); str(attr(s$api00, "label"))
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
DBI::dbWriteTable(con, "a", as.data.frame(haven::zap_labels(s)))
DBI::dbExecute(con, sprintf("COPY a TO '%s' (FORMAT parquet)", file.path(sc, "apistrat.parquet")))
DBI::dbDisconnect(con, shutdown = TRUE)

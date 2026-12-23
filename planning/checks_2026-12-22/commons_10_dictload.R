sc <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/commons_dict"
options(commons.context_cache = file.path(sc, "context_cache"), width = 110)
suppressPackageStartupMessages(library(commons))
utils::assignInNamespace("tool_result", function(value, title, ...) ellmer::ContentToolResult(value = value), "commons")  # in-memory stub: shinychat cannot load
s <- haven::read_sav(file.path(sc, "apistrat.sav"))
`%|%` <- function(a, b) if (is.null(a)) b else a
column_entry <- function(x, name) {
  labs <- attr(x, "labels", exact = TRUE); lab <- attr(x, "label", exact = TRUE)
  base <- list(name = name, label = lab, description = lab)
  extra <- if (!is.null(labs)) {
    list(type = "enum", values = as.list(rlang::set_names(names(labs), as.character(unname(labs)))))
  } else if (is.numeric(x)) {
    list(type = "number(quantity)", range = as.numeric(range(x, na.rm = TRUE)))
  } else {
    list(type = "string", examples = as.list(utils::head(unique(x), 3)))
  }
  purrr::compact(c(base, extra))
}
dict <- list(`$version` = "0.1.0", `$learn_more` = "https://data-dict.tidyverse.org/",
  description = "California API sample (survey::api apistrat).",
  details = "Stratified sample; design: strata = stype, weights = pw, fpc = fpc.",
  tables = list(list(name = "apistrat", description = "One row per sampled school.",
    source = list(parquet = "apistrat.parquet"),
    columns = unname(purrr::imap(as.list(s), column_entry)))),
  glossary = list(`design effect` = "Variance under the design divided by variance under simple random sampling."))
path <- file.path(sc, "data-dict.yaml"); yaml::write_yaml(dict, path)
cat(readLines(path), sep = "\n")
dd <- commons:::data_dictionary(path)
src <- suppressMessages(data_source(apistrat = as.data.frame(haven::zap_labels(s)), dictionary = path))
cm <- commons(data_sources = list(schools = src))
cat("\n===== describe\n"); print(cm$describe("apistrat"))
cat("\n===== context\n"); print(cm$context("how is the sample stratified"))
cat("\n===== cache files\n"); print(list.files(file.path(sc, "context_cache"), recursive = TRUE))
cat("\n===== duckdb threads in data source\n"); print(cm$run_sql("select current_setting('threads') as threads"))
cat("\n===== non-atomic formats\n")
suppressPackageStartupMessages(library(survey)); data(api, package = "survey")
d <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
print(commons:::format_measure_value(svymean(~api00, d)))
print(commons:::format_measure_value(svyciprop(~I(api00 > 650), d)))
print(commons:::format_measure_value(svytotal(~enroll, d)))

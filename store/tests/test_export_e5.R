# Run from inside store/, after build/export_e5.R:  Rscript --no-init-file tests/test_export_e5.R
# The e5 export (export_v2_e5/full): the tables of export_v2/full unchanged, one vector for each passage,
#   formula group and usable code block, the embedding setting on record, no key, and the current search
#   reading it. No model, no key, no network. Prints counts and ids, never passage text.

suppressPackageStartupMessages(library(tidyverse))
stopifnot("run from inside store/" = basename(getwd()) == "store")
walk(c("R/retrieve.R", "R/memory.R", "R/embed.R"), source)
MODEL_PROFILE <- "test"; RETRIEVAL_MODE <- "keyword"; RERANK <- FALSE
ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)
FROM <- "export_v2/full"; TO <- "export_v2_e5/full"

tables <- setdiff(list.files(FROM), "meta.rds")
check(all(map_lgl(tables, function(f) identical(unname(tools::md5sum(file.path(FROM, f))), unname(tools::md5sum(file.path(TO, f)))))),
      length(tables), " tables are byte for byte those of ", FROM)
m <- readRDS(file.path(TO, "meta.rds")); m0 <- readRDS(file.path(FROM, "meta.rds"))
check(identical(m$version, m0$version) && is.null(m0$dimensions), "the store version is the same; ", FROM, " itself still has no vectors")
check(m$model == "intfloat/e5-large-v2" && m$dimensions == 1024L && m$embedding$query_prefix == "query: " && m$embedding$passage_prefix == "passage: " && m$embedding$max_tokens == 512L,
      "meta.rds records the model, 1,024 dimensions, both prefixes and the 512-token limit")
check(!str_detect(paste(capture.output(str(m)), collapse = " "), regex("https?://|api[_-]?key|bearer|sk-[a-z]", ignore_case = TRUE)), "meta.rds holds no endpoint and no key")

s <- memory_store(TO)
n <- map_int(s$vec, function(v) length(v$ids))
check(n[["passage_vec"]] == nrow(s$t$passages) && n[["code_vec"]] == sum(s$t$code$usable) && n[["formula_vec"]] == n_distinct(s$t$formulas$group_id),
      "one vector per passage (", n[["passage_vec"]], "), formula group (", n[["formula_vec"]], ") and usable code block (", n[["code_vec"]], ")")
check(all(map_lgl(s$vec, function(v) all(dim(v$m) == c(1024L, length(v$ids))) && all(abs(colSums(v$m^2) - 1) < 1e-3) && !is.unsorted(v$ids, strictly = TRUE))),
      "every vector has 1,024 numbers and length 1; ids are in order, none twice")
check(identical(s$vec$passage_vec$ids, sort(s$t$passages$passage_id, method = "radix")), "the passage vectors are for exactly the passages of the export")
check(identical(store_vectors(s)[c("model", "query_prefix")], list(model = "intfloat/e5-large-v2", query_prefix = "query: ")),
      "the search reads the model and the question prefix from the store")
near <- mem_nearest(s, "passage_vec", s$vec$passage_vec$m[, 1], 3L, FALSE)
check(near$id[1] == s$vec$passage_vec$ids[1], "a passage's own vector finds that passage first")
k <- search_library(s, "ratio estimator variance", k = c(passages = 5L, formulas = 2L, code = 2L), mode = "hybrid", rerank = FALSE, key = "", profile = "test")
check(k$mode == "keyword" && nrow(k$passages) == 5L, "with no embedding model set the current search still answers, by keyword")

sc <- read_csv("tests/score_export_e5.csv", show_col_types = FALSE)
kw <- sc[sc$search == "keyword (the app today)", ]; hy <- sc[sc$search == "hybrid, the app's weights", ]
check(all(abs(unlist(hy[c("hit1", "hit5", "hit10")]) - unlist(kw[c("hit1", "hit5", "hit10")])) <= 0.03),
      sprintf("on the gold questions the app's hybrid with e5 is within 0.03 of keyword (%.3f / %.3f / %.3f against %.3f / %.3f / %.3f)", hy$hit1, hy$hit5, hy$hit10, kw$hit1, kw$hit5, kw$hit10))
message("All checks passed.")

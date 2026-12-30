# Run from inside store/, after build/library_vectors.R all:
#   Rscript --no-init-file tests/test_library_vectors.R           no model: questions' vectors are read from the build's files
#   Rscript --no-init-file tests/test_library_vectors.R local     also loads e5-large-v2 on this machine (about a minute)
# The pieces with their vectors (library/all/vectors.duckdb), what the store records about the embedding,
#   that no key or endpoint is saved, and the tools' search with and without an embedder.
# No paid call, no key, no network. Prints counts and ids, never passage text.

suppressPackageStartupMessages({ library(tidyverse); library(DBI) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
walk(c("R/library_tools.R", "R/library_embed.R"), source)

ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)

DIR <- "library/all"; STEM <- "cache/build/e5_large_v2"
options(survey_library.embed_query = NULL)
lib <- lib_open(DIR)

# ---- what the store holds and records -----------------------------------------------------------------------
n <- dbGetQuery(lib$vec@con, "select count(*) n, count(distinct pid) p, count(distinct doc) d from chunks")
pc <- dbConnect(duckdb::duckdb(), file.path(DIR, "pieces.duckdb"), read_only = TRUE)
pieces <- dbGetQuery(pc, "select count(*) n, count(distinct doc) d from chunks")
dbDisconnect(pc, shutdown = TRUE)
check(n$n == pieces$n && n$d == pieces$d, n$n, " pieces of ", n$d, " documents, each with a vector")
e <- dbReadTable(lib$vec@con, "lib_embed")
check(e$embed_model == LIB_EMBED_MODEL && e$embed_dimensions == 1024L && e$query_prefix == "query: " && e$passage_prefix == "passage: " && e$max_tokens == 512L,
      "the vector store records the model, 1,024 dimensions, both prefixes and the 512-token limit")
m <- lib$t$meta
check(m$embed_model == e$embed_model && m$embed_dimensions == e$embed_dimensions && m$query_prefix == e$query_prefix && m$passage_prefix == e$passage_prefix,
      "the passage store's lib_meta records the same setting")
len <- dbGetQuery(lib$vec@con, "select min(array_inner_product(embedding, embedding)) lo, max(array_inner_product(embedding, embedding)) hi, min(len(embedding::FLOAT[])) d from embeddings")
check(len$d == 1024L && abs(len$lo - 1) < 1e-3 && abs(len$hi - 1) < 1e-3, "every vector has 1,024 numbers and length 1")

# ---- no key, no endpoint ------------------------------------------------------------------------------------
fn <- paste(deparse(lib$vec@embed), collapse = "\n")
check(str_detect(fn, "survey_library.embed_query") && !str_detect(fn, regex("http|key|token|bearer|sk-|Sys.getenv|httr", ignore_case = TRUE)),
      "the saved embed function only looks up an option: no key, endpoint or environment variable in it")
check(identical(environment(lib$vec@embed), baseenv()) || !length(ls(environment(lib$vec@embed), all.names = TRUE)), "it carries no saved values with it")
meta_text <- paste(unlist(map(dbListTables(lib$vec@con) |> keep(function(t) t %in% c("metadata", "lib_embed")), function(t) map_chr(keep(dbReadTable(lib$vec@con, t), function(x) !is.list(x)), function(x) paste(format(x), collapse = " ")))), collapse = " ")
check(!str_detect(meta_text, regex("https?://|api[_-]?key|bearer|sk-[a-z]", ignore_case = TRUE)), "the store's own settings tables hold no endpoint or key")

# ---- search without an embedder -----------------------------------------------------------------------------
qs <- read_csv(file.path(STEM, "questions.csv"), col_types = "ic", progress = FALSE)
qm <- jsonlite::fromJSON(file.path(STEM, "questions.json"))
qv <- matrix(readBin(file.path(STEM, "questions.f32"), "numeric", n = qm$rows * 1024L, size = 4L), ncol = 1024L, byrow = TRUE)
check(qm$prefix == "query: " && nrow(qv) == nrow(qs), nrow(qs), " questions have a vector made with the query prefix")
ask <- head(qs$text, 25)
ids <- function(r) r$rows$id
kw <- map(ask, function(q) ids(lib_search(lib, q)))
check(!lib_has_vectors(lib) && all(lengths(kw) > 0), "with no embedder set the search is by keyword and answers all ", length(ask), " questions")
check(inherits(tryCatch(lib$vec@embed("x"), error = function(e) e), "error"), "the saved embed function stops with a plain sentence when no embedder is set")

# ---- search with an embedder (vectors read from file: no model) ---------------------------------------------
recorded <- function(x) { i = match(x, map_chr(qs$text, lib_one_string, "q")); stopifnot(!anyNA(i)); qv[i, , drop = FALSE] }   # the tools tidy and shorten a question before it is searched
options(survey_library.embed_query = recorded)
warned <- 0L
hy <- withCallingHandlers(map(ask, function(q) ids(lib_search(lib, q))), warning = function(c) warned <<- warned + 1L)
check(lib_has_vectors(lib) && all(lengths(hy) > 0) && warned == 0L, "with an embedder set the search joins keyword and vector lists")
changed <- sum(!map2_lgl(kw, hy, identical))
check(changed > 0, "the vectors change the sections returned for ", changed, " of ", length(ask), " questions")
near <- ragnar::ragnar_retrieve_vss(lib$vec, ask[1], top_k = 5L)
check(nrow(near) == 5L && all(near$pid %in% lib$t$passages$pid), "the vector search returns pieces whose passage ids are in the passage store")

options(survey_library.embed_query = function(x) stop("the endpoint is down"))
w <- NULL
down <- withCallingHandlers(ids(lib_search(lib, ask[1])), warning = function(c) { w <<- conditionMessage(c); invokeRestart("muffleWarning") })
check(identical(down, kw[[1]]) && str_detect(w, "keyword search used"), "when the embedder fails the keyword answer stands and a warning says so")

# ---- the question embedder for this machine -----------------------------------------------------------------
if ("local" %in% commandArgs(trailingOnly = TRUE)) {
  f <- lib_embed_local()
  v <- f(ask[1:3])
  cs <- rowSums(v * qv[1:3, ])
  check(all(dim(v) == c(3L, 1024L)) && all(cs > 0.9999), "lib_embed_local() gives the build's own vectors for the same questions (cosine ", paste(sprintf("%.5f", cs), collapse = ", "), ")")
  options(survey_library.embed_query = f)
  live <- ids(lib_search(lib, ask[1]))
  check(identical(live, hy[[1]]), "a search with the local embedder returns the same sections as with the recorded vector")
} else message("--  lib_embed_local() not run: add the argument local")

options(survey_library.embed_query = NULL)
lib_close(lib)
message("All checks passed.")

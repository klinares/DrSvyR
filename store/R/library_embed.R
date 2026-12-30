# library_embed.R: how a question becomes a vector for the library's vector search.
# The store never holds a key or an endpoint. Its saved embed function only looks up the option
#   survey_library.embed_query: a function that takes a character vector of questions and returns a
#   matrix with one row each, made by the model named in the store's lib_meta (embed_model), with the
#   query prefix recorded there already applied. With no such option the tools search by keyword only.
#
#   options(survey_library.embed_query = lib_embed_local())           # this machine, no key, no network
#   options(survey_library.embed_query = function(x) <work's e5 call on paste0("query: ", x)>)
#
# lib_embed_local(): intfloat/e5-large-v2 run on this machine by build/embed_e5_local.py, started as its
#   own Python process for each call (Python with torch and transformers; the model files must already be
#   in the Hugging Face cache, nothing is downloaded). The rule is the model card's: prefix, 512 tokens at
#   most, mean of the last hidden states over the tokens, normalised. Each call loads the model again
#   (some seconds): it is for trials at home, not for the server. It does not go through reticulate,
#   because ragnar sets reticulate to a managed Python that has no torch.

LIB_EMBED_MODEL <- "intfloat/e5-large-v2"
LIB_EMBED_DIM <- 1024L
LIB_QUERY_PREFIX <- "query: "
LIB_PASSAGE_PREFIX <- "passage: "

lib_embed_local <- function(script = "build/embed_e5_local.py", python = Sys.which("python")) {
  if (!file.exists(script) || !nzchar(python)) stop("lib_embed_local() needs ", script, " and python on the path.", call. = FALSE)
  function(x) {
    stem = tempfile("question")
    on.exit(unlink(paste0(stem, c(".csv", ".f32", ".done", ".json"))), add = TRUE)
    utils::write.csv(data.frame(id = seq_along(x), text = enc2utf8(x)), paste0(stem, ".csv"), row.names = FALSE, fileEncoding = "UTF-8")
    out = suppressWarnings(system2(python, shQuote(c(script, paste0(stem, ".csv"), stem, "query")), stdout = TRUE, stderr = TRUE))
    if (!file.exists(paste0(stem, ".json"))) stop("The local embedding did not finish: ", paste(utils::tail(out, 2L), collapse = " "), call. = FALSE)
    matrix(readBin(paste0(stem, ".f32"), "numeric", n = length(x) * LIB_EMBED_DIM, size = 4L, endian = "little"), ncol = LIB_EMBED_DIM, byrow = TRUE)
  }
}

# The function saved in the store. It must stand alone: ragnar writes it into the store's file.
lib_store_embed <- function(x) {
  f <- getOption("survey_library.embed_query")
  if (!is.function(f)) stop("No embedder is set: options(survey_library.embed_query = <function>). See R/library_embed.R.", call. = FALSE)
  f(x)
}
environment(lib_store_embed) <- baseenv()

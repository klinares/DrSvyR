# embed.R: embeddings from the /embeddings route of an OpenAI-compatible endpoint, called with httr2
#   (ellmer 0.4.2 exports no embeddings function). Used by build/store.R, build/inbox.R, the app and tests/.
#   Function definitions and constants only. Needs purrr and stringr attached by the caller.

EMBED_TRIES <- 6L          # attempts per call when the endpoint says to slow down (429) or fails (5xx)
EMBED_TIMEOUT_S <- 120
EMBED_QUERY_TRIES <- 2L    # a question's own embedding: give up quickly and search by keywords instead
EMBED_QUERY_TIMEOUT_S <- 20

# The names of the settings of a profile entry that are still <placeholders>.
placeholders <- function(m) names(keep(m, function(v) is.character(v) && length(v) == 1L && grepl("^<.+>$", v)))

embed_input <- function(texts, e) {
  x = str_sub(enc2utf8(texts), 1L, e$max_chars)
  if_else(nzchar(str_trim(x)), x, "(empty)")   # an endpoint refuses an empty input
}

# One call: list(vectors = a matrix with one row per text, tokens, usd).
embed_batch <- function(texts, e, key, per_minute, tries, timeout) {
  burst = max(1, floor(per_minute / 60))
  body = list(model = e$id, input = as.list(texts))
  # send_dimensions = FALSE: a model with one fixed length (e5) is not sent a dimensions setting; the
  #   length of what comes back is still checked against e$dimensions below
  if (!is.na(e$dimensions %||% NA) && !isFALSE(e$send_dimensions)) body$dimensions = e$dimensions
  req = httr2::request(e$base_url) |>
    httr2::req_url_path_append("embeddings") |>
    httr2::req_auth_bearer_token(key) |>
    httr2::req_body_json(body) |>
    httr2::req_timeout(timeout) |>
    httr2::req_retry(max_tries = tries, retry_on_failure = TRUE,
                     is_transient = function(resp) httr2::resp_status(resp) %in% c(429L, 500L, 502L, 503L, 504L)) |>
    httr2::req_throttle(capacity = burst, fill_time_s = burst * 60 / per_minute, realm = "survai-embed")
  resp = tryCatch(httr2::req_perform(req),
                  error = function(err) stop("Embedding call failed: ", gsub(key, "[key]", conditionMessage(err), fixed = TRUE), call. = FALSE))
  # Never the endpoint's words, nor a parser's (it quotes the reply): either can quote what was sent.
  j = tryCatch(httr2::resp_body_json(resp, check_type = FALSE),
               error = function(err) stop("Embedding call failed: the reply could not be read (HTTP ", httr2::resp_status(resp), ").", call. = FALSE))
  if (length(j$data) != length(texts))
    stop("Embedding call failed: ", sprintf("%d vectors for %d texts (HTTP %d).", length(j$data), length(texts), httr2::resp_status(resp)), call. = FALSE)
  d = j$data[order(map_dbl(seq_along(j$data), function(i) j$data[[i]]$index %||% (i - 1)))]
  v = do.call(rbind, map(d, function(x) as.numeric(unlist(x$embedding))))
  if (!is.na(e$dimensions %||% NA) && ncol(v) != e$dimensions)
    stop("Embedding call failed: vectors of length ", ncol(v), ", not ", e$dimensions, ". Set embed$dimensions to NA in app.R.", call. = FALSE)
  tokens = as.numeric(j$usage$prompt_tokens %||% j$usage$total_tokens %||% 0)
  list(vectors = v, tokens = tokens, usd = as.numeric(j$usage$cost %||% (tokens * (e$price %||% NA_real_) / 1e6)))
}

# Any number of texts, in batches of e$batch: list(vectors, calls, tokens, usd). on_batch(i, r) is
#   called after each batch (the build saves each one as it arrives).
embed_texts <- function(texts, e, key, per_minute = 600, tries = EMBED_TRIES, timeout = EMBED_TIMEOUT_S, on_batch = NULL) {
  if (!nzchar(key %||% "")) stop("No key for the embedding model.", call. = FALSE)
  x = embed_input(texts, e)
  batches = unname(split(seq_along(x), ceiling(seq_along(x) / e$batch)))
  out = imap(batches, function(ix, i) {
    r = embed_batch(x[ix], e, key, per_minute, tries, timeout)
    if (!is.null(on_batch)) on_batch(i, list(index = ix, vectors = r$vectors, tokens = r$tokens, usd = r$usd, of = length(batches)))
    r
  })
  list(vectors = do.call(rbind, map(out, "vectors")), calls = length(out), tokens = sum(map_dbl(out, "tokens")), usd = sum(map_dbl(out, "usd")))
}

# function(texts) for a question's own searches, or NULL when the profile has no usable embed role or
#   key. key: the session key in the app; the profile's variable from the console.
query_embedder <- function(profile, key = profile_key(profile)) {
  e = tryCatch(profile_model(profile, "embed"), error = function(err) NULL)
  if (is.null(e) || !nzchar(key %||% "")) return(NULL)
  key = role_key(e, key)   # an embed role on another endpoint has its own key, never the chat's
  if (!nzchar(key)) return(NULL)
  per_minute = EMBED_PER_MINUTE
  # vectors_model: the name the library records for this model, where the endpoint calls it otherwise
  list(model = e$vectors_model %||% e$id, dimensions = e$dimensions,
       run = function(texts) embed_texts(texts, e, key, per_minute, EMBED_QUERY_TRIES, EMBED_QUERY_TIMEOUT_S))
}

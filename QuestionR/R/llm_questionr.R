# llm_questionr.R for QuestionR
# The team's calls: what the shared R/llm.R does not do for them. The chat object of a model, the
#   ceiling per kind of call, the long timeout, the session's count of repeats, the wording of an
#   endpoint's errors and the scrubbing of keys. The endpoint, the model, the format and the cache
#   are APP_LLM's (R/llm.R); the key is the one the shared key box holds, key_in_force(); the JSON
#   in a reply is read by the shared parse_json_block(). Nothing here is a prompt: R/reflexes.R
#   writes those. "anthropic" calls ellmer::chat_anthropic(), "openai"
#   ellmer::chat_openai_compatible(); checked in ellmer 0.4.2. Function definitions and constants
#   only.


# ---- settings of the call --------------------------------------------------------------

# max_tokens per kind of call; the model's thinking counts against it (Sonnet 5.5 thinks by default,
#   at effort high). A reply that reaches the ceiling is a failure, not a short answer,
#   and is not retried: the same prompt is cut off at the same place.
LLM_MAX_TOKENS <- c(items = 24000L, instrument = 8000L, draft = 16000L, refine = 24000L, check = 32000L)

# What a cut-off reply tells the analyst to do, by kind of call.
LLM_CUTOFF_ADVICE <- c(draft = "Ask for fewer items and run again.", evaluate = "Paste fewer questions and run again.")

# Seconds before a request gives up (ellmer reads the option ellmer_timeout_s).
LLM_TIMEOUT_S <- 600

# The model of these calls, as the rest of QuestionR passes it: api, base_url and id from APP_LLM,
#   and the two settings only these calls read (APP_CALLS in app.R): max_tokens_name and
#   reasoning_effort, each sent only when set.
questionr_model <- function(llm = APP_LLM, calls = list())
  c(list(api = llm$format, base_url = llm$base_url, id = llm$model), purrr::compact(calls))

# Added to every message at the moment of the call. Worded so it cannot be read as "avoid quotes":
#   told only that, a model drops the quote that ends the value as well. QuestionR's own wording
#   ('often'), which its prompts were tested with; the chat's is JSON_QUOTE_RULE in R/llm.R.
QR_JSON_QUOTE_RULE <- paste(
  "Return exactly one JSON object and nothing before or after it.",
  "Every key and every string value must both open AND close with a double",
  "quote -- including the last value in the object.",
  "Inside a value, use single quotes for any quoted word: 'often', not",
  "\"often\". Do not put a line break inside a value.")


# ---- the session's key and counters ------------------------------------------------------

# retries: repeat attempts each session has used; calls: requests this process has made. The key
#   is the shared key box's (key_in_force() in R/llm.R): the one pasted for this session, else the
#   server's environment variable APP_LLM$key_var. It is never on disk, in the log or in a result.
.llm_state <- new.env(parent = emptyenv())
.llm_state$retries <- list()
.llm_state$calls <- 0L

llm_session_id <- function() {
  s = shiny::getDefaultReactiveDomain()
  if (is.null(s)) "script" else s$token
}

qr_key <- function() {
  k = key_in_force(llm_session_id())
  if (is.null(k) || !nzchar(k)) NULL else k
}

llm_retries_used <- function() .llm_state$retries[[llm_session_id()]] %||% 0L
llm_add_retries <- function(n) .llm_state$retries[[llm_session_id()]] <- llm_retries_used() + as.integer(n)
llm_clear_counters <- function(token) .llm_state$retries[[token]] <- NULL
KEY_HINT <- "Paste a key into the key box on Start here."

llm_host <- function(m) sub("^[a-z]+://([^/]+).*$", "\\1", m$base_url)


# ---- errors and the call ------------------------------------------------------------------

# Every error raised here is an "llm_error" carrying the raw reply when there was one. A client
#   error (one a second attempt will not change) is also an "llm_client_error" and is not retried.
llm_fail <- function(msg, class = NULL, raw = NULL) rlang::abort(msg, class = c(class, "llm_error"), raw = raw, call = NULL)

# purrr and rlang wrap an error raised inside map(); the innermost one is the cause.
llm_root_cause <- function(e) if (inherits(e$parent, "condition")) llm_root_cause(e$parent) else e

no_key <- function(m) llm_fail(paste0("There is no key for ", m$id, ". ", KEY_HINT), class = "llm_client_error")

# The ellmer chat object for one model; no request is made here. The key travels in a closure,
#   never through the environment. No temperature is sent unless the entry sets one. An entry may
#   set reasoning_effort and, for the OpenAI style, max_tokens_name; checked in ellmer 0.4.2:
#   params() turns reasoning_effort into adaptive thinking for "anthropic" but drops it for
#   "openai", and sends max_completion_tokens, so for "openai" those two go in api_args.
qr_chat <- function(m, system_prompt, max_tokens, key) {
  if (is.null(key) || !nzchar(key)) no_key(m)
  if (!is.null(m$max_tokens_name) && !m$max_tokens_name %in% c("max_completion_tokens", "max_tokens"))
    llm_fail(paste0("The model ", m$id, " has max_tokens_name '", m$max_tokens_name,
                    "'; it must be 'max_completion_tokens' or 'max_tokens'."), class = "llm_client_error")
  old_name = identical(m$api, "openai") && identical(m$max_tokens_name, "max_tokens")
  params = ellmer::params(temperature = m$temperature, max_tokens = if (!old_name) max_tokens,
                          reasoning_effort = if (identical(m$api, "anthropic")) m$reasoning_effort)
  api_args = as.list(c(if (old_name) list(max_tokens = max_tokens),
                       if (identical(m$api, "openai") && !is.null(m$reasoning_effort)) list(reasoning_effort = m$reasoning_effort)))
  switch(m$api %||% "",
    anthropic = ellmer::chat_anthropic(system_prompt = system_prompt, params = params, model = m$id,
                                       cache = APP_LLM$cache %||% "5m", base_url = m$base_url,
                                       credentials = function() key, echo = "none"),
    openai = ellmer::chat_openai_compatible(base_url = m$base_url, name = llm_host(m), system_prompt = system_prompt,
                                            credentials = function() key, model = m$id, params = params,
                                            api_args = api_args, echo = "none"),
    llm_fail(paste0("The model ", m$id, " has api '", m$api, "'; it must be 'anthropic' or 'openai'."),
             class = "llm_client_error"))
}

# What the endpoint said when a call failed, from the response body ("model not found"), as an
#   error. A 4xx other than 429 is a client error.
qr_refuse <- function(e, m, key) {
  cause = llm_root_cause(e)
  resp = e$resp %||% cause$resp
  status = if (is.null(resp)) NA_integer_ else httr2::resp_status(resp)
  why = tryCatch(jsonlite::fromJSON(httr2::resp_body_string(resp))$error$message, error = function(e2) NULL) %||%
    conditionMessage(cause)
  msg = paste0(if (is.na(status)) "The call to " else "The endpoint refused the request for ", m$id,
               if (!is.na(status)) paste0(" (HTTP ", status, ")") else " failed", ": ", substr(why, 1, 300))
  llm_fail(gsub(key, "[key]", msg, fixed = TRUE),
           class = if (!is.na(status) && status >= 400 && status < 500 && status != 429) "llm_client_error")
}

# ---- keys out of what is shown and kept -----------------------------------------------------

# The key this session could have used, for scrub_secrets(). Nothing is ever written with it.
known_keys <- function(token = llm_session_id()) {
  k = key_in_force(token) %||% ""
  k[nzchar(k)]
}

# Every occurrence of a key taken out of a text. A key shorter than eight characters is not a key and
#   would damage ordinary words, so it is left.
scrub_secrets <- function(text, secrets) {
  secrets = secrets[nchar(secrets) >= 8L]
  purrr::reduce(secrets, function(t, s) gsub(s, "[key removed]", t, fixed = TRUE), .init = text)
}

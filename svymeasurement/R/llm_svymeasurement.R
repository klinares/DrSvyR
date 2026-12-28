# llm_svymeasurement.R: svymeasurement's own model calls. The endpoint and the model
#   (APP_LLM), the key box, the connection check, reading JSON from a reply,
#   the number check and the chat are the shared R/llm.R's and R/chat.R's;
#   what is left here is the calls that draft names, readings, groupings and
#   the summary. The keys pasted on Start here are read from the shared store.

# Every call goes to APP_LLM$base_url through ellmer::chat_anthropic()
#   (Anthropic's Messages API: Anthropic's own, or a work server serving Claude
#   behind it) or, when APP_LLM$format is "openai", through
#   ellmer::chat_openai_compatible(). One model, APP_LLM$model (Claude Sonnet
#   5.5), for every call: the two roles below name the same model. The
#   environment variable SVYMEASUREMENT_MODEL names another for every call, the
#   chat's included (app.R puts it into APP_LLM), for a cheaper run at home.

# ---- zz_llm ------------------------------------------------------------

# Every model call in the workflow goes through this file.

#   1. Keys and models
#   2. Per-process state
#   3. JSON calls and retry

# The endpoint and the model come from APP_LLM (the shared R/llm.R), which is in
#   the repository. The key comes from the environment or from the analyst and
#   is never written anywhere: it is passed as an argument and stays local to
#   the call. Nothing here calls Sys.setenv().

# Requires: ellmer, purrr, jsonlite, digest, dplyr, tibble, readr, fs


# Section 1 finds the key and the model. Two roles: the project manager reads
#   the analysis and writes prose, the worker names one factor.
#______________________________________________________________________________

# getDefaultReactiveDomain() is the current Shiny session inside any reactive,
#   and NULL outside one -- so a script keeps the environment behaviour it has
#   always had and nothing below changes for a desktop run.
llm_session_key <- function() {
  s = shiny::getDefaultReactiveDomain()
  if (is.null(s)) return(NULL)
  k = .app_keys[[s$token]]
  if (is.null(k) || !nzchar(k)) NULL else k
}

# Whether a call would find a key, without making one: only a key pasted this
#   session. A key in .Renviron is never used (key_in_force(), R/llm.R).
llm_key_available <- function() !is.null(llm_session_key())

llm_api_key <- function() {
  if (!llm_key_available())
    stop("No API key is set, so nothing can be drafted. Paste a key on the ",
         "Start here tab. Everything else works without one.", call. = FALSE)
  llm_session_key()
}

# Both roles, the project manager (reads the analysis, writes prose) and the
#   worker (names one factor), are the one model.
MEAS_LLM_ROLES <- c("pm", "worker")
llm_model <- function(role) {
  if (!role %in% MEAS_LLM_ROLES) stop("No model configured for role '", role, "'.", call. = FALSE)
  APP_LLM$model
}

# Section 2 is per-process state: the keys analysts type, and a call count
#   that caps retries per session so a failing endpoint is not hammered.
#______________________________________________________________________________

# An environment rather than an option, so a stray options() call cannot reset
#   it.

.llm_state <- new.env(parent = emptyenv())

# The keys pasted on Start here are in the shared store, .app_keys (R/llm.R).

.llm_state$calls <- 0L
.llm_state$retries <- 0L


# Section 3 is the call itself. Reading the JSON in a reply (parse_json_block()
#   and its repairs, clean_model_reply(), is_placeholder_reply()) and
#   JSON_QUOTE_RULE are the shared R/llm.R's.
#______________________________________________________________________________

# One request, one fresh chat object: no history is carried from one request
#   to the next, so each factor is named without seeing the others. ellmer
#   speaks Anthropic's Messages API, so the request and reply shapes are
#   Anthropic's whether the endpoint is Anthropic's or a work server's.
# The token ceiling comes from APP_LLM, unless the request is one that needs more room
#   (the report's summary with its briefs, SUMMARY_MAX_TOKENS). A draft is kept in the names
#   file, so it is not asked for twice.
# The reply is plain text; meas_llm_json() finds and repairs the JSON in it, so a
#   model that wraps JSON in a code fence or a sentence is still read.
meas_llm_complete <- function(model, system_prompt, user, max_tokens = NULL) {
  key = llm_api_key()
  old = options(ellmer_timeout_s = APP_LLM$timeout %||% 120)
  on.exit(options(old), add = TRUE)

  # No temperature: recent Claude models refuse the setting.
  params = ellmer::params(max_tokens = max_tokens %||% APP_LLM$max_tokens %||% 1500L)
  # credentials is a function, so the key travels in this closure and never
  #   through the environment, where every session in the process could read it.
  chat = if (identical(APP_LLM$format, "openai"))
    ellmer::chat_openai_compatible(base_url = APP_LLM$base_url, system_prompt = system_prompt,
                                   credentials = function() key, model = model,
                                   params = params, echo = "none")
  else ellmer::chat_anthropic(system_prompt = system_prompt, params = params, model = model,
                              cache = APP_LLM$cache %||% "5m", base_url = APP_LLM$base_url,
                              credentials = function() key, echo = "none")

  reply = tryCatch(chat$chat(user, echo = "none"), error = function(e) {
    # The endpoint's own explanation is in the response body ("model not
    #   found", "credit balance too low"); httr2's message alone is just the
    #   status. A client error (4xx other than 429) will not change on retry,
    #   so it is classed for llm_json() to stop at once.
    resp = e$resp %||% root_cause(e)$resp
    status = if (is.null(resp)) NA_integer_ else httr2::resp_status(resp)
    why = tryCatch(jsonlite::fromJSON(httr2::resp_body_string(resp))$error$message,
                   error = function(e2) NULL) %||% conditionMessage(root_cause(e))
    rlang::abort(paste0("The endpoint refused the request for ", model,
                        if (!is.na(status)) paste0(" (HTTP ", status, ")"), ": ",
                        substr(why, 1, 300)),
                 class = if (!is.na(status) && status >= 400 && status < 500 &&
                             status != 429) "llm_client_error")
  })

  # Why the reply stopped: Anthropic's "max_tokens" or OpenAI's "length" means
  #   it was cut off mid-answer. Read defensively: if this ellmer keeps it
  #   elsewhere, the reply is still parsed and a cut-off one fails as invalid JSON.
  turn = utils::tail(chat$get_turns(), 1)[[1]]
  stop_reason = tryCatch({
    js = S7::prop(turn, "json")
    js$stop_reason %||% js$choices[[1]]$finish_reason
  }, error = function(e) NULL)
  reply = as.character(reply)
  attr(reply, "provider") = sub("^[a-z]+://([^/]+).*$", "\\1", APP_LLM$base_url)
  attr(reply, "finish") = if (isTRUE(stop_reason %in% c("max_tokens", "length"))) "length"
                          else stop_reason %||% "unknown"
  reply
}

meas_llm_json <- function(prompt, role = "worker", system_prompt = NULL,
                     validate = NULL, pattern = "(?s)\\{.*\\}",
                     max_times = 3L, session_cap = 10L, max_tokens = NULL) {

  # A missing key is not a transient failure. Checked once, here, so it is
  #   reported at once instead of after three retries and a fallback model.
  llm_api_key()

  ask = paste0(prompt, "\n\n", JSON_QUOTE_RULE)

  attempt = function(model) {
    if (.llm_state$retries >= session_cap)
      stop("Session retry cap of ", session_cap, " reached. The prompt or the ",
           "endpoint needs attention; further attempts would spend quota ",
           "without diagnosing it.", call. = FALSE)
    .llm_state$calls <- .llm_state$calls + 1L
    raw = meas_llm_complete(model, system_prompt, ask, max_tokens)
    # Which model and endpoint, and why the reply stopped, on every failure.
    # Put first, not last: R cuts long error messages short, and a
    #   degenerate reply is long, so a name at the end was lost.
    served = paste0("[", model, " via ", attr(raw, "provider"),
                    ", finish: ", attr(raw, "finish"), "] ")
    if (identical(attr(raw, "finish"), "length"))
      stop(served, "The reply reached the token limit without finishing, ",
           "so the model repeated itself or spent the ceiling on thinking. ",
           "It starts: ", substr(raw, 1, 120), call. = FALSE)
    reply = clean_model_reply(raw)
    obj = tryCatch(parse_json_block(reply, pattern),
                   error = function(e)
                     stop(served, substr(conditionMessage(e), 1, 400),
                          call. = FALSE))
    if (is_placeholder_reply(obj))
      stop(served, "The model returned the example template instead of an ",
           "answer:\n", substr(reply, 1, 300), call. = FALSE)
    # Checked inside the attempt, so a reply that fails a check is asked for
    #   again like any other bad reply, rather than ending the call.
    if (!is.null(validate))
      tryCatch(validate(obj), error = function(e)
        stop(served, conditionMessage(root_cause(e)), call. = FALSE))
    obj
  }

  # insistently() reports only "Request failed after 3 attempts", so the last
  #   attempt's own error is kept: that is the reason the analyst needs.
  last = NULL
  logged = function(model)
    withCallingHandlers(attempt(model), error = function(e) last <<- e)

  before = .llm_state$calls
  # A client error (bad key, unknown model, bad request) is returned rather
  #   than raised inside the retry loop, so it is not sent three times.
  obj = try(
    purrr::insistently(function()
                         tryCatch(logged(llm_model(role)),
                                  llm_client_error = function(e) e),
                       rate = purrr::rate_backoff(pause_base = 2,
                                                  max_times = max_times),
                       quiet = FALSE)(),
    silent = TRUE)
  if (inherits(obj, "llm_client_error"))
    obj = structure(conditionMessage(obj), class = "try-error", condition = obj)
  .llm_state$retries <- .llm_state$retries +
    max(0L, .llm_state$calls - before - 1L)

  if (inherits(obj, "try-error"))
    stop(conditionMessage(last %||% attr(obj, "condition")), call. = FALSE)

  obj
}

# Validators are plain functions that stop with a readable message. Keeping
#   them out of the prompt means the app can say which field the model omitted
#   rather than showing a parse error.

# Every passage the app has a model write goes through here: the AI reflexes
#   as the system prompt (ai_reflexes_prompt(), ai_reflexes.R), the fields the
#   reply must carry, and its numbers checked against the request. Factor
#   names use role "worker"; everything else the default.
llm_write <- function(prompt, fields, role = "pm", max_tokens = NULL) {
  system = ai_reflexes_prompt()
  meas_llm_json(prompt, role = role, system_prompt = system, max_tokens = max_tokens,
           validate = validate_all(validate_fields(fields),
                                   validate_numbers(paste(system, prompt))))
}

# Several checks as one: each must pass.
validate_all <- function(...) {
  checks = list(...)
  function(obj) purrr::walk(checks, function(check) check(obj))
}

# Numbers in a model's prose that are not in what it was given are the
#   commonest invention: unknown_numbers() (the shared R/llm.R) finds them.
validate_numbers <- function(evidence) {
  function(obj) {
    txt = paste(unlist(purrr::keep(obj, is.character)), collapse = " ")
    unknown = unknown_numbers(txt, evidence)
    if (length(unknown))
      stop("The draft cites numbers that are not in the figures it was given (",
           paste(unique(unknown), collapse = ", "), "), so it was not used.",
           call. = FALSE)
    invisible(TRUE)
  }
}

validate_fields <- function(need) {
  function(obj) {
    missing = setdiff(need, names(obj))
    if (length(missing))
      stop("Model reply is missing: ", paste(missing, collapse = ", "),
           call. = FALSE)
    invisible(TRUE)
  }
}

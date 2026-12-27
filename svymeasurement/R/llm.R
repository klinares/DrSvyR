# llm.R: the model. A shared file: the same bytes in template/ and in every
#   tool (tests/contract.R checks it). The endpoint and model, the key box on
#   Start here and its connection check, one call, reading the JSON in a reply,
#   and the number check. Claude Sonnet 5.5 is the only model. Function
#   definitions and constants only.

# The endpoint and the model, in the repository so a change is a commit. The
#   key is never here: it is pasted in the app or set on the server as key_var.
#   At work, base_url is the work server's (ending before /messages, or before
#   /chat/completions with format "openai") and model is its name for Sonnet 5.5.
APP_LLM <- list(
  format     = "anthropic",                    # or "openai" for an OpenAI-style endpoint
  base_url   = "https://api.anthropic.com/v1",
  key_var    = "ANTHROPIC_API_KEY",
  model      = "claude-sonnet-5-5",
  # The visible reply is a few hundred tokens; the model's thinking is charged
  #   against the same ceiling. A reply that reaches it is a failed attempt.
  max_tokens = 4000,
  timeout    = 120,
  cache      = "5m")                           # "none" if the endpoint refuses cache instructions

# Keys pasted in the app, by session. Kept in memory for the session only.
.app_keys <- new.env(parent = emptyenv())

# Calls made in this R process, for the tests and the live run's ceiling.
.app_llm <- new.env(parent = emptyenv())

# The key in force for a session: the one pasted, else "". A key in the environment
#   (.Renviron) is used only by a copy that runs on the server's own key, with no key box:
#   app.R assigns SERVER_KEY <- TRUE to globalenv() (SurvAI's public copy). Otherwise the
#   tool has no key until the analyst pastes one.
key_in_force <- function(token)
  .app_keys[[token]] %||%
    (if (isTRUE(get0("SERVER_KEY", envir = globalenv(), inherits = FALSE))) Sys.getenv(APP_LLM$key_var) else "")

root_cause <- function(e) if (inherits(e$parent, "condition")) root_cause(e$parent) else e

# ---- the key box ----------------------------------------------------------------

# Whether the endpoint answers with this key and lists the model. It asks for
#   the endpoint's model list: no prompt is sent and no tokens are used. The
#   key is never put in the message.
check_connection <- function(key, cfg = APP_LLM, list_models = NULL) {
  if (!nzchar(key)) return(list(ok = FALSE, message = "No key was given."))
  list_models = list_models %||%
    (if (identical(cfg$format, "anthropic")) ellmer::models_anthropic else ellmer::models_openai)
  ids = tryCatch(suppressWarnings(list_models(base_url = cfg$base_url, api_key = key))$id,
                 error = function(e) e)
  if (inherits(ids, "error"))
    return(list(ok = FALSE, message = paste0(
      "The endpoint did not answer with this key. It said: ",
      substr(gsub(key, "[key]", conditionMessage(ids), fixed = TRUE), 1, 240))))
  if (!cfg$model %in% ids)
    return(list(ok = FALSE, message = paste0(
      "Connected, but the endpoint does not list ", cfg$model, ", the model this tool is set to use.")))
  list(ok = TRUE, message = paste0("Connected. ", cfg$model, " is available."))
}

# server_key: the server's key (APP_LLM$key_var) is used by every session, so
#   the box says so and takes no key.
mod_key_ui <- function(id, server_key = FALSE) {
  ns <- NS(id)
  if (isTRUE(server_key))
    return(bslib::card(
      bslib::card_header("Your API key"),
      uiOutput(ns("status")),
      tags$p(class = "small text-muted mb-0",
             "This copy uses the server's own key: you do not need one, and none is asked for.")))
  bslib::card(
    class = "border-primary",
    bslib::card_header("Your API key"),
    uiOutput(ns("status")),
    passwordInput(ns("key"), NULL, width = "100%", placeholder = "Paste your key here"),
    div(actionButton(ns("save"), "Use this key and check it", class = "btn-primary"),
        actionButton(ns("clear"), "Forget it")),
    tags$p(class = "small text-muted mb-0",
           "The check asks the endpoint for its list of models: no prompt is sent and ",
           "it costs nothing. The key is kept for this session only."))
}

# Sets state$key_ok, which the chat reads. check is check_connection(); a test
#   passes its own. With server_key no pasted key is taken, whatever is sent.
mod_key_server <- function(id, state, check = check_connection, server_key = FALSE) {
  moduleServer(id, function(input, output, session) {
    token <- session$token
    checked <- reactiveVal(NULL)
    run_check <- function() {
      key = key_in_force(token)
      r = if (nzchar(key)) withProgress(message = "Checking the connection", value = 0.5, check(key))
      checked(r)
      state$key_ok <- isTRUE(r$ok)
    }
    observeEvent(input$save, {
      if (isTRUE(server_key)) return()
      k = trimws(input$key %||% "")
      if (!nzchar(k)) return(showNotification("Nothing pasted.", type = "warning"))
      assign(token, k, envir = .app_keys)
      updateTextInput(session, "key", value = "")
      run_check()
    })
    observeEvent(input$clear, {
      if (exists(token, envir = .app_keys)) rm(list = token, envir = .app_keys)
      run_check()
    })
    # A key set on the server is checked once, when the session opens.
    observeEvent(TRUE, run_check(), once = TRUE)
    session$onSessionEnded(function()
      if (exists(token, envir = .app_keys)) rm(list = token, envir = .app_keys))

    output$status <- renderUI({
      r = checked()
      if (is.null(r)) status_line("wait", if (isTRUE(server_key)) "The server has no key, so the chat and the model calls are not available now."
                                          else "No key yet. Paste one to use the chat; every field can also be filled by hand.")
      else if (isTRUE(r$ok)) status_line("ok", r$message, " You can proceed.")
      else status_line("bad", r$message)
    })
  })
}

# ---- one call ---------------------------------------------------------------------

# Appended to every prompt. Worded so it cannot be read as "avoid quotes": told
#   only "no double quotes inside a value", a model drops the closing quote too.
JSON_QUOTE_RULE <- paste(
  "Return exactly one JSON object and nothing before or after it.",
  "Every key and every string value must both open AND close with a double",
  "quote -- including the last value in the object.",
  "Inside a value, use single quotes for any quoted word: 'Nada', not",
  "\"Nada\". Do not put a line break inside a value.")

# One request, one fresh chat object: no history is carried, so the prompt is
#   the whole of what the model knows. The key travels in a closure, never
#   through the environment. A client error (4xx other than 429) is classed so
#   it is not retried. The reply carries why it stopped.
llm_complete <- function(system_prompt, user, key, cfg = APP_LLM) {
  if (!nzchar(key %||% "")) stop("No key: paste one on Start here.", call. = FALSE)
  old = options(ellmer_timeout_s = cfg$timeout %||% 120)
  on.exit(options(old), add = TRUE)
  params = ellmer::params(max_tokens = cfg$max_tokens %||% 4000)
  chat = if (identical(cfg$format, "openai"))
    ellmer::chat_openai_compatible(base_url = cfg$base_url, system_prompt = system_prompt,
                                   credentials = function() key, model = cfg$model,
                                   params = params, echo = "none")
  else ellmer::chat_anthropic(system_prompt = system_prompt, params = params, model = cfg$model,
                              cache = cfg$cache %||% "5m", base_url = cfg$base_url,
                              credentials = function() key, echo = "none")
  .app_llm$calls <- (.app_llm$calls %||% 0L) + 1L
  reply = tryCatch(chat$chat(user, echo = "none"), error = function(e) {
    resp = e$resp %||% root_cause(e)$resp
    status = if (is.null(resp)) NA_integer_ else httr2::resp_status(resp)
    # Never the endpoint's words or the error's own message: either can quote what was sent.
    why = if (is.na(status)) {
      if (inherits(e, "httr2_failure")) "The endpoint could not be reached, or it timed out." else "The call to the model failed."
    } else if (status %in% c(401, 403)) paste0("The key was rejected (HTTP ", status, ").")
    else if (status == 429) "The endpoint is refusing more requests for now (HTTP 429)."
    else paste0("The call to the model failed (HTTP ", status, ").",
                if (status == 404) paste0(" The endpoint did not find ", cfg$model, ", or the address is wrong."),
                if (status >= 500) " The service failed.")
    rlang::abort(why,
                 class = if (!is.na(status) && status >= 400 && status < 500 && status != 429) "llm_client_error")
  })
  turn = utils::tail(chat$get_turns(), 1)[[1]]
  stop_reason = tryCatch({
    js = S7::prop(turn, "json")
    js$stop_reason %||% js$choices[[1]]$finish_reason
  }, error = function(e) NULL)
  reply = as.character(reply)
  attr(reply, "finish") = if (isTRUE(stop_reason %in% c("max_tokens", "length"))) "length" else stop_reason %||% "unknown"
  reply
}

# One JSON object from the model. A reply cut off at the ceiling, with no JSON,
#   or that is the prompt's example echoed back, is a failed attempt; it is
#   asked for again up to max_times in all. complete is llm_complete(); a test
#   passes its own.
llm_json <- function(prompt, system_prompt, key, max_times = 2L, complete = llm_complete) {
  ask = paste0(prompt, "\n\n", JSON_QUOTE_RULE)
  attempt = function() {
    raw = complete(system_prompt, ask, key)
    if (identical(attr(raw, "finish"), "length"))
      stop("The reply reached the token limit without finishing.", call. = FALSE)
    obj = parse_json_block(clean_model_reply(raw))
    if (is_placeholder_reply(obj)) stop("The model returned the example instead of an answer.", call. = FALSE)
    obj
  }
  # Each attempt runs only while the last one failed; a refused request
  #   (llm_client_error) is not sent again.
  res = purrr::reduce(seq_len(max_times), function(prev, i) {
    if (!inherits(prev, "error") || inherits(prev, "llm_client_error")) return(prev)
    tryCatch(attempt(), error = function(e) e)
  }, .init = simpleError("not tried"))
  if (inherits(res, "error")) stop(conditionMessage(res), call. = FALSE)
  res
}

# ---- reading the JSON in a reply ----------------------------------------------------
# Copied from svysegment/R/llm.R, where each repair is explained.

clean_model_reply <- function(txt) {
  txt = gsub("<\\|[^|>]{1,40}\\|>", " ", txt, perl = TRUE)
  txt = gsub("(?m)^\\s*(assistant|user|system)\\s*$", "", txt, perl = TRUE)
  trimws(txt)
}

is_placeholder_reply <- function(obj) {
  vals = unlist(obj, use.names = FALSE)
  vals = vals[is.character(vals)]
  !length(vals) || all(trimws(vals) %in% c("", "...", "…"))
}

# A quote ends a string only if the next thing that is not whitespace is a
#   comma, a colon, a closing brace or bracket, or the end of the text.
JSON_CLOSERS <- c(",", ":", "}", "]", "")

repair_json_quotes <- function(txt) {
  ch = strsplit(txt, "", fixed = TRUE)[[1]]
  if (!length(ch)) return(txt)
  ws = ch %in% c(" ", "\t", "\n", "\r")
  pos = which(!ws)
  nxt = pos[findInterval(seq_along(ch), pos) + 1L]
  nxt_ch = ifelse(is.na(nxt), "", ch[nxt])
  st = purrr::reduce(seq_along(ch), function(s, i) {
    c1 = ch[i]
    if (s$esc) { s$esc = FALSE; return(s) }
    if (identical(c1, "\\")) { s$esc = TRUE; return(s) }
    if (!identical(c1, "\"")) return(s)
    if (!s$ins) { s$ins = TRUE; return(s) }
    if (nxt_ch[i] %in% JSON_CLOSERS) { s$ins = FALSE; return(s) }
    s$stray = c(s$stray, i)
    s
  }, .init = list(ins = FALSE, esc = FALSE, stray = integer(0)))
  if (!length(st$stray)) return(txt)
  ch[st$stray] = "\\\""
  paste(ch, collapse = "")
}

json_scan <- function(txt) {
  ch = strsplit(txt, "", fixed = TRUE)[[1]]
  purrr::reduce(ch, function(s, c1) {
    if (s$esc) { s$esc = FALSE; return(s) }
    if (s$ins) {
      if (identical(c1, "\\")) s$esc = TRUE
      else if (identical(c1, "\"")) s$ins = FALSE
      return(s)
    }
    if (identical(c1, "\"")) { s$ins = TRUE; return(s) }
    if (c1 %in% c("{", "[")) s$open = c(s$open, c1)
    else if (c1 %in% c("}", "]") && length(s$open)) s$open = s$open[-length(s$open)]
    s
  }, .init = list(ins = FALSE, esc = FALSE, open = character(0)))
}

repair_json_close <- function(txt) {
  st = json_scan(txt)
  if (isTRUE(st$ins)) {
    at = regexpr("[[:space:]}\\]]*$", txt)
    txt = if (at > 0) paste0(substr(txt, 1, at - 1L), "\"", substr(txt, at, nchar(txt))) else paste0(txt, "\"")
    st = json_scan(txt)
  }
  if (!length(st$open)) return(txt)
  paste0(txt, paste(rev(ifelse(st$open == "{", "}", "]")), collapse = ""))
}

json_candidate <- function(txt, pattern) {
  m = regmatches(txt, regexpr(pattern, txt, perl = TRUE))
  if (length(m)) return(m)
  i = regexpr("\\{", txt)
  if (i < 0) return(character(0))
  substr(txt, i, nchar(txt))
}

parse_json_block <- function(txt, pattern = "(?s)\\{.*\\}") {
  m = json_candidate(txt, pattern)
  if (!length(m)) stop("No JSON found in the model reply: ", substr(txt, 1, 300), call. = FALSE)
  obj = try(jsonlite::fromJSON(m, simplifyVector = FALSE), silent = TRUE)
  if (!inherits(obj, "try-error")) return(obj)
  done = purrr::compact(purrr::map(
    list(repair_json_quotes(m), repair_json_close(m), repair_json_close(repair_json_quotes(m))),
    function(fixed) {
      if (identical(fixed, m)) return(NULL)
      r = try(jsonlite::fromJSON(fixed, simplifyVector = FALSE), silent = TRUE)
      if (inherits(r, "try-error")) NULL else r
    }))
  if (length(done)) return(done[[1]])
  stop("The model reply is not valid JSON and could not be repaired: ", substr(m, 1, 300), call. = FALSE)
}

# ---- the number check ----------------------------------------------------------------
# Every number in a model's text must be in what it was given, at the precision
#   written (within half a unit of the last digit), or as a percentage of a
#   proportion. Returns the numbers that are not.
unknown_numbers <- function(txt, evidence) {
  num = "-?[0-9]+([.][0-9]+)?"
  ev = as.numeric(regmatches(evidence, gregexpr(num, evidence))[[1]])
  found = regmatches(txt, gregexpr(num, txt))[[1]]
  unique(purrr::discard(found, function(s) {
    d = nchar(sub("^[^.]*[.]?", "", s))
    x = as.numeric(s)
    tol = 0.5 * 10^-d + 1e-9
    any(abs(ev - x) <= tol) || any(abs(100 * ev - x) <= tol)
  }))
}

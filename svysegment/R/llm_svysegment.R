# llm_svysegment.R: svysegment's own model calls. The key box, the connection
#   check, reading JSON from a reply and the number check are the shared
#   R/llm.R's; what is left here is svysegment's: the endpoint settings and the
#   two roles, the calls that draft names, readings and the summary, and the
#   Workspace chat (its own reply types, until Part B replaces it with the
#   shared chat). The keys pasted on Start here are read from the shared store.

# Every call goes to WISE_LLM$base_url through ellmer::chat_anthropic()
#   (Anthropic's Messages API: Anthropic's own, or a work server serving Claude
#   behind it) or, when WISE_LLM$format is "openai", through
#   ellmer::chat_openai_compatible(). Pointing the app elsewhere means changing
#   the block below, nothing more.

# ---- configuration -----------------------------------------------------

# Committed to the repository deliberately. The endpoint and the model names
#   are properties of the deployment rather than of the analyst, so a change is
#   a reviewable commit and every analyst picks it up on the next pull, rather
#   than a dozen people editing a dotfile. The analyst's .Renviron holds one
#   line: the key.

WISE_LLM_WORK <- list(
  # "anthropic" (Messages API) or "openai" (an OpenAI-compatible endpoint).
  format = "anthropic",
  # Anthropic's public API. At work, the server's base URL, ending where
  #   Anthropic's ends (the part before /messages).
  base_url = "https://api.anthropic.com/v1",
  key_var  = "ANTHROPIC_API_KEY",

  # The model IDs exactly as the endpoint names them. Check against
  #   ellmer::models_anthropic() or the work server's model list: a wrong ID
  #   fails every call with "model not found". One model for both roles means
  #   one model's behaviour to understand: Claude Sonnet 5.5, the only model
  #   this tool uses.
  pm          = "claude-sonnet-5-5",
  worker      = "claude-sonnet-5-5",
  # Tried once after the main model's retries fail. NULL for none.
  pm_fallback = NULL,

  # "server" reads key_var from the environment. "analyst" ignores the
  #   environment entirely and requires a key pasted into the app.
  key_source = "server",
  timeout    = 120,

  # Ceiling for each reply. The visible answer is a few hundred tokens, and the
  #   model's thinking is charged against the same ceiling. A reply that
  #   reaches it is treated as a failed attempt rather than parsed.
  max_tokens  = 4000,
  # NULL sends no temperature. Recent Claude models refuse the setting
  #   ("temperature is deprecated for this model"); set a number only for a
  #   model that accepts one.
  temperature = NULL,

  # Prompt caching. The AI reflexes are a long system prompt sent with every
  #   written passage, so a five-minute cache saves cost across a session.
  #   "none" if the endpoint rejects cache instructions.
  cache = "5m")

# The settings in force. There is one set: the block above, with Claude Sonnet
#   5.5. SVYSEGMENT_LLM may still be set to "work" or "sonnet", which both mean
#   that block; any other value stops, so a stale setting is not ignored.
llm_settings <- function(which = Sys.getenv("SVYSEGMENT_LLM")) {
  switch(if (nzchar(which)) which else "work",
    work = WISE_LLM_WORK,
    sonnet = WISE_LLM_WORK,
    stop("SVYSEGMENT_LLM must be unset, 'work' or 'sonnet', not '", which, "'.", call. = FALSE))
}

WISE_LLM <- llm_settings()

# ---- zz_llm ------------------------------------------------------------

# Every model call in the workflow goes through this file.

#   1. Keys and models
#   2. Per-process state
#   3. JSON calls, retry and fallback
#   4. Freeze-file keying

# Endpoint and models come from the block at the top of this file, which is in
#   the repository. The key comes from the environment or from the analyst and
#   is never written anywhere: it is passed as an argument and stays local to
#   the call. Nothing here calls Sys.setenv().

# Requires: ellmer, purrr, jsonlite, digest, dplyr, tibble, readr, fs


# Section 1 finds the key and the model. Two roles: the project manager reads
#   the analysis and writes prose, the worker names one segment.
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

# In "analyst" mode the environment is not consulted at all. That is the
#   point: a key set on a shared server would otherwise be picked up by an
#   analyst who never supplied one, and spent without anyone noticing.
llm_server_key_set <- function()
  identical(WISE_LLM$key_source %||% "server", "server") &&
    nzchar(Sys.getenv(WISE_LLM$key_var))

# Whether a call would find a key, without making one. Screens that offer
#   drafting ask this before offering it.
llm_key_available <- function() !is.null(llm_session_key()) || llm_server_key_set()

llm_api_key <- function() {
  if (!llm_key_available())
    stop("No API key is set, so nothing can be drafted. Paste a key on the ",
         "Start here tab, or set ", WISE_LLM$key_var, " on the server. ",
         "Everything else works without one.", call. = FALSE)
  llm_session_key() %||% Sys.getenv(WISE_LLM$key_var)
}

llm_model <- function(role) {
  m = WISE_LLM[[role]]
  if (is.null(m)) stop("No model configured for role '", role, "'.", call. = FALSE)
  m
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
#   to the next, so each segment is named without seeing the others. ellmer
#   speaks Anthropic's Messages API, so the request and reply shapes are
#   Anthropic's whether the endpoint is Anthropic's or a work server's.
# The token ceiling, and a temperature only if one is set, come from
#   WISE_LLM. Reproducibility comes from the freeze file, not from temperature.
# The reply is plain text; seg_llm_json() finds and repairs the JSON in it, so a
#   model that wraps JSON in a code fence or a sentence is still read.
seg_llm_complete <- function(model, system_prompt, user) {
  key = llm_api_key()
  old = options(ellmer_timeout_s = WISE_LLM$timeout %||% 120)
  on.exit(options(old), add = TRUE)

  params = ellmer::params(temperature = WISE_LLM$temperature,
                          max_tokens = WISE_LLM$max_tokens %||% 1500L)
  # credentials is a function, so the key travels in this closure and never
  #   through the environment, where every session in the process could read it.
  chat = if (identical(WISE_LLM$format, "openai"))
    ellmer::chat_openai_compatible(base_url = WISE_LLM$base_url, system_prompt = system_prompt,
                                   credentials = function() key, model = model,
                                   params = params, echo = "none")
  else ellmer::chat_anthropic(system_prompt = system_prompt, params = params, model = model,
                              cache = WISE_LLM$cache %||% "5m", base_url = WISE_LLM$base_url,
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
  attr(reply, "provider") = sub("^[a-z]+://([^/]+).*$", "\\1", WISE_LLM$base_url)
  attr(reply, "finish") = if (isTRUE(stop_reason %in% c("max_tokens", "length"))) "length"
                          else stop_reason %||% "unknown"
  reply
}

seg_llm_json <- function(prompt, role = "worker", system_prompt = NULL,
                     validate = NULL, pattern = "(?s)\\{.*\\}",
                     max_times = 3L, session_cap = 10L) {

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
    raw = seg_llm_complete(model, system_prompt, ask)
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

  # One fallback attempt, for both roles. The failure this catches is an
  #   endpoint serving a model badly, which a different model does fix.
  if (inherits(obj, "try-error") && !is.null(WISE_LLM$pm_fallback)) {
    message("The ", role, " model failed; trying ", llm_model("pm_fallback"), ".")
    obj = try(logged(llm_model("pm_fallback")), silent = TRUE)
  }

  if (inherits(obj, "try-error"))
    stop(conditionMessage(last %||% attr(obj, "condition")), call. = FALSE)

  obj
}

# Validators are plain functions that stop with a readable message. Keeping
#   them out of the prompt means the app can say which field the model omitted
#   rather than showing a parse error.

# Every passage the app has a model write goes through here: the AI reflexes
#   as the system prompt (ai_reflexes_prompt(), ai_reflexes.R), the fields the
#   reply must carry, and its numbers checked against the request. Segment
#   names use role "worker"; everything else the default.
llm_write <- function(prompt, fields, role = "pm") {
  system = ai_reflexes_prompt()
  seg_llm_json(prompt, role = role, system_prompt = system,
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

# ---- the chat ------------------------------------------------------------
# One call per message. The reply is one JSON object of one of six types, each
#   with the fields listed; R checks it before anything is shown, and no type
#   can press a decision button.
WS_CHAT_TYPES <- list(explain = "text", point = c("text", "card"),
                   draft = c("text", "target", "value"), recode = c("text", "map"),
                   ask = "text", cannot = "text")

# No digits here: the format is not evidence, but a number in an example is
#   the kind of thing a model copies.
WS_CHAT_FORMAT <- paste(
  "REPLY FORMAT",
  "Return exactly one JSON object with a type and that type's fields; its text is at most about one hundred and twenty words unless the analyst asks for more detail:",
  '- {"type": "explain", "text": "..."}: explain, from FACTS and DECISIONS.',
  '- {"type": "point", "text": "...", "card": "c<card number>", "row": "<how the row starts>"}:',
  "  send the analyst to a card, and optionally a row; row may be left out.",
  '- {"type": "draft", "text": "...", "target": "name:<segment number>" or',
  '  "description:<segment number>" or "reading", "value": "..."}: a draft of a segment\'s',
  "  name or description, or of the open domain's reading, for the analyst to accept or edit. In a name or description: Write the name and the description in English; where an answer label is used, quote it whole, in quotation marks, exactly as it appears in the file, or describe it in English, never mixing part of a label into the name.",
  '- {"type": "recode", "text": "...", "map": {"<value exactly as listed>": "<new group>"}}:',
  "  only when FACTS list a variable's values. Every value not marked nonresponse gets a",
  "  group; null instead of a group excludes that value from the comparison.",
  '- {"type": "ask", "text": "..."}: one question back to the analyst.',
  '- {"type": "cannot", "text": "..."}: what you cannot do here, and why.', sep = "\n")

# The system prompt is the same on every turn: the reflexes, the chat's rules
#   from the same file, and the reply format.
ws_chat_system_prompt <- function(rx = read_ai_reflexes())
  paste0(ai_reflexes_prompt(rx), "\n\nCHAT RULES (where they differ from the above, these hold)\n",
         paste0("- ", rx$chat, collapse = "\n"), "\n\n", WS_CHAT_FORMAT)

# Four delimited blocks. Item wording, labels, hypotheses and the message are
#   untrusted text, so the delimiters are taken out of them first.
ws_chat_prompt <- function(facts, decisions, last, message) {
  block = function(name, x) paste0(name, "\n<<<\n", gsub("<<<|>>>", "", x), "\n>>>")
  paste(block("FACTS", facts), block("DECISIONS", decisions),
        block("LAST", last %||% "None."), block("MESSAGE", message), sep = "\n\n")
}

# The one live call; tests replace it with a stub.
ws_chat_ask <- function(prompt, system_prompt)
  seg_llm_json(prompt, role = "pm", system_prompt = system_prompt, max_times = 1L)

# What is wrong with a reply, if anything: an unknown type, a missing field,
#   or numbers that are not in FACTS or DECISIONS (kept apart, since those
#   alone may still be shown, flagged).
ws_chat_problems <- function(obj, evidence) {
  type = as.character(obj$type %||% "")[1]
  need = WS_CHAT_TYPES[[type]]
  if (is.null(need) || !nzchar(type))
    return(list(problem = paste0("'", type, "' is not one of the reply types: ",
                                 paste(names(WS_CHAT_TYPES), collapse = ", "), ".")))
  miss = purrr::keep(need, function(f) !length(unlist(obj[[f]])) ||
                       (f != "map" && !nzchar(paste(unlist(obj[[f]]), collapse = ""))))
  if (length(miss))
    return(list(problem = paste0("A '", type, "' reply needs: ", paste(miss, collapse = ", "), ".")))
  bad = unknown_numbers(paste(c(obj$text, if (is.character(obj$value)) obj$value), collapse = " "),
                        evidence)
  if (length(bad))
    list(problem = paste0("These numbers are not in FACTS or DECISIONS: ",
                          paste(bad, collapse = ", "), "."), numbers = bad)
  else list()
}

# One message: a call, and one retry naming what was wrong. A second reply
#   whose only fault is its numbers is shown flagged, never silently; any other
#   second failure becomes cannot. An endpoint error is not retried.
ws_chat_reply <- function(prompt, evidence, system_prompt = ws_chat_system_prompt(), ask = ws_chat_ask) {
  one = function(p) {
    obj = tryCatch(ask(p, system_prompt), error = function(e) e)
    if (inherits(obj, "error"))
      return(list(problem = conditionMessage(obj), retry = grepl("^\\[", conditionMessage(obj))))
    c(list(obj = obj, retry = TRUE), ws_chat_problems(obj, evidence))
  }
  r = one(prompt)
  if (is.null(r$problem)) return(r$obj)
  if (r$retry)
    r = one(paste0(prompt, "\n\nYOUR LAST REPLY COULD NOT BE USED\n", r$problem,
                   "\nReply again, without that fault."))
  if (is.null(r$problem)) return(r$obj)
  if (!is.null(r$numbers)) return(c(r$obj, list(flagged = TRUE)))
  list(type = "cannot", text = paste("No usable reply:", substr(r$problem, 1, 300)))
}


# Section 4 keys the freeze file to the model it was drafted for.
#______________________________________________________________________________

# A row-count check catches a change in K and nothing else. Dropping an item
#   and refitting at the same K produces different segments in a different
#   order, the row count still matches, and the previous run's names attach
#   silently to segments that are no longer the ones they described. That is a
#   presentation error with no symptom, which is the worst kind.

# The key covers the specification rather than the fitted parameters. Starting
#   values come from a deterministic seed sequence, so the same specification
#   returns the same fit in the same order; hashing the parameters instead
#   would make the key sensitive to floating-point noise and force a redraft
#   after a no-op re-run.

# The data is hashed alongside the specification, and it has to be. A fit is
#   determined by both, and a key made of the specification alone matches
#   across datasets that happen to share variable names and category counts --
#   two waves of the same survey, the same instrument in a second country.
#   Run the second one in a work folder that already holds the first and the
#   cache returns the first wave's model, the app scores the second wave's
#   respondents with it, and the report describes the wrong fit. There is no
#   symptom: the numbers are plausible, the diagnostics are clean, and nothing
#   in the output says which file the parameters came from. Labels are keyed
#   the same way and would carry over with it.

# unclass() on each column because the hash has to depend on the values and
#   not on a label attribute or a tibble class that a different reader might
#   have attached; without it the key churns and the cache never hits.
# dimension = 0 keys the search rather than one fitted model: everything the
#   whole start set depends on, with the number of groups left out. That is
#   what lets the fit step ask "is the search in front of me still the search
#   for this battery and this file" and get a yes or a no.
# The data hashed is the item columns and the weight, the only columns the fit
#   reads. The id, strata and PSU are left out, so a corrected design (a
#   different PSU column, a different design kind) keeps the search and the
#   names; a second wave with the same names still differs in its answers.
#   The range of counts is in the key because the search table is part of
#   what the analyst chose from.
model_key <- function(cfg, items, dimension, data) {
  items = sort(items)
  digest::digest(list(
    items = items,
    dimension = dimension,
    cats = cfg$cats[items],
    min_items = cfg$min_items,
    seed = cfg$seed,
    n_starts = cfg$n_starts,
    n_short = cfg$n_short,
    n_keep = cfg$n_keep,
    K_range = as.integer(cfg$K_range),
    data = digest::digest(lapply(data[c(items, cfg$weight)], unclass))))
}

# profiles.R: which model answers for each role and each kind of call, the guard on where Claude is
#   called, the one place a chat is made from a profile entry, the session's key, and the key box's
#   check. MODEL_PROFILES and MODEL_PROFILE are in app.R, which puts them in the global environment.
#   Function definitions and constants only.

# The roles that chat. Every one is resolved before the app starts, and each of its models is checked
#   with the key.
PROFILE_CHAT_ROLES <- c("interviewer", "postdoc", "faculty", "worker", "adviser", "manager")

# The profile entry each kind of ExpeRt's calls uses (R/pipeline.R, R/agent.R).
LLM_ROLE <- c(plan = "worker", rerank = "worker", answer = "adviser", report = "adviser", manager = "manager")

# A Claude model is never called through OpenRouter.
refuse_claude_openrouter <- function(m) {
  if (grepl("openrouter", m$base_url %||% "", ignore.case = TRUE) &&
      grepl("claude|anthropic", m$id %||% "", ignore.case = TRUE))
    stop("Claude models are not called through OpenRouter: use the Claude API ",
         "(SURVAI_PROFILE home or home_sonnet).", call. = FALSE)
  invisible(m)
}

# One role of a profile with its format, base_url and api_args, each the role's own where it has one,
#   else the profile's. A setting still holding a <placeholder> stops with its name.
profile_model <- function(profile = MODEL_PROFILE, role) {
  p = MODEL_PROFILES[[profile]]
  m = p[[role]]
  if (is.null(m))
    stop("There is no '", role, "' role in profile '", profile, "' in MODEL_PROFILES (app.R).", call. = FALSE)
  own = names(m)
  m$format = m$format %||% p$format
  m$base_url = m$base_url %||% p$base_url
  m$api_args = m$api_args %||% p$api_args
  unset = placeholders(c(m[names(m) != "key_env"], list(key_env = m$key_env %||% p$key_env)))
  if (length(unset))
    stop("The '", profile, "' profile is not filled in yet: set ",
         paste(ifelse(unset %in% own, paste0(role, "$", unset), unset), collapse = ", "),
         " in MODEL_PROFILES in app.R.", call. = FALSE)
  refuse_claude_openrouter(m)
  # Compared as written everywhere else, so a mistyped format would send one profile to two APIs.
  if (!isTRUE(m$format %in% c("anthropic", "openai")))
    stop("The '", profile, "' profile has format '", m$format, "' in MODEL_PROFILES (app.R): it must be 'anthropic' or 'openai'.", call. = FALSE)
  m
}

# The model a kind of call uses.
call_model_for <- function(profile, kind) profile_model(profile, LLM_ROLE[[kind]])

# The one place an ellmer chat is made from a profile entry: the entry's format decides whether the
#   Claude API or an OpenAI-style endpoint is called. key is the key the calls carry.
profile_ellmer_chat <- function(m, system, key, params, cache, api_args = list()) {
  if (identical(m$format, "anthropic")) {
    return(ellmer::chat_anthropic(system_prompt = system, params = params, model = m$id, cache = cache,
                                  base_url = m$base_url, api_args = api_args,
                                  credentials = function() key, echo = "none"))
  }
  ellmer::chat_openai_compatible(base_url = m$base_url, name = sub("^[a-z]+://([^/]+).*$", "\\1", m$base_url),
                                 system_prompt = system, credentials = function() key, model = m$id,
                                 params = params, api_args = api_args, echo = "none")
}

# A message or a text with the key taken out, before it is shown or written.
hide_key <- function(x, key) if (nzchar(key %||% "")) gsub(key, "[key]", x, fixed = TRUE) else x

# The key of a profile, from the environment variable it names (console, tests, build).
profile_key <- function(profile = MODEL_PROFILE, var = MODEL_PROFILES[[profile]]$key_env) Sys.getenv(var %||% "")

# The key one role's calls carry: the role's own where it names one (embed$key_env), else the key given.
role_key <- function(m, key) if (is.null(m$key_env)) key else profile_key(var = m$key_env)

# The session's key: the one pasted on Start here, held by the shared key box (R/llm.R), else NULL.
session_token <- function(session = shiny::getDefaultReactiveDomain()) if (is.null(session)) "console" else session$token

session_key <- function(token = session_token()) {
  k = key_in_force(token)
  if (is.null(k) || !nzchar(k)) NULL else k
}
# The console's and the tests' way to hold a key for a session, as the key box does.
set_session_key <- function(key, token = session_token()) assign(token, key, envir = .app_keys)

# APP_LLM (R/llm.R, shared) as a profile gives it, for the interviewer and the key box: app.R puts this
#   in its place. All the chat roles are resolved first, so a gap or the guard stops the app at start.
profile_chat_llm <- function(profile = MODEL_PROFILE) {
  roles = purrr::map(rlang::set_names(PROFILE_CHAT_ROLES), function(role) profile_model(profile, role))
  m = roles$interviewer
  list(format = m$format, base_url = m$base_url,
       key_var = m$key_env %||% MODEL_PROFILES[[profile]]$key_env, model = m$id,
       max_tokens = 4000, timeout = 120, cache = if (identical(m$format, "anthropic")) "5m" else "none")
}

# ---- the key box's check ----------------------------------------------------------------------------

# A key that belongs to the other provider is refused in words before any call, so it is never sent to
#   the wrong one. Each distinct chat model is then asked for: on the Claude API's model route, any
#   other endpoint through check_connection(). The first failure is returned.
SURVAI_ANTHROPIC_KEY <- "This is an Anthropic key, but this copy is set to another endpoint."
SURVAI_OPENROUTER_KEY <- "This is an OpenRouter key. This copy of SurvAI calls Claude on the Claude API and needs an Anthropic key (it starts with sk-ant-)."
survai_key_check <- function(key, cfg = APP_LLM,
                             models = unique(purrr::map_chr(PROFILE_CHAT_ROLES,
                                                            function(role) profile_model(role = role)$id)),
                             get = survai_get) {
  claude = grepl("api[.]anthropic[.]com", cfg$base_url %||% "")
  if (claude && grepl("^sk-or-", key)) return(list(ok = FALSE, message = SURVAI_OPENROUTER_KEY))
  if (!claude && grepl("^sk-ant-", key)) return(list(ok = FALSE, message = SURVAI_ANTHROPIC_KEY))
  one = function(id) {
    m = utils::modifyList(cfg, list(model = id))
    if (claude) claude_key_check(key, m, get) else check_connection(key, m)
  }
  last = purrr::reduce(models, function(prev, id) if (!is.null(prev) && !isTRUE(prev$ok)) prev else one(id),
                       .init = NULL)
  if (!isTRUE(last$ok)) return(last)
  list(ok = TRUE, message = paste0(if (claude) "Connected to the Claude API. " else "Connected. ",
                                   paste(models, collapse = " and "),
                                   if (length(models) > 1) " are available." else " is available."))
}

# The Claude API: GET /models/{id} is 200 for a working key and a model it lists, 401 for a wrong key,
#   404 for an unknown model. No prompt is sent and it costs nothing. This is the API's own route, so
#   it takes the anthropic-version header (survai_get()).
ANTHROPIC_VERSION <- "2026-10-21"
claude_key_check <- function(key, cfg, get = survai_get) {
  r = get(paste0(cfg$base_url, "/models/", cfg$model), key)
  if (is.na(r$status))
    return(list(ok = FALSE, message = paste0("The Claude API could not be reached: ", substr(hide_key(r$error %||% "", key), 1, 200))))
  if (r$status == 401L) return(list(ok = FALSE, message = "The Claude API does not know this key: check that it was copied whole."))
  if (r$status == 404L)
    return(list(ok = FALSE, message = paste0("The key works, but the Claude API does not list ", cfg$model, ", the model this tool is set to use.")))
  if (r$status != 200L) {
    why = substr(hide_key(r$body$error$message %||% "", key), 1, 200)
    return(list(ok = FALSE, message = paste0("The Claude API answered ", r$status, " for this key.", if (nzchar(why)) paste0(" It said: ", why))))
  }
  list(ok = TRUE, message = paste0("Connected to the Claude API. ", cfg$model, " is available."))
}

# One GET: list(status, body), or status NA with the error. A test passes its own.
survai_get <- function(url, key = NULL) {
  req = httr2::req_error(httr2::req_timeout(httr2::request(url), 30), is_error = function(r) FALSE)
  if (!is.null(key)) req = httr2::req_auth_bearer_token(req, key)
  if (startsWith(url, "https://api.anthropic.com/")) req = httr2::req_headers(req, `anthropic-version` = ANTHROPIC_VERSION)
  r = tryCatch(httr2::req_perform(req), error = function(e) e)
  if (inherits(r, "error")) return(list(status = NA_integer_, body = NULL, error = conditionMessage(r)))
  list(status = httr2::resp_status(r), body = tryCatch(httr2::resp_body_json(r), error = function(e) NULL))
}

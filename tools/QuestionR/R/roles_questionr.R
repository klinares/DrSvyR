# roles_questionr.R for QuestionR
# The team: a postdoc, who does the first pass, and a faculty reviewer, who checks it. Each is an
#   ellmer chat with one tool, btw's btw_tool_skill, which loads the skills of its job from
#   www/skills/; its role file is www/roles/<role>.md. The tool reads and checks every reply, and a
#   refused reply gets the reason back in the same chat. A chat is made by
#   make_chat(role, system_prompt, max_tokens), so a test can hand in a scripted one. The calls'
#   settings, errors and counters are R/llm_questionr.R's. Function definitions and constants only.


# ---- the roles and their models -----------------------------------------------------------

QR_ROLES <- c("postdoc", "faculty")
QR_ROLE_DIR <- file.path("www", "roles")

# Skills a chat may load, in all. Replies a job may give, the first included. Repeat replies a
#   session may spend.
ROLE_MAX_LOADS <- 8L
ROLE_MAX_TIMES <- 3L
ROLE_SESSION_CAP <- 10L
# Requests a chat may make for one message, the tool calls between them included. A model that goes
#   on asking for skills is stopped there, before the next request is sent.
ROLE_MAX_REQUESTS <- 8L

ROLE_TOO_MANY <- "The limit on loading skills is reached. Answer with what you have."
ROLE_NOT_YOURS <- "That skill is not one of yours. Load only those listed in your instructions."
ROLE_NO_ANSWER <- "The assistant kept asking for skills and did not answer."

# The model of the chat (interviewer) and of each role, on APP_LLM's endpoint: chosen[[role]], or
#   APP_LLM's when it is NULL; override, when set, replaces all of them (a home run on a cheaper
#   model). A Claude model is never sent through OpenRouter.
role_models <- function(llm, chosen = list(), override = "", calls = list()) {
  models = purrr::map(purrr::set_names(c("interviewer", QR_ROLES)), function(role) {
    id = if (nzchar(override)) override else chosen[[role]] %||% llm$model
    questionr_model(utils::modifyList(llm, list(model = id)), calls)
  })
  routed = purrr::map_lgl(models, function(m)
    grepl("claude", m$id, ignore.case = TRUE) && grepl("openrouter", m$base_url, ignore.case = TRUE))
  if (any(routed))
    stop("A Claude model is set with an OpenRouter address. Use Claude on Anthropic's own endpoint.", call. = FALSE)
  models
}

# The key box's check: each distinct model asked for in the endpoint's list, with no prompt sent.
check_models <- function(key, ids, cfg = APP_LLM, check = check_connection) {
  out = purrr::map(ids, function(id) check(key, utils::modifyList(cfg, list(model = id))))
  bad = purrr::detect(out, function(r) !isTRUE(r$ok))
  bad %||% list(ok = TRUE, message = paste0("Connected. ", and_list(ids), if (length(ids) == 1L) " is" else " are",
                                            " available."))
}

make_chat_live <- function(models, key = qr_key()) {
  force(models)
  force(key)
  function(role, system_prompt, max_tokens) {
    role = match.arg(role, QR_ROLES)
    qr_chat(models[[role]], system_prompt, max_tokens, key)
  }
}


# ---- one role's chat -----------------------------------------------------------------------

# The folder btw reads the skills from: the renderings, written on first use if the app has not yet.
role_skills_dir <- function() {
  if (!all(file.exists(skill_path(names(SKILLS), RENDERED_SKILLS_DIR)))) render_skills()
  normalizePath(RENDERED_SKILLS_DIR, winslash = "/", mustWork = FALSE)
}

role_skill_line <- function(name)
  paste0("- ", name, ": ", read_reflex_file(SKILLS[[name]]$file)$description)

# The role file, then the skills the chat may load: btw's skill tool does not name them.
role_system <- function(role, skills)
  paste(c(readLines(file.path(QR_ROLE_DIR, paste0(role, ".md")), encoding = "UTF-8", warn = FALSE),
          "", "## Skills you can load with btw_tool_skill", purrr::map_chr(skills, role_skill_line)),
        collapse = "\n")

# The line of a task message that names the skills of the job; skills is skills_for()'s result.
skills_line <- function(skills)
  paste0("SKILLS\nLoad these with btw_tool_skill, all in one go, before you answer: ",
         paste(skills$required, collapse = ", "), ".",
         if (length(skills$optional))
           paste0("\nLoad these as well, only where the questions call for them: ",
                  paste(skills$optional, collapse = ", "), "."))

# A new chat for a role that may load the named skills and no other, at most ROLE_MAX_LOADS times,
#   in at most ROLE_MAX_REQUESTS requests a message.
role_chat <- function(role, skills, make_chat, max_tokens) {
  old = options(btw.skills.paths = role_skills_dir())
  on.exit(options(old), add = TRUE)
  chat = make_chat(role, role_system(role, skills), max_tokens)
  chat$register_tools(unname(btw::btw_tools("btw_tool_skill")))
  used = new.env(parent = emptyenv())
  used$loads = 0L
  used$requests = 0L
  # ellmer's tool loop has no limit of its own; an error raised before a request ends it. A request
  #   whose new turn holds no tool result is a new message.
  chat$on_request_start(function(turns) {
    back = purrr::some(turns[[length(turns)]]@contents, function(x) S7::S7_inherits(x, ellmer::ContentToolResult))
    used$requests = if (back) used$requests + 1L else 1L
    if (used$requests > ROLE_MAX_REQUESTS) stop(errorCondition(ROLE_NO_ANSWER, class = "qr_request_cap"))
  })
  chat$on_tool_request(function(request) {
    used$loads = used$loads + 1L
    if (used$loads > ROLE_MAX_LOADS) ellmer::tool_reject(ROLE_TOO_MANY)
    if (!isTRUE(request@arguments$name %in% skills)) ellmer::tool_reject(ROLE_NOT_YOURS)
  })
  chat
}

# The skills a chat has loaded, from the tool results it holds.
role_loaded <- function(chat) {
  contents = unlist(purrr::map(chat$get_turns(), function(t) t@contents), recursive = FALSE)
  results = purrr::keep(contents %||% list(), function(x)
    S7::S7_inherits(x, ellmer::ContentToolResult) && is.null(x@error))
  as.character(unique(unlist(purrr::map(results, function(x) x@request@arguments$name))))
}


# ---- turns -----------------------------------------------------------------------------------

# One message to each chat, together in this one R process, and a wait that ends by the clock:
#   each reply's text, or the error it met.
role_send <- function(chats, says, wait) {
  state = new.env()
  state$out = vector("list", length(chats))
  state$done = rep(FALSE, length(chats))
  settle = function(i, value) { state$out[[i]] = value; state$done[[i]] = TRUE }
  purrr::iwalk(chats, function(chat, i)
    tryCatch(promises::then(chat$chat_async(says[[i]]),
                            onFulfilled = function(v) settle(i, list(text = as.character(v))),
                            onRejected = function(e) settle(i, e)),
             error = function(e) settle(i, e)))
  deadline = Sys.time() + wait
  # A purrr search, not a loop: the count of turns is only a bound far past the deadline. ellmer
  #   warns of a refused skill or a cut-off reply, both of which the tool reads for itself.
  suppressWarnings(purrr::detect(seq_len(1e7), function(k) {
    later::run_now(timeoutSecs = 0.2)
    all(state$done) || Sys.time() > deadline
  }))
  purrr::map(state$out, function(x) x %||% simpleError("No answer came back in time."))
}

# An error from the endpoint as qr_refuse() words it, with any key taken out.
role_error <- function(e, chat, key)
  tryCatch(qr_refuse(e, list(id = chat$get_model()), key), error = function(x) x)

# A job's reply, judged: list(done = the result or the error that ends the job), or
#   list(reason =, raw =) for a reply that is sent back. A reply cut off at the ceiling ends the job.
role_judge <- function(job, out, key) {
  served = paste0("[", job$chat$get_model(), "] ")
  fail = function(msg, class = NULL, raw = NULL)
    tryCatch(llm_fail(msg, class = class, raw = raw), error = function(e) e)
  if (inherits(out, "qr_request_cap")) return(list(done = fail(paste0(served, ROLE_NO_ANSWER))))
  if (inherits(out, "error")) return(list(done = role_error(out, job$chat, key)))
  raw = out$text
  if (identical(job$chat$last_turn()@finish_reason, "max_tokens"))
    return(list(done = fail(paste0(served, "The reply reached the token limit without finishing, so it was cut off."),
                            class = "llm_truncated", raw = raw)))
  missing = setdiff(job$needs, role_loaded(job$chat))
  if (length(missing))
    return(list(reason = paste0("You have not loaded these skills: ", paste(missing, collapse = ", "),
                                ". Load them with btw_tool_skill, all in one go."), raw = raw))
  reply = clean_model_reply(raw)
  obj = tryCatch(parse_json_block(reply), error = function(e) e)
  if (inherits(obj, "error")) return(list(reason = substr(conditionMessage(obj), 1, 300), raw = raw))
  # An object holding only empty lists ({"instrument": []}: no point about the whole) is an answer,
  #   which the validator judges.
  if (length(unlist(obj)) && is_placeholder_reply(obj))
    return(list(reason = "The reply is the example template, not an answer.", raw = raw))
  bad = tryCatch({ job$validate(obj); NULL }, error = function(e) conditionMessage(llm_root_cause(e)))
  if (!is.null(bad)) return(list(reason = bad, raw = raw))
  list(done = list(obj = obj, raw = raw, finish = job$chat$last_turn()@finish_reason))
}

# A finished job as the record call_result() makes, with what a turn of the team adds: the role,
#   the model, the prompt's hash, the message sent, the skills loaded and the requests it took.
role_record <- function(job, s) {
  turns = job$chat$get_turns()
  turns = if (s$from < length(turns)) turns[seq.int(s$from + 1L, length(turns))] else list()
  answers = purrr::keep(turns, function(t) S7::S7_inherits(t, ellmer::AssistantTurn))
  tokens = tryCatch(as.list(purrr::reduce(purrr::map(answers, function(t) t@tokens), `+`)), error = function(e) NULL)
  seconds = as.numeric(difftime(Sys.time(), s$started, units = "secs"))
  out = s$done
  if (!inherits(out, "error")) out = c(out, list(seconds = seconds))
  record = call_result(out, seconds, job$step %||% "draft")
  record$tokens = tokens
  record$attempts = s$attempts
  record$refused = s$refused
  c(record, list(role = job$role, model = job$chat$get_model(), user = job$say,
                 hash = prompt_hash(job$chat$get_system_prompt(), job$say), skills = role_loaded(job$chat),
                 requests = length(answers)))
}

# Sends each job's message and checks what comes back. A job is a list of chat (role_chat()), role,
#   say (the message), validate (stops with the reason), needs (the skills it must have loaded) and
#   step ("draft" or "evaluate", for the advice on a cut-off reply). Messages go up to
#   REVIEW_AT_ONCE together. A refused reply gets the reason back in the same chat, at most
#   max_times replies a job; an HTTP error or a cut-off reply ends the job (ellmer has already tried
#   a transient error again). Returns one record per job, in order.
role_turns <- function(jobs, max_times = ROLE_MAX_TIMES, session_cap = ROLE_SESSION_CAP,
                       wait = 2 * LLM_TIMEOUT_S + 60) {
  token = llm_session_id()
  key = c(known_keys(token), "no key is held")[[1]]
  used = llm_retries_used()
  old = options(ellmer_timeout_s = LLM_TIMEOUT_S, btw.skills.paths = role_skills_dir())
  on.exit(options(old), add = TRUE)
  capped = function(reason = NULL)
    tryCatch(llm_fail(paste0("The session's retry cap of ", session_cap, " is reached. The prompt or the endpoint ",
                             "needs attention; more attempts would spend quota without diagnosing it.",
                             if (!is.null(reason)) paste0(" The last reply was refused: ", reason)),
                      class = "llm_client_error"), error = function(e) e)
  start = list(repeats = 0L, jobs = purrr::map(jobs, function(j)
    list(say = paste0(j$say, "\n\n", QR_JSON_QUOTE_RULE), done = NULL, attempts = 0L, refused = list(),
         reason = NULL, from = length(j$chat$get_turns()), started = Sys.time())))
  end = purrr::reduce(seq_len(max_times), function(st, round) {
    open = which(purrr::map_lgl(st$jobs, function(s) is.null(s$done)))
    if (!length(open)) return(st)
    left = session_cap - used - st$repeats
    go = if (round == 1L) { if (left > 0L) open else integer(0) } else utils::head(open, max(0L, left))
    st$jobs[setdiff(open, go)] = purrr::map(st$jobs[setdiff(open, go)], function(s) {
      s$done = capped(s$reason)
      s
    })
    if (!length(go)) return(st)
    if (round > 1L) st$repeats = st$repeats + length(go)
    groups = split(go, ceiling(seq_along(go) / REVIEW_AT_ONCE))
    outs = unlist(purrr::map(unname(groups), function(at)
      role_send(purrr::map(jobs[at], "chat"), purrr::map(st$jobs[at], "say"), wait)), recursive = FALSE)
    st$jobs[go] = purrr::map2(go, outs, function(i, out) {
      s = st$jobs[[i]]
      s$attempts = s$attempts + 1L
      got = role_judge(jobs[[i]], out, key)
      if (!is.null(got$done)) {
        s$done = got$done
        if (inherits(got$done, "error")) s$refused = c(s$refused, substr(conditionMessage(got$done), 1, 300))
        return(s)
      }
      s$reason = got$reason
      s$refused = c(s$refused, substr(got$reason, 1, 300))
      if (round == max_times)
        s$done = tryCatch(llm_fail(paste0("[", jobs[[i]]$chat$get_model(), "] ", got$reason), raw = got$raw),
                          error = function(e) e)
      else s$say = paste0("Your reply was refused: ", got$reason, " Then reply with only the corrected JSON object.")
      s
    })
    st
  }, .init = start)
  llm_add_retries(end$repeats)
  purrr::map2(jobs, end$jobs, role_record)
}

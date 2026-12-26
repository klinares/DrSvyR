# scripted_chat.R: a model that says what a test tells it to. The replies are served by
# httr2::with_mocked_responses() in place of the endpoint; ellmer's request building, tool loop and
# btw's skill tool are real. The base address is a dead local port, so a missed mock cannot reach a
# provider. Streaming is not covered. Definitions only. Adapted from SurvAI/tests/scripted_chat.R.
#
#   s <- scripted_chat(list(say_tools(btw_tool_skill = skill_call("survey-mode")), say("{}")))
#   s$run(role_turns(list(job)))     replies in the order listed, for one chat at a time
#
#   t <- scripted_team(function(role, text) list(items = list()))
#   t$run(run_write(form, t$make_chat))
# Chats run side by side, so scripted_team() picks each reply by the role and the message, not by
# order: a message that names skills is first answered by loading them, then by answer(role, text).
# answer() may return a list (sent as JSON) or a reply made by say() and the rest.
#
#   s$left()        replies not used
#   s$bodies        each request body, as a list
#   s$text(i)       every string in the bodies numbered i (all by default), as one string
#   s$tools(i)      the tool names offered in request i
#   s$roles, s$chats   what make_chat was asked for, and the chats it made
#   t$asked         each call of answer(), as list(role, text)

SCRIPTED_URL <- "http://127.0.0.1:9/v1"

scripted_reply <- function(...) structure(list(...), class = "scripted_reply")

# cut = TRUE: the reply stops at the token limit.
say <- function(content, cut = FALSE) scripted_reply(kind = "text", content = content, cut = cut)

say_reply <- function(x) say(as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", na = "null")))

# One reply that calls tools: each argument is one call, named by its tool.
say_tools <- function(...) scripted_reply(kind = "tools", calls = list(...))

# The endpoint refuses the request with this HTTP status.
say_status <- function(status) scripted_reply(kind = "status", status = status)

# The arguments btw's skill tool is called with.
skill_call <- function(name) list(name = name, `_intent` = "test")

load_skills <- function(names)
  do.call(say_tools, purrr::set_names(purrr::map(names, skill_call), rep("btw_tool_skill", length(names))))

scripted_body <- function(reply, i, format) {
  ids <- function() paste0("call_", i, "_", seq_along(reply$calls))
  if (format == "anthropic") {
    content <- if (reply$kind == "text") {
      list(list(type = "text", text = reply$content))
    } else {
      unname(purrr::pmap(list(ids(), names(reply$calls), reply$calls), function(id, name, args)
        list(type = "tool_use", id = id, name = name, input = args)))
    }
    return(list(type = "message", role = "assistant", content = content,
                stop_reason = if (reply$kind == "tools") "tool_use" else if (reply$cut) "max_tokens" else "end_turn",
                usage = list(input_tokens = 1, output_tokens = 1)))
  }
  calls <- if (reply$kind == "tools") {
    unname(purrr::pmap(list(ids(), names(reply$calls), reply$calls), function(id, name, args)
      list(id = id, type = "function",
           `function` = list(name = name, arguments = as.character(jsonlite::toJSON(args, auto_unbox = TRUE))))))
  }
  list(choices = list(list(
    index = 0, finish_reason = if (!is.null(calls)) "tool_calls" else if (reply$cut) "length" else "stop",
    message = purrr::compact(list(role = "assistant", content = if (reply$kind == "text") reply$content,
                                  tool_calls = calls)))),
    usage = list(prompt_tokens = 1, completion_tokens = 1, total_tokens = 2))
}

# The state both kinds share; reply(body) gives the reply to one request.
scripted_server <- function(reply, format) {
  s <- new.env(parent = emptyenv())
  s$used <- 0L
  s$bodies <- list()
  s$urls <- character()
  s$roles <- character()
  s$chats <- list()
  s$ceilings <- integer()
  mock <- function(req) {
    s$used <- s$used + 1L
    i <- s$used
    s$bodies[[i]] <- req$body$data
    s$urls <- c(s$urls, req$url)
    out <- reply(req$body$data)
    if (is.null(out)) return(httr2::response(status_code = 400))
    if (out$kind == "status") return(httr2::response(status_code = out$status))
    httr2::response_json(body = scripted_body(out, i, format))
  }
  s$make_chat <- function(role, system_prompt, max_tokens) {
    params <- ellmer::params(max_tokens = max_tokens)
    chat <- if (format == "anthropic") {
      ellmer::chat_anthropic(system_prompt = system_prompt, model = "claude-test", params = params,
                             base_url = SCRIPTED_URL, credentials = function() "test", echo = "none")
    } else {
      ellmer::chat_openai_compatible(SCRIPTED_URL, system_prompt = system_prompt, model = "scripted-model",
                                     params = params, credentials = function() "test", echo = "none")
    }
    s$roles <- c(s$roles, role)
    s$chats <- c(s$chats, list(chat))
    s$ceilings <- c(s$ceilings, max_tokens)
    chat
  }
  s$run <- function(code) httr2::with_mocked_responses(mock, code)
  s$text <- function(i = seq_along(s$bodies)) paste(unlist(s$bodies[i], use.names = FALSE), collapse = "\n")
  s$tools <- function(i) purrr::map_chr(s$bodies[[i]]$tools, function(t) t$`function`$name %||% t$name)
  s
}

scripted_chat <- function(replies, format = c("openai", "anthropic")) {
  format <- match.arg(format)
  s <- NULL
  s <- scripted_server(function(body) if (s$used <= length(replies)) replies[[s$used]], format)
  s$left <- function() max(0L, length(replies) - s$used)
  s
}

# The text of a message in either wire format; "" for one that holds tool results only.
message_text <- function(m) {
  if (is.character(m$content)) return(paste(m$content, collapse = "\n"))
  paste(unlist(purrr::map(m$content, function(x) if (identical(x$type, "text")) x$text)), collapse = "\n")
}

# The system prompt of a request, in either format.
body_system <- function(body) {
  if (!is.null(body$system))
    return(if (is.character(body$system)) paste(body$system, collapse = "\n")
           else paste(purrr::map_chr(body$system, function(x) x$text), collapse = "\n"))
  message_text(purrr::detect(body$messages, function(m) identical(m$role, "system")))
}

scripted_team <- function(answer, format = c("openai", "anthropic"), load = TRUE) {
  format <- match.arg(format)
  t <- NULL
  reply <- function(body) {
    role <- if (grepl("# Role: faculty", body_system(body), fixed = TRUE)) "faculty" else "postdoc"
    said <- purrr::keep(body$messages, function(m) identical(m$role, "user") && nzchar(message_text(m)))
    text <- message_text(said[[length(said)]])
    last <- body$messages[[length(body$messages)]]
    asked <- identical(last$role, "user") && nzchar(message_text(last))
    named <- regmatches(text, regexpr("(?<=before you answer: )[a-z, -]+(?=\\.)", text, perl = TRUE))
    if (load && asked && length(named)) return(load_skills(strsplit(named, ", ", fixed = TRUE)[[1]]))
    t$asked <- c(t$asked, list(list(role = role, text = text)))
    out <- answer(role, text)
    if (inherits(out, "scripted_reply")) out else say_reply(out)
  }
  t <- scripted_server(reply, format)
  t$asked <- list()
  t
}

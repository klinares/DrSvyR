# scripted_chat.R: a model that says what a test tells it to. The replies are served by
# httr2::with_mocked_responses() in place of the endpoint; ellmer's request building, tool loop and
# structured parsing are real. The base address is a dead local port, so a missed mock cannot reach a
# provider. Streaming is not covered. Definitions only.
#
#   s <- scripted_chat(list(say_tools(search_report = list(query = "strata")), say("Done."),
#                           say_reply(list(decision = "approve"))))
#   s$run(role_faculty(ctx, "design", s$make_chat))
#   s$left()        replies not used
#   s$bodies        each request body, as a list
#   s$text(i)       every string in the bodies numbered i (all by default), as one string
#   s$tools(i)      the tool names offered in request i
#   s$roles, s$chats   what make_chat was asked for, and the chats it made

SCRIPTED_URL <- "http://127.0.0.1:9/v1"

say <- function(content) list(kind = "text", content = content)

# A structured reply: the list is sent as the JSON text of the answer.
say_reply <- function(x) {
  say(as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", na = "null")))
}

# One reply that calls tools: each argument is one call, named by its tool.
say_tools <- function(...) list(kind = "tools", calls = list(...))

# The endpoint refuses the request with this HTTP status.
say_status <- function(status) list(kind = "status", status = status)

# The arguments btw's tools require besides their own.
skill_call <- function(name) list(name = name, `_intent` = "test")

scripted_arguments <- function(args) {
  if (!length(args)) return("{}")
  as.character(jsonlite::toJSON(args, auto_unbox = TRUE, null = "null"))
}

scripted_body <- function(reply, i, format) {
  ids <- function() paste0("call_", i, "_", seq_along(reply$calls))
  if (format == "anthropic") {
    content <- if (reply$kind == "text") {
      list(list(type = "text", text = reply$content))
    } else {
      unname(purrr::pmap(list(ids(), names(reply$calls), reply$calls), function(id, name, args) {
        list(type = "tool_use", id = id, name = name,
             input = if (length(args)) args else structure(list(), names = character()))
      }))
    }
    return(list(type = "message", role = "assistant", content = content,
                stop_reason = if (reply$kind == "text") "end_turn" else "tool_use",
                usage = list(input_tokens = 1, output_tokens = 1)))
  }
  calls <- if (reply$kind == "tools") {
    unname(purrr::pmap(list(ids(), names(reply$calls), reply$calls), function(id, name, args) {
      list(id = id, type = "function",
           `function` = list(name = name, arguments = scripted_arguments(args)))
    }))
  }
  list(choices = list(list(
    index = 0, finish_reason = if (is.null(calls)) "stop" else "tool_calls",
    message = purrr::compact(list(role = "assistant",
                                  content = if (reply$kind == "text") reply$content,
                                  tool_calls = calls)))),
    usage = list(prompt_tokens = 1, completion_tokens = 1, total_tokens = 2))
}

scripted_chat <- function(replies, format = c("openai", "anthropic")) {
  format <- match.arg(format)
  s <- new.env(parent = emptyenv())
  s$used <- 0L
  s$bodies <- list()
  s$urls <- character()
  s$roles <- character()
  s$chats <- list()

  mock <- function(req) {
    s$used <- s$used + 1L
    s$bodies[[s$used]] <- req$body$data
    s$urls <- c(s$urls, req$url)
    if (s$used > length(replies)) return(httr2::response(status_code = 400))
    if (replies[[s$used]]$kind == "status") {
      return(httr2::response(status_code = replies[[s$used]]$status))
    }
    httr2::response_json(body = scripted_body(replies[[s$used]], s$used, format))
  }

  s$make_chat <- function(role, system_prompt) {
    chat <- if (format == "anthropic") {
      ellmer::chat_anthropic(system_prompt = system_prompt, model = profile_model(role = role)$id,
                             base_url = SCRIPTED_URL, credentials = function() "test",
                             echo = "none")
    } else {
      ellmer::chat_openai_compatible(SCRIPTED_URL, system_prompt = system_prompt,
                                     model = profile_model(role = role)$id,
                                     credentials = function() "test", echo = "none")
    }
    s$roles <- c(s$roles, role)
    s$chats <- c(s$chats, list(chat))
    chat
  }
  s$run <- function(code) httr2::with_mocked_responses(mock, code)
  s$left <- function() length(replies) - s$used
  s$text <- function(i = seq_along(s$bodies)) {
    paste(unlist(s$bodies[i], use.names = FALSE), collapse = "\n")
  }
  s$tools <- function(i) {
    purrr::map_chr(s$bodies[[i]]$tools, function(t) t$`function`$name %||% t$name)
  }
  s
}

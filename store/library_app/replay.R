# replay.R: a stand-in for a chat model, for tests. It answers POST <base>/chat/completions in the
#   OpenAI-compatible form from a script of replies kept in a JSON file, streamed or whole as asked.
#   The replies in recorded/ were written by hand in the provider's format: they are not a model's own
#   words, and they test the wiring (tool calls, results, display), not how well a model searches.
# The reply sent is chosen by how many assistant messages follow the last user message in the request.
# replay_serve(script, port) blocks; run it in a background R process (callr::r_bg).

replay_chunk <- function(delta, finish = NULL) jsonlite::toJSON(list(
  id = "replay", object = "chat.completion.chunk", created = 0L, model = "replay",
  choices = list(list(index = 0L, delta = delta, finish_reason = finish))), auto_unbox = TRUE, null = "null")

replay_body <- function(step, stream) {
  calls = lapply(seq_along(step$tool_calls), function(i) list(
    index = i - 1L, id = paste0("call_", step$n, "_", i), type = "function",
    `function` = list(name = step$tool_calls[[i]]$name, arguments = as.character(jsonlite::toJSON(step$tool_calls[[i]]$arguments, auto_unbox = TRUE)))))
  finish = if (length(calls)) "tool_calls" else "stop"
  if (!isTRUE(stream)) {
    msg = c(list(role = "assistant", content = step$text), if (length(calls)) list(tool_calls = lapply(calls, function(x) x[-1])))
    return(list(type = "application/json", body = jsonlite::toJSON(list(
      id = "replay", object = "chat.completion", created = 0L, model = "replay",
      choices = list(list(index = 0L, message = msg, finish_reason = finish)),
      usage = list(prompt_tokens = 0L, completion_tokens = 0L, total_tokens = 0L)), auto_unbox = TRUE, null = "null")))
  }
  words = if (is.null(step$text)) character() else regmatches(step$text, gregexpr("\\S+\\s*", step$text))[[1]]
  parts = c(list(replay_chunk(list(role = "assistant", content = ""))),
            lapply(words, function(w) replay_chunk(list(content = w))),
            if (length(calls)) list(replay_chunk(list(tool_calls = calls))),
            list(replay_chunk(structure(list(), names = character()), finish)))
  list(type = "text/event-stream", body = paste0(paste0("data: ", unlist(parts), "\n\n", collapse = ""), "data: [DONE]\n\n"))
}

replay_serve <- function(script, port) {
  steps = jsonlite::fromJSON(script, simplifyVector = FALSE)$replies
  steps = lapply(seq_along(steps), function(i) c(steps[[i]], list(n = i)))
  app = list(call = function(req) {
    if (!grepl("/chat/completions$", req$PATH_INFO)) return(list(status = 404L, headers = list("Content-Type" = "text/plain"), body = "not found"))
    body = jsonlite::fromJSON(paste(req$rook.input$read_lines(), collapse = "\n"), simplifyVector = FALSE)
    roles = vapply(body$messages, function(m) m$role, "")
    after = if (any(roles == "user")) roles[seq_along(roles) > max(which(roles == "user"))] else roles
    step = steps[[min(sum(after == "assistant") + 1L, length(steps))]]
    out = replay_body(step, body$stream)
    list(status = 200L, headers = list("Content-Type" = out$type), body = out$body)
  })
  httpuv::runServer("127.0.0.1", port, app)
}

source("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/btw_load.R")
setwd("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/btw_proj")
options(btw.client.quiet = TRUE)
log <- new.env(); log$calls <- character()
# Offline stand-in for an ellmer Chat: records what btw gives it, never contacts a model
FakeChat <- R6::R6Class("Chat", public = list(
  sys = NULL, tools = list(), turns = list(), script = NULL,
  initialize = function(script) self$script <- script,
  set_system_prompt = function(x) self$sys <- x,
  get_system_prompt = function() self$sys,
  set_tools = function(x) self$tools <- stats::setNames(x, vapply(x, function(t) t@name, "")),
  get_tools = function() self$tools,
  chat = function(prompt) {
    reply <- self$script(self, prompt)
    self$turns <- list(ellmer::UserTurn(list(ellmer::ContentText(prompt))), ellmer::AssistantTurn(list(ellmer::ContentText(reply))))
    reply
  },
  last_turn = function() self$turns[[length(self$turns)]],
  get_turns = function() self$turns,
  set_turns = function(x) self$turns <- x,
  get_tokens = function() data.frame(input = 0, output = 0),
  get_provider = function() ellmer::Provider(name = "fake", model = "fake", base_url = "http://127.0.0.1:9"),
  get_model = function() "fake"
))
script <- function(self, prompt) {
  who <- if (grepl("MARKER-POSTDOC", self$sys)) "postdoc" else if (grepl("MARKER-FACULTY", self$sys)) "faculty" else "other"
  log$calls <- c(log$calls, sprintf("%s pid=%d depth=%d tools=%s", who, Sys.getpid(), sys.nframe(), paste(names(self$tools), collapse = ",")))
  if (who == "postdoc" && "btw_tool_agent_faculty_reviewer" %in% names(self$tools)) {
    res <- self$tools[["btw_tool_agent_faculty_reviewer"]](prompt = "check this")
    return(paste("postdoc got:", res@value))
  }
  paste(who, "done")
}
options(btw.client = FakeChat$new(script))
cat("parent pid", Sys.getpid(), "\n")
tl <- suppressWarnings(btw_tools("agent"))
cat("agent group:", names(setNames(tl, vapply(tl, function(t) t@name, ""))), sep = "\n  ")
pd <- suppressWarnings(btw_agent_tool(".btw/agents/postdoc.md"))
r <- pd(prompt = "estimate the mean")
cat("\nRESULT:\n", r@value, "\n")
cat(log$calls, sep = "\n")
cat("\nfaculty given tools:", "see above", "\n")
nt <- btw_agent_tool(".btw/agents/no_tools.md")
log$calls <- character(); invisible(nt(prompt = "x"))
cat("\n== agent with no tools field (btw.md tools_default = docs):\n", log$calls, "\n")
file.rename("btw.md", "btw.md.off")
log$calls <- character(); invisible(btw_agent_tool(".btw/agents/no_tools.md")(prompt = "x"))
cat("\n== same, no btw.md and no btw.tools option:\n", log$calls, "\n")
file.rename("btw.md.off", "btw.md")
# built-in generic subagent: chosen tools, resume, recursion guard
sub <- btw:::btw_tool_agent_subagent_impl
a <- sub("first", tools = "env"); b <- sub("second", session_id = a@session_id)
cat("\nsubagent session reused:", identical(a@session_id, b@session_id), a@session_id, "\n")
cat("sessions held in package environment:", length(ls(btw:::.btw_subagent_sessions)), "\n")
print(tryCatch(sub("x", tools = "agent"), error = conditionMessage))

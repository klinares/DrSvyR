source("ver_btw_load.R"); setwd("ver_btw_proj"); L <- new.env(); L$x <- list()
Fake <- R6::R6Class("Chat", public=list(sys="", tl=list(), tn=list(), set_system_prompt=\(x) self$sys <- x, get_system_prompt=\() self$sys, set_tools=\(x) self$tl <- x, get_tools=\() setNames(self$tl, nm(self$tl)),
 chat=\(p){ n <- nm(self$tl); L$x <- c(L$x, list(list(who=substring(self$sys, nchar(self$sys)-8), pid=Sys.getpid(), tools=n))); self$tn <- c(self$tn, list(ellmer::UserTurn(list(ellmer::ContentText(p))), ellmer::AssistantTurn(list(ellmer::ContentText(paste("reply to", p, "| history", length(self$tn)))))))
   if (length(L$x) < 6 && "btw_tool_agent_postdoc" %in% n) invisible(self$get_tools()[["btw_tool_agent_postdoc"]](prompt="again")); "ok"},
 last_turn=\() self$tn[[length(self$tn)]], get_turns=\() self$tn, set_turns=\(x) self$tn <- x, get_tokens=\() data.frame(input=0), get_provider=\() ellmer::Provider(name="fake",model="fake",base_url="http://127.0.0.1:9"), get_model=\() "fake"))
options(btw.client=Fake$new()); A <- \(p) suppressWarnings(btw_agent_tool(p)); go <- \(t, ...) {L$x <- list(); r <- msg(t(...)); if (is.character(r)) print(r); if (!length(L$x)) L$x <- list(list(tools="NOT REACHED")); r}
cat("pid", Sys.getpid(), "\n")
r <- go(A(".btw/agents/notools.md"), prompt="p"); cat("notools gets", length(L$x[[1]]$tools), ":", L$x[[1]]$tools, "\n"); cat(r@value, "\n")
r <- go(A(file.path(S,"ver_btw_proj/.claude/agents/cc.md")), prompt="p"); cat("claude agent gets", length(L$x[[1]]$tools), "run_r:", "btw_tool_run_r" %in% L$x[[1]]$tools, "\n")
options(btw.run_r.enabled=FALSE); r <- go(A(".btw/agents/notools.md"), prompt="p"); cat("with btw.run_r.enabled=FALSE run_r still given:", "btw_tool_run_r" %in% L$x[[1]]$tools, "\n"); options(btw.run_r.enabled=NULL)

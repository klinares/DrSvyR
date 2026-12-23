source("ver_btw_load.R"); setwd("ver_btw_proj"); L <- new.env(); L$x <- list()
Fake <- R6::R6Class("Chat", public=list(sys="", tl=list(), tn=list(), set_system_prompt=\(x) self$sys <- x, get_system_prompt=\() self$sys, set_tools=\(x) self$tl <- x, get_tools=\() setNames(self$tl, nm(self$tl)),
 chat=\(p){ n <- nm(self$tl); L$x <- c(L$x, list(list(who=substring(self$sys, nchar(self$sys)-8), pid=Sys.getpid(), tools=n))); self$tn <- c(self$tn, list(ellmer::UserTurn(list(ellmer::ContentText(p))), ellmer::AssistantTurn(list(ellmer::ContentText(paste("reply to", p, "| history", length(self$tn)))))))
   if (length(L$x) < 6 && "btw_tool_agent_postdoc" %in% n) invisible(self$get_tools()[["btw_tool_agent_postdoc"]](prompt="again")); "ok"},
 last_turn=\() self$tn[[length(self$tn)]], get_turns=\() self$tn, set_turns=\(x) self$tn <- x, get_tokens=\() data.frame(input=0), get_provider=\() ellmer::Provider(name="fake",model="fake",base_url="http://127.0.0.1:9"), get_model=\() "fake"))
options(btw.client=Fake$new()); A <- \(p) suppressWarnings(btw_agent_tool(p)); go <- \(t, ...) {L$x <- list(); r <- msg(t(...)); if (is.character(r)) print(r); if (!length(L$x)) L$x <- list(list(tools="NOT REACHED")); r}
cat("pid", Sys.getpid(), "\n")
r <- go(A(".btw/agents/notools.md"), prompt="p"); cat("notools gets", length(L$x[[1]]$tools), ":", L$x[[1]]$tools, "\n"); cat(r@value, "\n")
r <- go(A(".claude/agents/cc.md"), prompt="p"); cat("claude agent gets", length(L$x[[1]]$tools), "run_r:", "btw_tool_run_r" %in% L$x[[1]]$tools, "\n")
options(btw.run_r.enabled=FALSE); r <- go(A(".btw/agents/notools.md"), prompt="p"); cat("with btw.run_r.enabled=FALSE run_r still given:", "btw_tool_run_r" %in% L$x[[1]]$tools, "\n"); options(btw.run_r.enabled=NULL)
options(btw.subagent.tools_allowed=c("docs","env")); r <- go(A(".btw/agents/notools.md"), prompt="p"); cat("with tools_allowed:", L$x[[1]]$tools, "\n"); options(btw.subagent.tools_allowed=NULL)
r <- go(A(".btw/agents/postdoc.md"), prompt="start"); cat("self recursion calls:", length(L$x), "\n"); print(if (is.character(r)) r else "ok")
fac <- A(".btw/agents/faculty.md"); r1 <- go(fac, prompt="SECRET user A"); r2 <- go(A(".btw/agents/notools.md"), prompt="user B", session_id=r1@session_id); cat("cross-agent resume:", if (is.character(r2)) r2 else r2@value, "tools", length(L$x[[1]]$tools), "\n")
m <- btw:::.btw_memoids; cat("id space", length(m$adjective)*length(m$noun), "example", r1@session_id, "\n")
set.seed(1); a <- runif(1); set.seed(1); invisible(go(fac, prompt="x")); b <- runif(1); cat("agent call shifts RNG:", a != b, "\n")
my <- ellmer::tool(\() "x", "run script", name="my_registered_script", arguments=list())
r <- go(A(".btw/agents/own.md"), prompt="p"); cat("own tool by name in file:", if (is.character(r)) r else L$x[[1]]$tools, "\n")
options(btw.subagent.tools_default=list(my)); r <- go(A(".btw/agents/notools.md"), prompt="p"); cat("own tool by option:", if (is.character(r)) r else L$x[[1]]$tools, "\n")
options(btw.subagent.tools_allowed=list(my)); r <- go(A(".btw/agents/notools.md"), prompt="p"); cat("own tool default+allowed:", if (is.character(r)) r else L$x[[1]]$tools, "\n")

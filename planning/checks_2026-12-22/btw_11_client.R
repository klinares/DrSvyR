source("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/btw_load.R")
setwd("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/btw_proj")
options(rlang_backtrace_on_error = "full", btw.client.quiet = TRUE)
r <- try(withCallingHandlers(btw_client(), error = function(e) { print(utils::head(rlang::trace_back(), 30)); print(sys.calls()[seq_len(min(30, sys.nframe()))] |> lapply(function(x) substr(deparse(x)[1], 1, 100))) }), silent = FALSE)

S <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad"
tools <- tryCatch(mcptools::mcp_tools(file.path(S, "btw_mcp.json")), error = function(e) e)
if (inherits(tools, "error")) { print(conditionMessage(tools)); quit() }
nm <- vapply(tools, function(t) t@name, "")
cat("tools received over MCP:", length(nm), "\n"); print(nm)
i <- which(nm == "btw_tool_sessioninfo_is_package_installed")
res <- tryCatch(tools[[i]](package_name = "survey"), error = function(e) conditionMessage(e))
print(res)
cat("client pid", Sys.getpid(), "\n")

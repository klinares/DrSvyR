suppressWarnings(suppressMessages(library(ellmer)))
mcptools::mcp_server(tools = list(tool(function() "pong", name = "ping", description = "ping")), session_tools = FALSE)

suppressWarnings(suppressMessages(library(ellmer)))
mcptools::mcp_server(tools=list(tool(\() "pong","ping",name="ping")), session_tools = identical(commandArgs(TRUE)[1],"T"))

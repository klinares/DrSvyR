source("ver_btw_load.R"); if (identical(commandArgs(TRUE)[1],"btw")) btw_mcp_server(c("docs","sessioninfo")) else mcptools::mcp_server(tools=btw_tools("docs","sessioninfo"), session_tools=FALSE)

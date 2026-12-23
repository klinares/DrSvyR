a<-commandArgs(TRUE); writeLines(as.character(Sys.getpid()),file.path(a[1],"mcp_pid.txt"))
mcptools::mcp_server(file.path(a[1],"mcp_tools2.R"),type="http",port=18431,session_tools=FALSE)

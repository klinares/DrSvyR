cat(R.version.string,"\n"); print(.libPaths())
for(p in c("mcptools","ellmer","btw","commons","ragnar","shinychat","plumber","plumber2","httpuv","nanonext","rsconnect")) cat(p, if(nzchar(system.file(package=p))) as.character(packageVersion(p)) else "NOT INSTALLED","\n")
if(nzchar(system.file(package="mcptools"))) {print(getNamespaceExports("mcptools")); print(args(mcptools::mcp_server)); print(args(mcptools::mcp_tools))}
if(nzchar(system.file(package="ellmer"))) print(grep("mcp|tool",getNamespaceExports("ellmer"),value=TRUE))
if(nzchar(system.file(package="btw"))) print(grep("mcp",getNamespaceExports("btw"),value=TRUE))

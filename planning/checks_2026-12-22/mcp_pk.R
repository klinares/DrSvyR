for(p in c("S7","ellmer","btw","shinychat")) {d<-packageDescription(p); cat(p,d$Version,"built",d$Built,"\n")}
print(try(loadNamespace("btw"))); print(environmentName(topenv()))
print(getNamespaceExports("ellmer")[grepl("compat|chat_openai|chat_anthropic",getNamespaceExports("ellmer"))])
print(grep("connect|yml|engine|viewer|header",ls(asNamespace("mcptools")),value=TRUE)); print(system.file("",package="mcptools")); print(list.files(system.file(package="mcptools"),recursive=TRUE))
print(body(mcptools::mcp_server)); print(ls(asNamespace("mcptools")))

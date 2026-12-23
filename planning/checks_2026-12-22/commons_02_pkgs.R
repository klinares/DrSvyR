d <- utils::packageDescription("datadict")
print(unclass(d)[intersect(c("Title","Version","Description","URL","Repository","RemoteType","RemoteRepo","RemoteUsername","RemoteSha","Imports","Suggests","Built"), names(d))])
print(getNamespaceExports("datadict"))
for (f in getNamespaceExports("datadict")) { cat("\n###", f, "\n"); o <- get(f, asNamespace("datadict")); if (is.function(o)) print(args(o)) }
for (p in c("commons","ellmer","shinychat","bslib","duckdb","ragnar","callr","processx","evaluate","httr2","promises","rlang","haven","labelled","survey","srvyr","PracTools","btw","mirai","rsconnect","shiny","coro","later","S7")) cat(p, if (requireNamespace(p, quietly=TRUE)) as.character(utils::packageVersion(p)) else "MISSING", "\n")
cat(R.version.string, "\n")

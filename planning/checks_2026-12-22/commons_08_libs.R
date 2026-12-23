print(.libPaths())
ip <- as.data.frame(utils::installed.packages(fields = "Built")[, c("Package","LibPath","Version","Built")])
print(ip[ip$Package %in% c("S7","shinychat","btw","commons","ellmer","bslib","ragnar","duckdb"), ], row.names = FALSE)
print(utils::packageDescription("shinychat")[["Packaged"]]); print(utils::packageDescription("S7")[["Version"]])

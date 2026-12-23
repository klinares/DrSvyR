print(tryCatch({library(ellmer);loadNamespace("btw")},error=function(e)conditionMessage(e)))
print(packageDescription("btw")[c("Imports","RemoteSha","Repository","Packaged")]); print(packageDescription("S7")$Repository)
print(body(rsconnect::deployAPI)); print(names(formals(rsconnect::deployAPI)))

print(R.version.string)
r <- tryCatch(loadNamespace("btw"), error = function(e) e)
print(r)
if (inherits(r, "error")) { print(conditionMessage(r)); print(r$trace) }
print(packageDescription("S7")[c("Version","Built")])
print(packageDescription("ellmer")[c("Version","Built")])
print(packageDescription("commons")[c("Version","Built","Imports")])

for (p in c("shinychat","btw")) { cat("\n==", p, "\n"); r <- tryCatch({loadNamespace(p); "ok"}, error=function(e) conditionMessage(e)); print(r)
  d <- tryCatch(utils::packageDescription(p), error=function(e) NULL); print(unclass(d)[c("Version","Imports","Built")]) }
cat("dd_path:\n"); print(tryCatch(datadict::dd_path(check = FALSE), error=function(e) conditionMessage(e)))
r <- tryCatch({ library(commons); "commons attaches" }, error=function(e) conditionMessage(e)); print(r)
print(datadict:::dd_path); print(datadict::dd_run); print(datadict::dd_validate_data)

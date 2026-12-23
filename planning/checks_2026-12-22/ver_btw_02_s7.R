library(purrr)
for_gen <- function(p) {ns <- loadNamespace(p); nm <- ls(ns, all.names=TRUE); keep(nm, \(n) inherits(tryCatch(get(n, ns), error=\(e) NULL), "S7_generic")) |> walk(\(n) cat(p, n, ":", names(attributes(get(n, ns))), "\n"))}
walk(c("ellmer","commons"), for_gen)
r <- tryCatch(withCallingHandlers(loadNamespace("btw"), error=\(e) print(utils::tail(sys.calls(), 14) |> map_chr(\(x) substr(deparse(x)[1],1,110)))), error=\(e) NULL)
r <- tryCatch(withCallingHandlers(loadNamespace("shinychat"), error=\(e) print(utils::tail(sys.calls(), 14) |> map_chr(\(x) substr(deparse(x)[1],1,110)))), error=\(e) NULL)
print(utils::packageDescription("ellmer")$Imports); print(utils::packageDescription("shinychat")$Imports)

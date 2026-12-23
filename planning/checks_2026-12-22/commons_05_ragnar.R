b <- deparse(ragnar:::ragnar_store_create_v2 %||% NULL); 
n <- ls(asNamespace("ragnar"), all.names = TRUE)
hits <- purrr::keep(n, \(x) { f <- get(x, asNamespace("ragnar")); is.function(f) && any(grepl("INSTALL|LOAD |extension", deparse(f))) })
print(hits)
purrr::walk(hits, \(x) { d <- deparse(get(x, asNamespace("ragnar"))); cat("##", x, "\n"); cat(grep("INSTALL|LOAD |extension", d, value = TRUE), sep = "\n") })
print(formals(duckdb::duckdb))

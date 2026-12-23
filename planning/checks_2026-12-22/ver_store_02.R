ns <- asNamespace("duckdb")
for (n in c("resolve_storage_home","maybe_storage_location_message","resolve_allow_extensions","home_subdir","shared_home_root","session_home_root")) if (exists(n, ns)) { cat("\n==", n, "\n"); print(get(n, ns)) }
# read-only: which storage home would a default duckdb() choose right now
r <- ns$resolve_storage_home(NULL, NULL); print(r)
x <- asNamespace("ragnar")
for (n in c("ragnar_store_build_index_v2","ragnar_store_create_v2")) { cat("\n==",n,"\n"); b <- deparse(get(n,x)); cat(grep("INSTALL|LOAD|duckdb\\(|dbConnect", b, value=TRUE), sep="\n") }

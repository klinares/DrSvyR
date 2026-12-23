p <- c("ragnar","duckdb","ellmer","btw","commons","rsconnect","pins","vitals","torch")
print(sapply(p, \(x) if (nzchar(system.file(package=x))) as.character(packageVersion(x)) else "NOT installed"))
cat("\n== duckdb()\n"); print(args(duckdb::duckdb))
f <- get("duckdb", asNamespace("duckdb")); print(body(f))
ns <- asNamespace("ragnar")
for (n in c("ragnar_store_connect","ragnar_store_create","ragnar_retrieve","ragnar_retrieve_vss_and_bm25","ragnar_store_build_index")) if (exists(n, ns)) { cat("\n==", n, "\n"); print(get(n, ns)) }
cat("\nrerank/fusion-like names:", grep("rerank|fusion|rrf", ls(ns, all.names=TRUE), value=TRUE, ignore.case=TRUE), "\n")
cat("exports:", sort(getNamespaceExports("ragnar")), sep=" ")
cat("\nrsconnect:", rsconnect:::defaultMaxBundleSize, rsconnect:::defaultMaxBundleFiles, "\n")

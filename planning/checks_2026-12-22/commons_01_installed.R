p <- "commons"
cat("installed:", requireNamespace(p, quietly = TRUE), "\n")
if (requireNamespace(p, quietly = TRUE)) {
  d <- utils::packageDescription(p)
  print(unclass(d)[c("Version","Depends","Imports","Suggests","RemoteType","RemoteSha","Built","Repository","RemoteRef")])
  cat("path:", find.package(p), "\n")
  print(sort(getNamespaceExports(p)))
  print(sort(ls(asNamespace(p), all.names = TRUE)))
}

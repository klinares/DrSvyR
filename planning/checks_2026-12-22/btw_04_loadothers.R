for (p in c("ellmer","shinychat","mcptools","commons","S7")) {
  r <- tryCatch({loadNamespace(p); "loads"}, error = function(e) conditionMessage(e))
  cat(p, ":", r, "\n")
}
cat("S7_on_build exported by installed S7:", "S7_on_build" %in% getNamespaceExports("S7"), "\n")
a <- tryCatch(available.packages(repos = "https://cloud.r-project.org"), error = function(e) NULL)
if (!is.null(a)) print(a[intersect(c("S7","btw","commons","ellmer","shinychat","mcptools"), rownames(a)), "Version"])
src <- commandArgs(TRUE)[1]
r <- tryCatch({suppressMessages(pkgload::load_all(src, export_all = FALSE, helpers = FALSE, attach_testthat = FALSE, quiet = TRUE)); paste("load_all OK", packageVersion("btw"), getNamespaceInfo("btw","path"))}, error = function(e) conditionMessage(e))
print(r)

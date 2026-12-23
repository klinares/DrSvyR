lib <- .libPaths()[1]
ip <- installed.packages(lib, fields = "Built")
s7 <- ip[grepl("\\bS7\\b", paste(ip[, "Imports"], ip[, "Depends"])), "Package"]
purrr::walk(s7, \(p) { e <- new.env(); f <- file.path(lib, p, "R", p)
  a <- tryCatch({ lazyLoad(f, e); unique(unlist(purrr::map(ls(e, all.names = TRUE), \(n) intersect(names(attributes(tryCatch(get(n, e), error = \(x) NULL))), c("S7_class", "_S7_class"))))) }, error = \(x) conditionMessage(x))
  cat(p, as.character(packageVersion(p)), utils::packageDescription(p)$Built, "| attr:", a, "| loads:", tryCatch({loadNamespace(p); TRUE}, error = \(x) "FAILS"), "\n") })
cat("ragnar imports:", ip["ragnar", "Imports"], "\n")
cat("datadict exports:", getNamespaceExports("datadict"), "\n")

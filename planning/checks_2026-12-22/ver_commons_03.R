ap <- available.packages(repos = "https://cran.r-project.org", type = "source"); print(ap[c("S7","shinychat","commons","btw","ragnar"), c("Version","Depends","Imports")])
lib <- .libPaths()[1]
cat(readLines(file.path(lib, "shinychat/DESCRIPTION")) |> grep(pattern = "S7", value = TRUE), sep = "\n")
# where S7 0.2.2 uses the property, and what the shinychat binary's stored generics carry
e <- new.env(); lazyLoad(file.path(lib, "shinychat/R/shinychat"), e)
g <- purrr::keep(ls(e, all.names = TRUE), \(n) inherits(get(n, e), "S7_generic")); print(g)
purrr::walk(g, \(n) print(names(attributes(get(n, e)))))
print(names(attributes(S7::new_generic("f", "x"))))

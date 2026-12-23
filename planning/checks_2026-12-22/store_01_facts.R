pk <- c("ragnar","btw","commons","ellmer","duckdb","DBI","pins","rsconnect","tidyverse","dplyr","purrr","stringr","tibble","mall","text","torch","reticulate","tidytext","textrecipes","mirai","vitals","arrow","word2vec","onnx","tok","hfhub")
purrr::walk(pk, \(p) cat(p, tryCatch(as.character(packageVersion(p)), error=\(e) "NOT INSTALLED"), "\n"))
cat(.libPaths(), sep="\n")
if (requireNamespace("ragnar", quietly=TRUE)) {
 print(sort(getNamespaceExports("ragnar")))
 cat(packageDescription("ragnar")$Imports, "\n", packageDescription("ragnar")$Suggests,"\n",packageDescription("ragnar")$SystemRequirements,"\n")
}
if (requireNamespace("commons", quietly=TRUE)) print(sort(getNamespaceExports("commons")))
if (requireNamespace("pins", quietly=TRUE)) print(sort(getNamespaceExports("pins")))

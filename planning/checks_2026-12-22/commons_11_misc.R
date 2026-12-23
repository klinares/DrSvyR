for (p in c("ellmer")) { a <- ellmer::chat_openai_compatible(base_url="http://127.0.0.1:9/v1", model="m", credentials=function() "x"); print(grep("on_tool|tool|parallel", names(a), value=TRUE)) }
ns <- asNamespace("ellmer"); print(grep("parallel|batch", getNamespaceExports("ellmer"), value = TRUE))
av <- tryCatch(utils::available.packages(repos = "https://cran.r-project.org")[c("S7","shinychat","commons"), "Version"], error = function(e) conditionMessage(e))
print(av)

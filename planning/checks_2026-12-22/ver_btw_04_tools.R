source("ver_btw_load.R")
d <- btw_tools(); cat(length(d), "\n"); print(table(purrr::map_chr(d, \(t) t@annotations$btw_group)))
cat("registry", length(btw:::.btw_tools), "missing:", setdiff(names(btw:::.btw_tools), nm(d)), "\n")
setwd("D:/repos/DrSvyR"); cat("in DrSvyR extra:", setdiff(nm(btw_tools()), nm(d)), "\n"); setwd(S)
print(nm(btw_tools("run")))
sh <- \(l,e) {r <- msg(e); v <- if (is.character(r)) r else paste(as.character(r@value), collapse="\n"); cat("\n##", l, nchar(v), "\n", substr(iconv(v, sub="byte"),1,250), "\n")}
sh("svydesign", btw_tool_docs_help_page("svydesign","survey")); sh("ncont", btw_tool_docs_help_page("nCont","PracTools"))
sh("vig survey", btw_tool_docs_vignette("survey","domain")); sh("vig html srvyr", btw_tool_docs_vignette("srvyr","srvyr-vs-survey"))
print(as.data.frame(tools::getVignetteInfo("survey"))[,c("Topic","PDF")])
sh("news survey", btw_tool_docs_package_news("survey")); sh("news survey term", btw_tool_docs_package_news("survey","svyglm")); sh("news dplyr", btw_tool_docs_package_news("dplyr"))
n <- msg(utils::news(package="survey")); print(class(n)); print(msg(head(n$Version,3))); print(list.files(system.file(package="survey"), pattern="NEWS"))
f <- function(){ loc <- data.frame(a=1:3); sh("local by name", btw_tool_env_describe_data_frame("loc")); sh("local by value", btw_tool_env_describe_data_frame(loc)) }; f()
sh("big", btw_tool_env_describe_data_frame(data.frame(id=paste0("resp",1:500), y=1:500)))
Sys.unsetenv("RSTUDIO_PANDOC"); 

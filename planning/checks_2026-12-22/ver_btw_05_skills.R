source("ver_btw_load.R"); setwd("ver_btw_proj")
print(msg(suppressMessages(suppressWarnings(btw:::btw_skills_list())))|> purrr::map(\(x) x[c("description","path")]) |> str())
cat("dirs before attach:", btw:::btw_skills_directories(), sep="\n "); suppressMessages(library(commons)); cat("after library(commons):", btw:::btw_skills_directories(), sep="\n ")
options(btw.skills.paths=file.path(S,"ver_btw_empty")); cat("with option:", btw:::btw_skills_directories(), sep="\n "); options(btw.skills.paths=NULL)
r <- btw:::btw_tool_skill("var-pick"); cat(r@value,"\n"); print(msg(btw:::btw_tool_skill("nodesc")))
ref <- file.path(S,"ver_btw_proj/.btw/skills/var-pick/references/r.md"); rd <- \(p){r<-msg(btw_tool_files_read(p)); if(is.character(r)) r else r@value}
cat("read ref in wd:", rd(ref), "\n"); setwd(file.path(S,"ver_btw_empty")); cat("read ref from other wd:", rd(ref), "\n")

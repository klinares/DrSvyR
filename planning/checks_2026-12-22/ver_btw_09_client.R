source("ver_btw_load.R"); mk <- \() ellmer::chat_openai_compatible(base_url="http://127.0.0.1:9", model="none", credentials=\() "dummy")
cat("formals mcp_server:", names(formals(mcptools::mcp_server)), "| btw_mcp_server:", names(formals(btw_mcp_server)), "| exports:", getNamespaceExports("mcptools"), "\n")
r <- try(btw_client(client=mk(), path_btw=FALSE), silent=TRUE); cat("top level:", if (inherits(r,"try-error")) r else "OK", "\n")
f <- \(...) btw_client(client=mk(), ...); r <- msg(f(path_btw=FALSE)); cat("in function:", class(r)[1], "\n")
d <- file.path(S,"ver_btw_ctx"); dir.create(file.path(d,"sub"), recursive=TRUE, showWarnings=FALSE); file.create(file.path(d,".here")) |> invisible()
writeLines(c("---","tools: docs","---","CTX_BTW","<!-- HIDE -->","CTX_HID","<!-- /HIDE -->"), file.path(d,"btw.md")); writeLines("CTX_AGENTS", file.path(d,"AGENTS.md")); writeLines("CTX_CLAUDE", file.path(d,"CLAUDE.md"))
setwd(file.path(d,"sub")); show <- \(ch){p <- ch$get_system_prompt(); print(c(sapply(c("CTX_BTW","CTX_HID","CTX_AGENTS","CTX_CLAUDE"), grepl, p), ntools=length(ch$get_tools())))}
show(f()); file.rename("../btw.md","../x") |> invisible(); show(f()); file.rename("../AGENTS.md","../y") |> invisible(); show(f()); show(f(path_btw=FALSE))
# installed shinychat internals, read from lazy-load db without loading the package
e <- new.env(); lazyLoad(file.path(find.package("shinychat"),"R","shinychat"), envir=e); cat("shinychat fns with $clone:\n"); hit <- purrr::keep(ls(e, all.names=TRUE), \(n) {o <- get(n,e); is.function(o) && any(grepl("clone(", deparse(o), fixed=TRUE))}); print(hit)
purrr::walk(hit, \(n) print(grep("clone(", deparse(get(n,e)), fixed=TRUE, value=TRUE)))

a<-commandArgs(TRUE); D<-a[1]
rs <- file.path(R.home("bin"),"Rscript.exe")
cfg<-file.path(D,"mcp_cfg.json")
jsonlite::write_json(list(mcpServers=list(t=list(command=rs,args=list("--no-init-file","-e",sprintf("mcptools::mcp_server('%s/mcp_tools.R', session_tools=FALSE)",D))))),cfg,auto_unbox=TRUE)
t0<-Sys.time(); tl<-mcptools::mcp_tools(cfg); cat("startup s",as.numeric(Sys.time()-t0,units="secs"),"\n")
print(vapply(tl,function(t) t@name,"")); print(class(tl[[1]]))
f<-tl[[which(vapply(tl,function(t) t@name,"")=="counter")]]
show<-function(r) print(if (S7::S7_inherits(r)) tryCatch(r@value,error=function(e) r@text) else r)
show(f());show(f())
cat("median ms",median(replicate(30,system.time(f())["elapsed"]))*1000,"\n")
# register into OpenAI-compatible chat; no request sent
ch<-ellmer::chat_openai_compatible(base_url="http://127.0.0.1:9/v1",model="x",credentials=function()"none",echo="none"); ch$set_tools(tl); print(names(ch$get_tools()))

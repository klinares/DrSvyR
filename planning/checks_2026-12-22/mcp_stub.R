a<-commandArgs(TRUE);D<-a[1];writeLines(as.character(Sys.getpid()),file.path(D,"mcp_pid2.txt"));i<-0
httpuv::runServer("127.0.0.1",18432,list(call=function(req){b<-rawToChar(req$rook.input$read());i<<-i+1;writeLines(b,file.path(D,sprintf("mcp_req%d.json",i)))
m<-if(i==1) '{"role":"assistant","content":null,"tool_calls":[{"id":"c1","type":"function","function":{"name":"echo_num","arguments":"{\\"x\\":7}"}}]}' else '{"role":"assistant","content":"done"}'
list(status=200L,headers=list("Content-Type"="application/json"),body=sprintf('{"id":"x","object":"chat.completion","model":"stub","choices":[{"index":0,"message":%s,"finish_reason":"%s"}],"usage":{"prompt_tokens":1,"completion_tokens":1,"total_tokens":2}}',m,if(i==1)"tool_calls" else "stop"))}))

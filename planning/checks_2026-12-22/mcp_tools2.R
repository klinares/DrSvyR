st <- new.env(); st$x <- "empty"
list(ellmer::tool(function(v){st$x<-v;"ok"},"set",arguments=list(v=ellmer::type_string("v")),name="setv"),
 ellmer::tool(function() st$x,"get",name="getv"),
 ellmer::tool(function() stop("bad value 'SYNTHETIC-ROW-42' in column income"),"err",name="boom"),
 ellmer::tool(function(){Sys.sleep(3);"slept"},"slow",name="slow"))

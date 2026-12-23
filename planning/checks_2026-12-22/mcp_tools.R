state <- new.env(); state$n <- 0L
list(ellmer::tool(function() {state$n <- state$n+1L; paste("pid",Sys.getpid(),"count",state$n)}, "Counter", name="counter"),
 ellmer::tool(function(x) paste("mean", x), "Echo a number", arguments=list(x=ellmer::type_number("n")), name="echo_num"))

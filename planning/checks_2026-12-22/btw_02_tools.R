suppressMessages(library(btw))
tools <- btw_tools()
info <- data.frame(
  group = vapply(tools, function(t) t@annotations$btw_group %||% sub("^btw_tool_([a-z]+)_.*", "\\1", t@name), character(1)),
  name = vapply(tools, function(t) t@name, character(1)),
  readonly = vapply(tools, function(t) as.character(t@annotations$read_only_hint %||% NA), character(1))
)
print(info, row.names = FALSE)
cat("\nn =", nrow(info), "\n")
cat("\nExports:\n"); print(sort(getNamespaceExports("btw")))
cat("\nbtw_tools formals:\n"); print(formals(btw_tools))

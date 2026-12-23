source("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/btw_load.R")
show <- function(tools) data.frame(
  group = vapply(tools, function(t) as.character(t@annotations$btw_group %||% NA), ""),
  name = vapply(tools, function(t) t@name, ""),
  readonly = vapply(tools, function(t) as.character(t@annotations$read_only_hint %||% NA), ""),
  open_world = vapply(tools, function(t) as.character(t@annotations$open_world_hint %||% NA), ""),
  row.names = NULL)
cat("== default btw_tools() with R options unset\n")
print(show(btw_tools()), row.names = FALSE)
all <- btw:::as_ellmer_tools(btw:::.btw_tools, force = TRUE)
cat("\n== all defined in registry (can_register ignored)\n")
print(show(all), row.names = FALSE)
cat("\nn default", length(btw_tools()), " n all", length(all), "\n")
cat("\nexports:", paste(sort(getNamespaceExports("btw")), collapse = ", "), "\n")

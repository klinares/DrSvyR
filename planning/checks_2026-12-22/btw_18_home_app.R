source("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/btw_load.R")
cat("home:", fs::path_home(), "| cache:", tools::R_user_dir("btw", "cache"), "\n")
chk <- function(l, e) cat(l, ":", tryCatch({force(e); "OK"}, error = function(x) conditionMessage(x)), "\n")
ch <- function() btw_client(client = ellmer::chat_openai_compatible(base_url = "http://127.0.0.1:9", model = "none", credentials = function() "dummy"), tools = c("docs", "env", "skills", "files"), path_btw = FALSE)
chk("btw_client with unwritable home", ch())
chk("docs tool", btw_tool_docs_package_help_topics("survey"))
chk("history db open", local({ con <- btw:::btw_db_open(); 1 }))
chk("btw_app build (BTW_IN_TESTING, no server)", { Sys.setenv(BTW_IN_TESTING = "true"); (function() btw_app(client = ch(), path_btw = FALSE))() })
ip <- installed.packages()
d <- packageDescription("btw")
for (f in c("Imports", "Suggests")) {
  x <- trimws(strsplit(gsub("\n", " ", d[[f]]), ",")[[1]])
  p <- sub(" *\\(.*", "", x)
  need <- ifelse(grepl("\\(", x), sub(".*>= *([0-9.]+).*", "\\1", x), NA)
  have <- ip[match(p, rownames(ip)), "Version"]
  ok <- !is.na(have) & (is.na(need) | mapply(function(h, n) is.na(h) || is.na(n) || package_version(h) >= n, have, need))
  cat("\n", f, "not satisfied:", paste(p[!ok], collapse = ", "), "\n")
  print(data.frame(p, need, have, row.names = NULL)[!is.na(need), ], row.names = FALSE)
}

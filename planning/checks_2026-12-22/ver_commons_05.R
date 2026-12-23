sc <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/ver_commons_demo"
options(commons.context_cache = FALSE, commons.allow_unsafe_fallback = TRUE, width = 120)
suppressPackageStartupMessages({library(survey); library(commons)}); data(api, package = "survey")
clus <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
con <- DBI::dbConnect(duckdb::duckdb(config = list(threads = "1"))); DBI::dbWriteTable(con, "t", apiclus1)
utils::assignInNamespace("tool_result", \(value, title, icon = NULL, html = NULL, markdown = NULL, footer = NULL, tag = NULL, open = FALSE, show_request = FALSE, show_tag = TRUE)
  ellmer::ContentToolResult(value = value, extra = list(display = list(html = html, footer = footer), commons_tag = tag)), "commons")
cm <- commons(data_sources = list(db = data_source(con)), semantic_layer = semantic_layer(measure("design_obj", "Design.", \() clus), file.path(sc, "m")))
print(cm$run_sql("select current_setting('threads') t"))
client <- ellmer::chat_openai_compatible(base_url = "http://127.0.0.1:9/v1", model = "offline", credentials = \() "x")
b <- agent(client, cm); bt <- b$get_tools()
o <- bt$call_measure(name = "file_mean", arguments = "{}"); print(o)
cat("free-text provenance anywhere in result:", grepl("version 3", paste(capture.output(str(o, nchar.max = 1e5)), collapse = "")), "\n")
cat("in search_pool:", grepl("version 3", bt$search_pool(query = "mean")@value), "\n")
invisible(bt$call_measure(name = "design_obj", arguments = "{}"))
wait <- \(p, secs = 40) { r <- NULL; done <- FALSE; promises::then(p, \(v) { r <<- v; done <<- TRUE }, \(e) { r <<- e; done <<- TRUE })
  t0 <- Sys.time(); step <- \() { later::run_now(0.2); Sys.sleep(0.05); !done && difftime(Sys.time(), t0, units = "secs") < secs }
  repeat if (!step()) break; r }
run <- \(code) { cat("\n>", code, "\n"); r <- wait(bt$run_r(code = code)); cat(tryCatch(substr(r@value, 1, 500), error = \(e) capture.output(str(r))), "\n") }
run("c(class(r2))"); run("library(survey); svymean(~api00, r2)")
run("readLines('C:/Windows/win.ini', n = 1)"); run("system('cmd /c echo hi', intern = TRUE)"); run("nchar(Sys.getenv('ANTHROPIC_API_KEY'))"); run("Sys.getpid()"); cat("host", Sys.getpid(), "\n")
cat("children", length(ps::ps_children(ps::ps_handle(), recursive = TRUE)), "\n")
print(datadict::dd_run); print(datadict::dd_path)

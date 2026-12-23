sc <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/commons_demo"
options(commons.context_cache = file.path(sc, "context_cache"), width = 110)
suppressPackageStartupMessages({library(survey); library(commons)})
hdr <- function(x) cat("\n=====", x, "=====\n")
try_show <- function(expr) tryCatch(expr, error = function(e) cat("ERROR:", conditionMessage(e), "\n"))
data(api, package = "survey")
des_strat <- svydesign(id = ~1, strata = ~stype, weights = ~pw, data = apistrat, fpc = ~fpc)
des_clus <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
rep_clus <- as.svrepdesign(des_clus, type = "JK1")
designs <- list(strat = des_strat, clus = des_clus, jk1 = rep_clus)

m_mean <- measure(
  "api_mean", "Design-weighted mean API score with SE and CI.",
  function(design = "strat") {
    est <- svymean(~api00, designs[[design]])
    ci <- confint(est, df = degf(designs[[design]]))
    data.frame(design = design, mean = unname(coef(est)), se = as.numeric(SE(est)),
               lower = ci[1, 1], upper = ci[1, 2], df = degf(designs[[design]]))
  },
  arguments = list(design = ellmer::type_enum(c("strat", "clus", "jk1"), "Which design.", required = FALSE))
)
m_by <- measure(
  "api_by_stype", "Mean API score by school type (svyby), replicate weights.",
  function() svyby(~api00, ~stype, rep_clus, svymean),
  arguments = list()
)
m_raw <- measure("api_svystat", "Returns the raw svystat object.",
  function() svymean(~api00, des_clus), arguments = list())
# connection injection: argument named after a data source
m_inj <- measure("api_mean_db", "Rebuilds the design from the data source.",
  function(schools) {
    d <- DBI::dbGetQuery(schools, "select * from apistrat")
    est <- svymean(~api00, svydesign(id = ~1, strata = ~stype, weights = ~pw, data = d, fpc = ~fpc))
    data.frame(mean = unname(coef(est)), se = as.numeric(SE(est)))
  }, arguments = list())

sem <- semantic_layer(m_mean, m_by, m_raw, m_inj, file.path(sc, "measures"))
cm <- commons(data_sources = list(schools = suppressMessages(data_source(apistrat = apistrat))),
              semantic_layer = sem, instructions = "Report a standard error with every estimate.")
kids <- function() { k <- ps::ps_children(ps::ps_handle(), recursive = TRUE); length(k) }
client <- ellmer::chat_openai_compatible(base_url = "http://127.0.0.1:9/v1", model = "offline-mock",
                                         credentials = function() "not-a-key")
hdr("sandbox capability / agent() on Windows, default")
print(commons:::sandbox_capabilities()); print(Sys.info()[["sysname"]])
try_show(agent(client, cm))
hdr("trusted only")
a <- try_show(agent(client, cm, mode = "trusted only"))
print(class(a)); print(names(a$get_tools())); cat("children:", kids(), "\n")
sp <- a$get_system_prompt(); cat("system prompt chars:", nchar(sp), "\n")
hdr("trusted-only with no measures"); try_show(agent(client, commons(data_sources = suppressMessages(data_source(x = apistrat))), mode = "trusted only"))
hdr("real tool call: call_measure (shinychat unpatched)")
try_show(a$get_tools()$call_measure(name = "api_svystat", arguments = "{}"))
hdr("same with commons:::tool_result stubbed in memory to skip shinychat")
utils::assignInNamespace("tool_result", function(value, title, icon = NULL, html = NULL, markdown = NULL,
  footer = NULL, tag = NULL, open = FALSE, show_request = FALSE, show_tag = TRUE)
  ellmer::ContentToolResult(value = value, extra = list(display = list(title = title, html = html, footer = footer), commons_tag = tag)), "commons")
out <- try_show(a$get_tools()$call_measure(name = "api_mean_file", arguments = "{\"year\":\"api00\"}"))
print(class(out)); cat("value:\n"); cat(out@value, sep = "\n"); cat("commons_tag:", out@extra$commons_tag, "\n")
cat("footer:", as.character(out@extra$display$footer), "\n")
cat("html contains provenance free-text:", grepl("svydesign\\(strata", out@extra$display$html), "\n")
cat("html contains SE header:", grepl(">se<", out@extra$display$html), "\n")
out2 <- try_show(a$get_tools()$call_measure(name = "api_svystat", arguments = "{}")); cat(out2@value, sep = "\n")
cat("children after trusted-only calls:", kids(), "\n")
hdr("normal mode with unsafe fallback: tools only")
options(commons.allow_unsafe_fallback = TRUE)
b <- agent(client, cm)
print(names(b$get_tools())); cat("children at construction:", kids(), "\n")
hdr("run_r arbitrary code (spawns callr worker)")
wait <- function(p, n = 600) {
  res <- NULL; done <- FALSE
  promises::then(p, function(v) { res <<- v; done <<- TRUE }, function(e) { res <<- e; done <<- TRUE })
  step <- function(k) if (!done && k > 0) { later::run_now(0.2); step(k - 1) }
  step(n); res
}
run <- function(code) { r <- wait(b$get_tools()$run_r(code = code)); cat(">", code, "\n"); if (inherits(r, "ContentToolResult") || !is.null(tryCatch(r@value, error = function(e) NULL))) print(r@value) else print(r) }
cat("host pid:", Sys.getpid(), "\n")
run("x <- mean(c(1,2,3)); c(x = x, pid = Sys.getpid())")
cat("children after run_r:", kids(), "\n")
run("readLines('C:/Windows/win.ini', n = 1)")
run("system('cmd /c echo hi', intern = TRUE)")
run("unweighted <- mean(c(4, 8)); 'model-written estimator ran'")
run("nchar(Sys.getenv('ANTHROPIC_API_KEY'))")
run("str(api_mean_file)")
hdr("shiny app"); try_show({ app <- commons_app(a); print(class(app)) })

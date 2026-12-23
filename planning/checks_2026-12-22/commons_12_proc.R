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
utils::assignInNamespace("tool_result", function(value, title, ...) ellmer::ContentToolResult(value = value), "commons")
note <- tempfile(fileext = ".md"); writeLines("Use stratified weights for school means.", note)
cm2 <- commons(data_sources = list(schools = suppressMessages(data_source(apistrat = apistrat))), semantic_layer = semantic_layer(m_mean), context_layer = context_layer(note))
a <- agent(ellmer::chat_openai_compatible(base_url="http://127.0.0.1:9/v1", model="m", credentials=function() "x"), cm2, mode = "trusted only")
a$prewarm(); invisible(a$get_tools()$search_context(query = "weights")); invisible(a$get_tools()$call_measure(name = "api_mean", arguments = "{}"))
cat("child processes after prewarm + context search + measure:", length(ps::ps_children(ps::ps_handle(), recursive = TRUE)), "\n")
cat("threads in host process:", ps::ps_num_threads(ps::ps_handle()), "\n")
cm3 <- commons(data_sources = list(db = data_source({ con <- DBI::dbConnect(duckdb::duckdb(config = list(threads = "1"))); DBI::dbWriteTable(con, "t", apistrat); con })))
print(cm3$run_sql("select current_setting('threads') as threads"))

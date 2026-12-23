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
hdr("classes"); print(class(m_mean)); print(class(sem)); print(class(cm))
hdr("public methods"); print(ls(cm))
hdr("print(commons)"); print(cm)
hdr("$measure() direct, no model")
r <- cm$measure("api_mean", list(design = "strat")); print(class(r)); str(r); print(attributes(r)$names)
print(svymean(~api00, des_strat))
print(cm$measure("api_mean", list(design = "clus"))); print(cm$measure("api_mean", list(design = "jk1")))
hdr("svyby"); r2 <- cm$measure("api_by_stype"); print(class(r2)); print(r2)
hdr("raw svystat"); r3 <- cm$measure("api_svystat"); print(class(r3)); print(r3)
hdr("file measure"); print(cm$measure("api_mean_file", list(year = "api99")))
hdr("injected connection"); print(cm$measure("api_mean_db"))
hdr("bad args"); try_show(cm$measure("api_mean", list(design = "zzz"))); try_show(cm$measure("api_mean", list(foo = 1)))
try_show(cm$measure("nope"))
hdr("run_sql write refused"); try_show(cm$run_sql("drop table apistrat"))
hdr("run_sql unweighted read allowed"); print(cm$run_sql("select avg(api00) as unweighted_mean from apistrat"))
hdr("search"); print(cm$search("weighted mean API score"))
hdr("provenance stored"); print(environment(cm$measure)$private$state$measure_provenance["api_mean_file"])
hdr("same function called through the agent tool path (no model)")
st <- commons:::commons_state_of(cm)
h <- commons:::new_handle_store()
call_tool <- function(n, a = "{}") try_show({
  out <- commons:::call_measure_tool(st$registry, n, a, injections = st$injections, handles = h,
    sources = st$sources, measure_provenance = st$measure_provenance, measure_display = st$measure_display)
  print(class(out)); cat("value:\n"); print(out@value); cat("extra names:", names(out@extra), "\n")
  str(out@extra[setdiff(names(out@extra), "display")])
  print(class(out@extra$display)); out
})
call_tool("api_mean_file", "{\"year\":\"api00\"}")
call_tool("api_svystat")

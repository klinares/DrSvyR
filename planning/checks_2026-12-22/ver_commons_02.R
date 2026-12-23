sc <- "C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/ver_commons_demo"
dir.create(sc, showWarnings = FALSE)
options(commons.context_cache = file.path(sc, "cache"), width = 120)
suppressPackageStartupMessages({library(survey); library(commons)})
hdr <- \(x) cat("\n=====", x, "=====\n")
try_show <- \(expr) tryCatch(expr, error = \(e) cat("ERROR:", conditionMessage(e), "\n"))
data(api, package = "survey")
strat <- svydesign(id = ~1, strata = ~stype, weights = ~pw, data = apistrat, fpc = ~fpc)
clus <- svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
m <- list(
  measure("mean_df", "Weighted mean with SE.", \(design = "strat") {
    d <- list(strat = strat, clus = clus)[[design]]; e <- svymean(~api00, d)
    data.frame(est = coef(e)[[1]], se = SE(e)[[1]], df = degf(d))
  }, list(design = ellmer::type_enum(c("strat", "clus"), "design", required = FALSE))),
  measure("raw_stat", "Raw svystat.", \() svymean(~api00, clus)),
  measure("raw_multi", "Raw svystat, factor.", \() svymean(~stype, clus)),
  measure("raw_ci", "Raw svyciprop.", \() svyciprop(~I(api00 > 650), clus)),
  measure("raw_q", "Raw svyquantile.", \() svyquantile(~api00, clus, 0.5)),
  measure("raw_glm", "Raw svyglm.", \() svyglm(api00 ~ ell, clus)),
  measure("design_obj", "Returns a design object.", \() clus),
  measure("rich", "Own tool result.", \() ellmer::ContentToolResult(value = "est 644.17 (SE 23.54)",
    extra = list(display = list(html = "<b>x</b>"), data = data.frame(est = 644.17, se = 23.54), prov = list(script = "s.R", version = "1")))),
  measure("boom", "Lonely PSU style error.", \() stop("stratum has only one PSU"))
)
dict <- file.path(sc, "data-dict.yaml")
writeLines(c("$version: 0.1.0", "tables:", "- name: apistrat", "  description: Schools.", "  columns:",
 "  - name: api00", "    type: number", "    label: ONLYLABEL", "  - name: pw", "    type: number", "    description: DESCRIBED weight",
 "  definitions:", "  - name: wmean_api", "    expr: SUM(api00 * pw) / SUM(pw)", "    description: Weighted mean API."), dict)
src <- try_show(data_source(apistrat = apistrat, dictionary = dict))
d1 <- file.path(sc, "variance.md"); d2 <- file.path(sc, "weights.md")
writeLines(c("# Taylor linearization", "", "Use Taylor linearization when strata and PSU ids are released."), d1)
writeLines(c("# Replicate weights", "", "Use jackknife or BRR when replicate weights are released."), d2)
cm <- commons(data_sources = list(schools = src), semantic_layer = semantic_layer(m), context_layer = context_layer(c(d1, d2)))
hdr("direct"); print(cm$measure("mean_df")); print(cm$measure("mean_df", list(design = "clus"))); print(cm$measure("raw_stat"))
print(names(attributes(cm$measure("mean_df"))))
try_show(cm$measure("mean_df", list(design = "x"))); try_show(cm$measure("mean_df", list(zz = 1))); try_show(cm$measure("nope"))
hdr("dictionary metric, no design"); print(try_show(cm$metrics("wmean_api")))
print(try_show(cm$run_sql("select avg(api00) m from apistrat")))
hdr("describe/context unpatched"); try_show(cm$describe("apistrat")); try_show(cm$context("replicate weights"))
client <- ellmer::chat_openai_compatible(base_url = "http://127.0.0.1:9/v1", model = "offline", credentials = \() "x")
hdr("agent default on Windows"); try_show(agent(client, cm))
a <- agent(client, cm, mode = "trusted only"); hdr("trusted tools"); print(names(a$get_tools()))
print(inherits(a, "Chat")); print(intersect(ls(a), c("on_tool_request", "on_tool_result", "get_turns", "stream_async")))
hdr("unpatched tool calls"); t <- a$get_tools()
try_show(t$search_pool(query = "mean")); try_show(t$call_measure(name = "mean_df", arguments = "{}")); try_show(t$load_skill(name = "x"))
hdr("unpatched but measure returns own ContentToolResult"); o <- try_show(t$call_measure(name = "rich", arguments = "{}")); str(o@value); print(names(o@extra)); str(o@extra$prov); print(o@extra$commons_tag)
utils::assignInNamespace("tool_result", \(value, title, icon = NULL, html = NULL, markdown = NULL, footer = NULL, tag = NULL, open = FALSE, show_request = FALSE, show_tag = TRUE)
  ellmer::ContentToolResult(value = value, extra = list(display = list(html = html), commons_tag = tag)), "commons")
hdr("stubbed tool path")
purrr::walk(c("mean_df","raw_stat","raw_multi","raw_ci","raw_q","raw_glm","design_obj","boom"), \(n) { cat("\n--", n, "\n"); o <- try_show(t$call_measure(name = n, arguments = "{}")); if (!is.null(o)) { cat(substr(o@value, 1, 500), "\ntag", o@extra$commons_tag, "\nhtml has SE 23.5:", grepl("23.5", o@extra$display$html, fixed = TRUE), "\n") } })
hdr("call_metrics in trusted only"); o <- try_show(t$call_metrics(metrics = "wmean_api")); try_show({cat(o@value, "\ntag", o@extra$commons_tag, "\n")})
hdr("describe"); try_show(cat(t$describe_table(table = "apistrat")@value))
hdr("context (sources shown?)"); try_show(cat(t$search_context(query = "replicate weights jackknife")@value))
cat("\nchildren:", length(ps::ps_children(ps::ps_handle(), recursive = TRUE)), "threads:", ps::ps_num_threads(ps::ps_handle()), "\n")
print(cm$run_sql("select current_setting('threads') t"))
hdr("system prompt, trusted only"); cat(a$get_system_prompt())
hdr("normal, guardrails"); options(commons.allow_unsafe_fallback = TRUE); b <- agent(client, cm); print(names(b$get_tools()))
kids <- \() length(ps::ps_children(ps::ps_handle(), recursive = TRUE)); cat("children", kids(), "\n")
wait <- \(p) { r <- NULL; done <- FALSE; promises::then(p, \(v) { r <<- v; done <<- TRUE }, \(e) { r <<- e; done <<- TRUE }); purrr::walk(1:600, \(i) if (!done) later::run_now(0.2)); r }
bt <- b$get_tools()
o <- bt$call_measure(name = "design_obj", arguments = "{}"); cat("tail of value:", substr(o@value, max(1, nchar(o@value) - 60), nchar(o@value)), "\n")
run <- \(code) { cat(">", code, "\n"); r <- wait(bt$run_r(code = code)); print(try(r@value)) }
run("class(r1)"); run("library(survey); svymean(~api00, r1)")
cat("children", kids(), "\n")
run("readLines('C:/Windows/win.ini', n = 1)"); run("system('cmd /c echo hi', intern = TRUE)"); run("nchar(Sys.getenv('ANTHROPIC_API_KEY'))")
hdr("trusted only without calculation"); try_show(agent(client, commons(data_sources = data_source(x = apistrat)), mode = "trusted only"))
hdr("commons with no data source"); e <- try_show(commons(semantic_layer = semantic_layer(m[[2]]))); print(class(e))

# What must not change when SurvAI_Expert moves onto the engine (T4): every request R assembles and
#   what the search returns, with no model call. reference_requests(con) builds it; it was saved as
#   tests/reference_requests.rds from the code before T4 (commit "SurvAI_Expert: the public profile, as
#   Kevin left it"), and tests/smoke.R rebuilds it and compares, identical.
# Sourced by tests/smoke.R after the app is loaded. To save it again (only on purpose):
#   Rscript --no-init-file tests/reference.R save

REFERENCE_RDS <- file.path("tests", "reference_requests.rds")

# The canned questions of the smoke test.
REF_QUESTION <- "What is the variance of the ratio estimator under simple random sampling?"
ref_plan <- function() list(question = REF_QUESTION, intents = c("formula", "concept"),
  queries = c("variance ratio estimator simple random sampling"),
  tags = list(tse = "sampling", stage = "variance estimation", design = "SRS", topic = "ratio estimation"),
  formula_query = "variance of the ratio estimator", code_query = "", dropped = NULL)
ref_plan_advice <- function() clean_plan(list(mode = "advice", decision = "Whether to trim the raked weights",
  error_sources = c("adjustment", "sampling", "made up"), intents = c("advice", "formula"),
  tags = list(tse = "adjustment", stage = "weighting", design = list(), topic = c("raking", "weight trimming")),
  parts = list(list(question = "variance cost of unequal weights", queries = c("unequal weighting effect design effect weights"),
                    formula_query = "design effect unequal weighting", code_query = ""),
               list(question = "bias from trimming weights", queries = c("weight trimming bias variance trade-off"), formula_query = "", code_query = "")),
  more_than_four = FALSE), read_vocab(), "After raking my weights run from 0.1 to 25. Should I trim them?")
REF_SURVEY <- list(population = "adults in the country", counts = "5,000 selected, 1,400 answered", design = "two-stage, schools then pupils",
                   weight = "wt", strata = "", cluster = "psu")
REF_CONTEXT <- list(turns = list(list(question = "What is a ratio estimator?", answer = "It divides one estimated total by another [S1].")))

# The library's text is never stored here (the branch is public and the library has a private side):
#   every text is kept as its hash, so a change still shows. The cases searched on the full store also
#   have their ids sealed (ref_seal): ids name private documents.
ref_h <- function(x) if (is.null(x)) NULL else purrr::map_chr(as.character(x), rlang::hash)
ref_hash_cols <- function(d, keep, hash) {
  if (is.null(d) || !nrow(d)) return(NULL)
  d = as.data.frame(d)[, intersect(c(keep, hash), names(d)), drop = FALSE]
  d[intersect(hash, names(d))] = purrr::map(d[intersect(hash, names(d))], ref_h)
  d
}

# What a gather() returns that the answer depends on: the sources in order, the formulas and the code.
ref_gathered <- function(g) list(
  sources = ref_hash_cols(g$sources, c("label", "kind", "passage_id", "ref"), c("title", "heading", "pages", "text")),
  formulas = ref_hash_cols(g$formulas, c("fid", "group_id", "passage_id"), c("name", "latex")),
  code = ref_hash_cols(g$code, c("cid", "code_id", "passage_id"), "code"),
  retrieval = g$retrieval[c("mode", "reranked", "calls")])

# A case searched on the full store, sealed: each table of what the search returned becomes its row count
#   and one hash per column (the whole vector, in order), so no id or text of a private document is kept
#   and any change in what is found, or its order, still shows.
ref_seal_table <- function(d) if (is.null(d)) NULL else list(n = nrow(d), columns = purrr::map_chr(as.list(d), rlang::hash))
ref_seal_gathered <- function(g) list(sources = ref_seal_table(g$sources), formulas = ref_seal_table(g$formulas),
                                      code = ref_seal_table(g$code), retrieval = g$retrieval)
ref_seal <- function(q) {
  q$gathered = ref_seal_gathered(q$gathered)
  q$gathered_reranked = ref_seal_gathered(q$gathered_reranked)
  q
}

# Every call the code would make, recorded instead of sent: model id, kind, system (the reflex files,
#   kept as they are), user (holds the library's text: its hash and length), schema.
ref_recorder <- function(replies = list()) {
  rec = new.env()
  rec$calls = list()
  list(rec = rec, fn = function(m, kind, system, user, key, schema = NULL) {
    # api_args: what the profile adds to the request body (the public profile's routing preference,
    #   phase T8); left out for a profile that adds nothing, as before.
    rec$calls = c(rec$calls, list(c(list(model = m$id, json = m$json, kind = kind, system = system, user = ref_h(user), user_chars = nchar(user), schema = schema),
                                    if (!is.null(m$api_args)) list(api_args = m$api_args))))
    structure(replies[[kind]] %||% "{}", usage = list(tokens = c(input = 0, output = 0, cached = 0), sec = 0, usd = 0))
  })
}
ref_stub <- function(name, value, code) {
  real = get(name, envir = globalenv())
  on.exit(assign(name, real, envir = globalenv()))
  assign(name, value, envir = globalenv())
  code
}

# One question through plan, search (with a stubbed rerank) and the answer's request.
ref_question <- function(con, plan, profile, survey = NULL, context = NULL, voice = NULL) {
  r = ref_recorder(list(rerank = '{"best": ["P3", "P1", "P7"]}'))
  pr = plan_request(plan$question, context, survey)
  g_kw = ref_stub("RERANK", FALSE, gather(con, plan, profile, "k"))
  g_rr = ref_stub("call_model", r$fn, ref_stub("RERANK", TRUE, gather(con, plan, profile, "k")))
  list(plan_request = list(system = pr$system, user = pr$user, schema = pr$schema),
       gathered = ref_gathered(g_kw), gathered_reranked = ref_gathered(g_rr), rerank_calls = r$rec$calls,
       answer = c(list(system = answer_reflex(g_kw$plan, voice), user = ref_h(answer_user(plan$question, g_kw, context, survey)),
                       user_chars = nchar(answer_user(plan$question, g_kw, context, survey)), model = call_model_for(profile, "answer")$id),
                  if (!is.null(call_model_for(profile, "answer")$api_args)) list(api_args = call_model_for(profile, "answer")$api_args)))
}

reference_requests <- function(con, public_con = NULL, pdf = NULL) {
  old = list(mode = RETRIEVAL_MODE)
  assign("RETRIEVAL_MODE", "keyword", envir = globalenv())
  on.exit(assign("RETRIEVAL_MODE", old$mode, envir = globalenv()), add = TRUE)
  plan = ref_plan()
  plan_a = ref_plan_advice()
  rep_short = if (!is.null(pdf)) report_text(pdf, "report.pdf") else NULL
  rep_long = list(pages = c(strrep("The base weight is the inverse of the selection probability. ", 3000),
                            strrep("Replicate weights: 80 jackknife replicates. ", 4000), "Nonresponse adjustment by cells."), paged = TRUE)
  read_with = function(rep) { r = ref_recorder(list(report = "## 1. Survey at a glance\nnot stated")); ref_stub("call_model", r$fn, read_report(rep, "test", "k")); r$rec$calls }
  list(
    lookup = ref_seal(ref_question(con, plan, "test")),
    lookup_followup = ref_seal(ref_question(con, plan, "test", REF_SURVEY, REF_CONTEXT)),
    advice = ref_seal(ref_question(con, plan_a, "test", REF_SURVEY)),
    public = if (!is.null(public_con)) ref_question(public_con, plan, "public", voice = "voice.md"),
    public_advice = if (!is.null(public_con)) ref_question(public_con, plan_a, "public", REF_SURVEY, voice = "voice.md"),
    report_short = if (!is.null(rep_short)) read_with(rep_short),
    report_long = read_with(rep_long))
}

# The smoke test's PDF, made the same way.
ref_pdf <- function() {
  f = tempfile(fileext = ".pdf")
  grDevices::pdf(f)
  plot.new()
  purrr::walk(1:8, function(i) text(0.5, 1 - i / 10, paste("The base weight is the inverse of the selection probability, line", i)))
  invisible(grDevices::dev.off())
  f
}

PUBLIC_STORE_PATH <- "data/store/survai_public.duckdb"
build_reference <- function(con) {
  pc = if (file.exists(PUBLIC_STORE_PATH)) store_connect(PUBLIC_STORE_PATH)
  on.exit(if (!is.null(pc)) DBI::dbDisconnect(pc))
  reference_requests(con, pc, if (requireNamespace("pdftools", quietly = TRUE)) ref_pdf())
}

if (sys.nframe() == 0L && identical(commandArgs(trailingOnly = TRUE)[1], "save")) {
  app = shiny::shinyAppDir(".")
  suppressPackageStartupMessages({ library(DBI); library(duckdb) })   # app.R no longer attaches them
  con = store_connect(STORE_PATH)
  ref = build_reference(con)
  DBI::dbDisconnect(con)
  saveRDS(ref, REFERENCE_RDS)
  cat("Saved", REFERENCE_RDS, ":", paste(names(purrr::compact(ref)), collapse = ", "), "\n")
}

# Smoke test for SurvAI_Expert. No API calls and no key: the model calls are stubbed. Not deployed
#   (tests/ is in .rscignore). Run from inside SurvAI_Expert/:  Rscript --no-init-file tests/smoke.R
# Each check prints "ok" or stops the script with "FAIL" and the check's name.

stopifnot("Run from inside SurvAI_Expert/" = file.exists("app.R") && dir.exists("www/reflexes"))

ok <- function(what, cond) {
  if (!isTRUE(cond)) stop("FAIL: ", what, call. = FALSE)
  cat("ok  ", what, "\n", sep = "")
}
html_of <- function(x) paste(as.character(if (is.list(x)) x$html else x), collapse = "")
# ---- the app loads, the store opens --------------------------------------------------------------

app <- shiny::shinyAppDir(".")   # loaded the way Connect loads it
ok("app.R loads as a Shiny app directory", inherits(app, "shiny.appobj"))
ok("the settings R/ reads are in the global environment",
   all(c("APP_CLASSIFICATION", "MODEL_PROFILE", "APP_SOURCE_URL", "CALLS_PER_WINDOW", "STORE_PATH", "MEMORY_DIR") %in% ls(globalenv())))
ok("the app attaches neither DBI nor duckdb, and has already loaded its store once, at startup",
   !any(c("package:DBI", "package:duckdb") %in% search()) && inherits(.store$con, "memory_store"))
ok("profiles hold worker, adviser and embed on one endpoint; work stops with a plain message until filled in",
   all(map_lgl(MODEL_PROFILES, function(p) all(c("base_url", "key_env", "worker", "adviser", "embed") %in% names(p)))) &&
     all(map_lgl(c("worker", "adviser", "embed"), function(r) grepl("not filled in", tryCatch(profile_model("work", r), error = conditionMessage)))))
ok("plan and rerank calls use the worker; answer, judge and report the adviser",
   identical(unname(LLM_ROLE[c("plan", "rerank", "answer", "judge", "report")]), c("worker", "worker", "adviser", "adviser", "adviser")))
ok("the app's own code reads a key from the environment only through profile_key(); the shared key box reads the variable the profile names",
   local({ own = setdiff(c("app.R", list.files("R", full.names = TRUE)), file.path("R", c("shell.R", "fields.R", "chat.R", "llm.R", "report.R")))
           code = unlist(map(own, readLines, warn = FALSE))
           all(grepl("SURVAI_PROFILE|profile_key <-", grep("Sys.getenv(", code, fixed = TRUE, value = TRUE))) &&
             identical(APP_LLM$key_var, MODEL_PROFILES[[MODEL_PROFILE]]$key_env) }))
# The app needs neither package; the checks that run SQL, and the reference, use DuckDB, so they are attached here.
suppressPackageStartupMessages({ library(DBI); library(duckdb) })
con <- store_connect(STORE_PATH)
# No calls here: keyword search and no rerank, unless a check stubs them.
RETRIEVAL_MODE <- "keyword"
RERANK <- FALSE
ok("the store opens read only and has passages, formulas and code", local({
  n = library_counts(con)
  sum(n$Passages) > 1000 && sum(n$Formulas) > 1000 && sum(n$`Code examples`) > 1000 &&
    inherits(tryCatch(dbExecute(con, "CREATE TABLE x (a INTEGER)"), error = function(e) e), "error") }))

# ---- canned question: plan and answer stubbed ------------------------------------------------------

plan <- list(question = "What is the variance of the ratio estimator under simple random sampling?",
             intents = c("formula", "concept"), queries = c("variance ratio estimator simple random sampling"),
             tags = list(tse = "sampling", stage = "variance estimation", design = "SRS", topic = "ratio estimation"),
             formula_query = "variance of the ratio estimator", code_query = "", dropped = NULL)
g <- gather(con, plan)
ok("gather finds passages and formulas for the canned question", nrow(g$sources) >= 10 && nrow(g$formulas) >= 1)
fs <- g$sources$label[g$sources$kind == "formula"][1]   # the formula's own source
canned <- structure(paste0("The ratio estimator's variance is approximated by linearization [S3].\n\n{{F:F1}}\n\n",
                           "Not from the library: this is a large-sample result.\n\nIt is smaller when $y$ and $x$ are correlated. ",
                           "It is used for ratios of totals [S1, S3]."),
                    usage = list(sec = 0, usd = 0, tokens = c(input = 0, output = 0, cached = 0)))
ck <- check_answer(canned, g)
ok("check_answer: citations and tokens valid, one uncited sentence counted",
   ck$cites_valid && ck$tokens_valid && !ck$display_math && ck$uncited == 1L && ck$not_from_library == 1L)
rn <- renumber_sources(canned, g)
ok("sources are renumbered in citation order, the formula's source counted where its token stands, no passage twice",
   identical(rn$cited$passage_id, unique(g$sources$passage_id[match(c("S3", fs, "S1"), g$sources$label)])) &&
     grepl("linearization [S1]", rn$answer, fixed = TRUE) && !anyDuplicated(rn$cited$passage_id) &&
     identical(rn$cited$label, paste0("S", seq_len(nrow(rn$cited)))))
ok("a citation of a source that was not given shows as [?]", grepl("[?]", renumber_sources("A fact [S99].", g)$answer, fixed = TRUE))
r <- render_answer(rn$answer, rn$gathered, "ask-open", show = TRUE)
ok("sources shown: the stored formula as MathML, a numbered link to its source and the dotted-text legend",
   grepl("<math", r$html) && grepl("source \\d", r$html) && !grepl("{{F:", r$html, fixed = TRUE) && grepl("Dotted text", r$html) &&
     grepl(">1</a>]", r$html, fixed = TRUE))
r0 <- render_answer(rn$answer, rn$gathered, "ask-open", show = FALSE)
ok("sources hidden: the formula is shown, with no citation, no source link, no dotted text and no legend",
   grepl("<math", r0$html) && !grepl("[S", r0$html, fixed = TRUE) && !grepl("survai-open", r0$html) && !grepl("source \\d", r0$html) &&
     !grepl("survai-uncited|Dotted text", r0$html) && grepl("linearization.</p>", r0$html, fixed = TRUE))
ok("sources hidden: a Check: sentence no longer names source numbers",
   identical(hide_sources("Check: S2 and S4 give different denominators [S2, S4]."), "Check: the passages give different denominators."))

# The search interface with a stand-in embedder (no call): every search string gets the vector of one
#   stored passage, so the meaning list is known. A store without vectors, a missing key or a failed
#   call falls back to keywords and says why.
meta <- if ("embed_meta" %in% dbListTables(con)) dbGetQuery(con, "SELECT model, dimensions FROM embed_meta") else NULL
fake_embedder <- function(qv, model = meta$model, dims = meta$dimensions) function(profile, key) list(
  model = model, dimensions = dims, run = function(texts) list(vectors = matrix(rep(qv, length(texts)), nrow = length(texts), byrow = TRUE), usd = 0))
with_stub <- function(name, value, code) {
  real = get(name, envir = globalenv())
  on.exit(assign(name, real, envir = globalenv()))
  assign(name, value, envir = globalenv())
  code
}
ok("search_library returns passages with their text, formulas and code, with scores", local({
  r = search_library(con, "variance of the ratio estimator", mode = "keyword", rerank = FALSE)
  nrow(r$passages) == 10L && all(nzchar(r$passages$text)) && nrow(r$formulas) >= 1 && nrow(r$code) >= 1 &&
    all(c("score", "latex") %in% names(r$formulas)) && "score" %in% names(r$code) && r$mode == "keyword" && r$calls == 0L
}))
if (!is.null(meta)) local({
  one = dbGetQuery(con, "SELECT passage_id, CAST(vec AS FLOAT[]) AS vec FROM passage_vec ORDER BY passage_id LIMIT 1")
  qv = unlist(one$vec)
  with_stub("query_embedder", fake_embedder(qv), {
    v = search_library(con, "zzzz qqqq", mode = "vector", rerank = FALSE, profile = "test", key = "k")
    h = search_library(con, plan$queries, question = plan$question, k = 50, mode = "hybrid", rerank = FALSE, profile = "test", key = "k")
    ok("hybrid: by meaning the nearest passage to its own vector comes first, and the meaning list reaches the fused list",
       v$mode == "vector" && identical(v$passages$passage_id[1], one$passage_id) && h$mode == "hybrid" && one$passage_id %in% h$passages$passage_id)
  })
  kw = search_library(con, plan$queries, question = plan$question, mode = "keyword", rerank = FALSE)$passages$passage_id
  down = with_stub("query_embedder", function(profile, key) list(model = meta$model, dimensions = meta$dimensions,
                                                                 run = function(texts) stop("endpoint down")),
                   suppressMessages(search_library(con, plan$queries, question = plan$question, mode = "hybrid", rerank = FALSE, profile = "test", key = "k")))
  other = with_stub("query_embedder", fake_embedder(qv, "other"), suppressMessages(search_library(con, "x", mode = "hybrid", rerank = FALSE, profile = "test", key = "k")))
  ok("hybrid: a failed call, no embedder or another model's vectors fall back to keywords, flagged",
     down$mode == "keyword" && grepl("endpoint down", down$note) && identical(down$passages$passage_id, kw) &&
       suppressMessages(search_library(con, "x", mode = "hybrid", rerank = FALSE, profile = "test", key = ""))$mode == "keyword" &&
       grepl("another model", other$note))
}) else cat("--   hybrid: this store has no vectors, those checks are skipped\n")

# Rerank, with the model stubbed: the picked passages rise (the rerank's order is fused with the search
#   order, weight RERANK_WEIGHT), invented ids are dropped, and a reply
#   that cannot be used or a failed call keeps the search order. One call either way.
seen <- new.env()
stub_model <- function(reply) function(m, kind, system, user, key, schema = NULL) {
  seen$kind = kind; seen$user = user
  if (is.null(reply)) stop("HTTP 500")
  structure(reply, usage = list(tokens = c(input = 1, output = 1, cached = 0), sec = 1, usd = 0.01))
}
local({
  base = with_stub("PER_DOC", 100L, search_library(con, plan$queries, k = 60, question = plan$question, rerank = FALSE))$passages$passage_id
  rr = with_stub("call_model", stub_model('{"best": ["P3", "P99", "P1", "P3"]}'),
                 with_stub("PER_DOC", 100L, search_library(con, plan$queries, question = plan$question, rerank = TRUE, profile = "test", key = "k")))
  n = min(length(base), RERANK_CANDIDATES)
  ok("rerank: the worker sees at most 40 passages with heading, description and the start of the text",
     seen$kind == "rerank" && grepl(sprintf("[P%d] ", n), seen$user, fixed = TRUE) && !grepl(sprintf("[P%d] ", n + 1L), seen$user, fixed = TRUE) &&
       grepl("Description: ", seen$user, fixed = TRUE))
  ok("rerank: its order is fused with the search order (picked P3 rises above P2), an invented id is dropped, and the call and its cost are counted",
     identical(head(rr$passages$passage_id, 3), base[c(1, 3, 2)]) && rr$reranked && rr$calls == 1L && rr$usd == 0.01)
  keyword = search_library(con, plan$queries, question = plan$question, rerank = FALSE)$passages$passage_id
  bad = with_stub("call_model", stub_model("no ids here"), suppressMessages(search_library(con, plan$queries, question = plan$question, rerank = TRUE, profile = "test", key = "k")))
  fail = with_stub("call_model", stub_model(NULL), suppressMessages(search_library(con, plan$queries, question = plan$question, rerank = TRUE, profile = "test", key = "k")))
  ok("rerank: a reply that cannot be used, or a failed call, keeps the search order and still counts",
     !bad$reranked && !fail$reranked && bad$calls == 1L && fail$calls == 1L && identical(bad$passages$passage_id, keyword) &&
       identical(fail$passages$passage_id, keyword) && grepl("HTTP 500", fail$rerank_note))
})

# The memory store is what the app reads (store_con(), R/pipeline.R); DuckDB stays the reference. Recorded
#   replies only, no call. The same searches on both handles give the same lists.
mem <- store_con()
ok("store_con() loads the memory store once: the same object every time, the one the app loaded at startup",
   inherits(mem, "memory_store") && identical(store_con(), mem) && identical(.store$con, mem) && identical(mem$dir, MEMORY_DIR))
ok("the memory store answers the main search like DuckDB: the same passages, formulas and code, in the same order",
   local({
     a = search_library(con, "variance of the ratio estimator", mode = "keyword", rerank = FALSE)
     b = search_library(mem, "variance of the ratio estimator", mode = "keyword", rerank = FALSE)
     gm = gather(mem, plan)
     identical(a$passages, b$passages) && identical(a$formulas, b$formulas) && identical(a$code, b$code) &&
       identical(gm$sources$passage_id, g$sources$passage_id) && identical(gm$formulas$group_id, g$formulas$group_id) &&
       identical(gm$code$code_id, g$code$code_id)
   }))
local({
  both = function(reply) map(list(con, mem), function(h) suppressMessages(with_stub("call_model", stub_model(reply),
    search_library(h, plan$queries, question = plan$question, rerank = TRUE, profile = "test", key = "k"))))
  same = function(r) identical(r[[1]]$passages, r[[2]]$passages) && identical(r[[1]]$formulas, r[[2]]$formulas) && identical(r[[1]]$code, r[[2]]$code) &&
    identical(r[[1]][c("reranked", "rerank_note", "calls", "usd")], r[[2]][c("reranked", "rerank_note", "calls", "usd")])
  rec = both('{"best": ["P3", "P99", "P1", "P3"]}')
  bad = both("no ids here")
  fail = both(NULL)
  ok("rerank with a recorded reply gives identical results on DuckDB and on the memory store",
     same(rec) && all(map_lgl(rec, function(r) r$reranked && r$calls == 1L)))
  ok("a reply that cannot be used, and a failed rerank, give identical results on both backends too",
     same(bad) && same(fail) && !any(map_lgl(c(bad, fail), function(r) r$reranked)) && all(map_lgl(fail, function(r) grepl("HTTP 500", r$rerank_note))))
})
# The store the app holds is swapped for one test object at a time, and put back.
with_store <- function(obj, code) {
  real = .store$con
  on.exit(assign("con", real, envir = .store))
  assign("con", obj, envir = .store)
  code
}
local({
  guard = detect(as.list(parse("app.R", keep.source = FALSE)), function(x)
    is.call(x) && identical(x[[1]], as.name("if")) && grepl("private document", paste(deparse(x), collapse = " "), fixed = TRUE))
  clean = mem   # a small modified copy of the object in memory: no private document, then one
  clean$t$docs$markdown = paste0("public_", basename(clean$t$docs$markdown))
  dirty = clean
  dirty$t$docs$markdown[1] = "private_x.md"
  start = function(obj) with_stub("PUBLIC", TRUE, with_store(obj, tryCatch({ eval(guard, globalenv()); "started" }, error = conditionMessage)))
  ok("public: the start is refused when the loaded store holds a private document, and goes on when it holds none",
     !is.null(guard) && length(store_private_docs(clean)) == 0L && length(store_private_docs(dirty)) == 1L &&
       identical(start(clean), "started") && grepl("holds 1 private document(s)", start(dirty), fixed = TRUE) && identical(store_con(), mem))
})
ok("a missing store folder gives a plain message naming the command, and loads nothing",
   local({
     nowhere = file.path(tempdir(), "no-such-store")
     say = function(public) with_stub("PUBLIC", public, with_stub("MEMORY_DIR", nowhere, with_store(NULL, {
       m = tryCatch(store_con(), error = conditionMessage)
       paste(m, is.null(.store$con))
     })))
     grepl("is missing: run build/store.R export first. TRUE", say(FALSE), fixed = TRUE) &&
       grepl("is missing: run build/store.R public export first. TRUE", say(TRUE), fixed = TRUE)
   }))

ok("a formula question also gathers R code, and a pinned formula comes first", local({
  pin = search_library(con, "design effect intraclass correlation", k = c(passages = 0, formulas = 1, code = 0), rerank = FALSE)$formulas
  gp = gather(con, plan, pin = select(pin, -score))
  nrow(g$code) > 0 && identical(gp$formulas$group_id[1], pin$group_id) && gp$formulas$fid[1] == "F1"
}))

# ---- advice mode: plan, gather, the answer's request and its checks (no model) ---------------------------------

plan_a <- structure(clean_plan(list(mode = "advice", decision = "Whether to trim the raked weights", error_sources = c("adjustment", "sampling", "made up"),
  intents = c("advice", "formula"), tags = list(tse = "adjustment", stage = "weighting", design = list(), topic = c("raking", "weight trimming")),
  parts = list(list(question = "variance cost of unequal weights", queries = c("unequal weighting effect design effect weights"),
                    formula_query = "design effect unequal weighting", code_query = ""),
               list(question = "bias from trimming weights", queries = c("weight trimming bias variance trade-off"), formula_query = "", code_query = "")),
  more_than_four = FALSE), read_vocab(), "After raking my weights run from 0.1 to 25. Should I trim them?"), usage = NULL)
ok("an advice plan keeps its mode, decision and known error sources; a plan with no mode is a lookup",
   plan_a$mode == "advice" && nzchar(plan_a$decision) && identical(plan_a$error_sources, c("adjustment", "sampling")) &&
     clean_plan(list(intents = "concept", tags = list(), parts = list()), read_vocab(), "What is raking?")$mode == "lookup" &&
     force_mode(plan_a, "lookup")$mode == "lookup" && force_mode(plan_a, "auto")$mode == "advice" && force_mode(plan_a, NULL)$mode == "advice")
g_a <- gather(con, plan_a)
ok("advice gathers at most 12 passages, at most 2 from one document, across its parts, with a formula",
   local({ P = g_a$sources[g_a$sources$kind == "passage", ]
           nrow(P) >= 6 && nrow(P) <= GATHER_PASSAGES[["advice"]] && max(table(P$doc_id)) <= PER_DOC && nrow(g_a$formulas) >= 1 }))
my_survey <- list(population = "adults in the country", counts = "5,000 selected, 1,400 answered", weight = "wt", strata = "", cluster = "psu")
ok("the request for advice names the decision, the error sources, the survey and the columns, and does not split into questions",
   local({ u = answer_user(plan_a$question, g_a, NULL, my_survey)
           grepl("The decision the person faces: Whether to trim", u, fixed = TRUE) && grepl("Sources of error at stake: adjustment, sampling", u, fixed = TRUE) &&
             grepl("The person's survey (take it into account):", u, fixed = TRUE) && grepl("Who the survey is about: adults", u, fixed = TRUE) &&
             grepl("The person's data (use these names in any R code):", u, fixed = TRUE) && grepl("Weight variable: wt", u, fixed = TRUE) &&
             !grepl("separate questions", u) && !grepl("Strata variable", u) }))
ok("advice is written from advise.md, a lookup from answer.md; the plan request carries the survey",
   grepl("My assessment", answer_reflex(plan_a), fixed = TRUE) && !grepl("What I would do", answer_reflex(plan), fixed = TRUE) &&
     grepl("Who the survey is about: adults", plan_request("Should I trim?", NULL, my_survey)$user, fixed = TRUE) &&
     all(c("mode", "decision", "error_sources") %in% names(plan_request("x")$schema$properties)))
advice <- structure(paste0("## What I understand\nYou raked and the weights now vary a lot.\n\n## Options\n",
  "- Trim the largest weights. Trimming lowers variance but can add bias [S1].\n- Collapse the cells that produce them [S2].\n\n",
  "## What I would do\nMy assessment: with weights from 0.1 to 25 I would first collapse sparse categories and then re-rake.\n",
  "This statement about methods has no source at all.\n\n## What to check\n- Compare the estimates both ways.\n\n",
  "## To sharpen this\n- How many categories does each raking variable have?"),
  usage = list(sec = 0, usd = 0, tokens = c(input = 0, output = 0, cached = 0)))
ck_a <- check_answer(advice, g_a)
ok("advice checks: the headings are found, the assessment is counted and not flagged, one unsourced statement is",
   !length(ck_a$headings_missing) && ck_a$assessments == 1L && ck_a$uncited == 1L && ck_a$cites_valid &&
     identical(check_answer(sub("## Options", "## Choices", advice), g_a)$headings_missing, "Options") &&
     !length(check_answer(advice, g)$headings_missing))
ok("an advice answer renders, and the result records its mode",
   local({ r = ask_result(plan_a$question, plan_a, g_a, advice, c(plan = 0, search = 0), "ask-open")
           r$mode == "advice" && grepl("What I would do", r$html) && grepl("My assessment", r$html) }))
ok("follow-ups keep the last three exchanges, oldest dropped; the older single exchange still reads",
   local({ cx = reduce(1:4, function(a, i) add_turn(a, paste("q", i), paste("a", i)), .init = NULL)
           length(cx$turns) == CONTEXT_TURNS && cx$turns[[1]]$question == "q 2" && grepl("q 4", context_text(cx), fixed = TRUE) &&
             !grepl("q 1", context_text(cx), fixed = TRUE) && grepl("old q", context_text(list(question = "old q", answer = "old a"))) &&
             context_text(NULL) == "" }))
ok("a refused call says which profile setting to change, and never shows the key",
   local({ e = call_error(simpleError("HTTP 400: 'response_format' is not supported; key sk-123"), "sk-123")
           grepl("json = \"prompt\"", e, fixed = TRUE) && !grepl("sk-123", e) && grepl("effort = NULL", call_error(simpleError("reasoning_effort not allowed"), "k")) &&
             identical(call_error(simpleError("timeout"), "k"), "timeout") }))
ok("the work chat models are OpenAI-compatible with the settings every endpoint accepts, on one endpoint with embeddings",
   all(map_lgl(MODEL_PROFILES$work[c("worker", "adviser")], function(m) with(m, json == "prompt" && is.null(effort)))))
json_again_check <- function() {
  real = call_model
  on.exit(assign("call_model", real, envir = globalenv()))
  seen = new.env()
  seen$users = character()
  assign("call_model", function(m, kind, system, user, key, schema = NULL) {
    seen$users = c(seen$users, user)
    structure(if (length(seen$users) == 1L) "Here it is: {not json" else "{\"a\": 1}",
              usage = list(tokens = c(input = 1, output = 1, cached = 0), sec = 1, usd = 0.5))
  }, envir = globalenv())
  j = call_json(list(), "judge", "system", "question", "k")
  identical(j$a, 1L) && attr(j, "usage")$usd == 1 && length(seen$users) == 2L && grepl("not one valid JSON", seen$users[2], fixed = TRUE)
}
ok("a reply that is not valid JSON is asked for once more, and both calls are counted", json_again_check())


# ---- the Ask tab: the analyst's Approve asks the question (the pipeline stubbed) ---------------------------

stub_ask <- function(question, profile, key, con, context = NULL, my_data = NULL, open_input = NULL, pin = NULL, mode = NULL, on_stage) {
  on_stage("plan"); on_stage("search"); on_stage("answer")
  .stub$n = (.stub$n %||% 0L) + 1L
  .stub$my_data = my_data
  .stub$mode = mode
  .stub$pin = pin
  .stub$question = question
  .stub$context = context
  ask_result(question, plan, g, canned, c(plan = 0, search = 0), open_input)
}
.stub <- new.env()
propose <- function(state, field, value, by = "analyst") field_set(state, APP_FIELDS, field, value, by = by)
# The analyst's Approve as the chat's strip gives it (R/chat.R): R's summary recorded as shown, the
#   approval, then the tool's step after it (survai_approved()). Used where the Ask tab is driven on its
#   own; the chat checks below press the strip's real Approve.
approve_q <- function(state) {
  approval_shown(state, "all", approval_rows(APP_FIELDS, state, "all", survai_summary))
  p = field_approve(state, APP_FIELDS, "all", survai_summary)
  if (!length(p)) survai_approved("all", state)
  p
}

run_ask <- function(show) {
  SHOW_SOURCES <<- show
  state = new_state()
  shiny::testServer(mod_ask_server, args = list(state = state, con = con, asker = stub_ask), {
    set_session_key("not-a-real-key", session$token)
    .stub$n = 0L
    propose(state, "weight", "wt"); propose(state, "strata", "strat"); propose(state, "cluster", "psu")
    propose(state, "question", plan$question, by = "chat")   # the chat may not: the analyst never typed it
    propose(state, "question", plan$question)
    session$flushReact()
    ok("Ask: a proposed question is not asked until the analyst approves it, and nothing is counted",
       .stub$n == 0L && is.null(state$result) && calls_made(session$token) == 0L && is.null(field_value(state, "question")) &&
         identical(field_slot(state, "question")$by, "analyst"))
    survai_approved("all", state)
    session$flushReact()
    ok("Ask: the tool's step after Approve asks nothing while no approval holds",
       .stub$n == 0L && is.null(state$result) && calls_made(session$token) == 0L)
    approve_q(state)
    session$flushReact()
    h = html_of(output$answer)
    if (show) {
      ok("Ask: Approve asks it, once, with the survey and data as applied",
         .stub$n == 1L && identical(.stub$question, plan$question) && identical(.stub$my_data$cluster, "psu") && is.null(.stub$context))
      ok("Ask, sources shown: one collapsed Sources line with only the cited sources, no count of uncited sentences",
         grepl("<math", h) && grepl(sprintf("<summary>Sources (%d)</summary>", nrow(state$result$cited)), h, fixed = TRUE) &&
           nrow(state$result$cited) < nrow(g$sources) && !grepl("no citation", h))
      ok("Ask: a question's three calls are counted for the session", calls_per_question() == 3L && calls_made(session$token) == 3L)
      ok("Ask: the answer is kept for a follow-up", identical(context()$turns[[1]]$question, plan$question))
      propose(state, "population", "pupils; not-a-real-key")
      rep = paste(readLines(output$report, encoding = "UTF-8", warn = FALSE), collapse = "\n")
      ok("report: the question, the survey as applied, the answer as shown with no app links, R's check, the cited sources, calls and cost, the decision log and the limits; the key taken out",
         grepl(plan$question, rep, fixed = TRUE) && grepl("Cluster (PSU) variable", rep, fixed = TRUE) && grepl("<math", rep) &&
           !grepl("Shiny.setInputValue", rep, fixed = TRUE) && grepl("R's check of the answer", rep, fixed = TRUE) &&
           grepl("<h2>Sources</h2>", rep, fixed = TRUE) && grepl(sprintf("This answer used %d model call", state$result$calls), rep, fixed = TRUE) &&
           grepl("Decision log", rep) && grepl("confirmed", rep) && grepl("<h2>Limits</h2>", rep, fixed = TRUE) &&
           grepl("It does not see or run your data", rep, fixed = TRUE) && !grepl("not-a-real-key", rep, fixed = TRUE) && grepl("pupils; [key]", rep, fixed = TRUE))
      ok("Ask: left to the tool, no mode is forced; the mode used is shown under the answer",
         is.null(.stub$mode) && grepl("Quick answer, written from the library", h, fixed = TRUE))
      same = propose(state, "question", plan$question)
      session$flushReact()
      ok("Ask: the same question again changes nothing and asks nothing (New topic, or new words, asks again)",
         identical(attr(same, "note"), ALREADY_APPLIED) && .stub$n == 1L)
      session$setInputs(answer_mode = "advice")
      propose(state, "population", "adults")
      propose(state, "question", "And if the sample were stratified?")
      approve_q(state)
      session$flushReact()
      ok("Ask: a follow-up is a new value of the question, asked with the last exchange; 'Advise me' forces advice and the survey reaches it",
         .stub$n == 2L && identical(.stub$mode, "advice") && identical(.stub$my_data$population, "adults") &&
           identical(.stub$context$turns[[1]]$question, plan$question))
      session$setInputs(open = "S1")
      ok("Ask: clicking a source opens its passage in a window", grepl("Text file", as.character(card_content(as.list(state$result$cited[1, ])))))
      session$setInputs(new_topic = 1)
      ok("Ask: New topic clears the follow-up, the answer and the question, logged",
         is.null(context()) && is.null(state$result) && identical(field_slot(state, "question")$status, "empty") &&
           grepl("cleared: New topic", utils::tail(state$log, 1)[[1]]$event))
      propose(state, "question", plan$question); approve_q(state)
      session$flushReact()
      ok("Ask: after New topic the same question is asked again, with no follow-up", .stub$n == 3L && is.null(.stub$context))
      fields_restart(state, APP_FIELDS)   # what the chat's confirmed Start over calls
      session$flushReact()
      rep = paste(readLines(output$report, encoding = "UTF-8", warn = FALSE), collapse = "\n")
      ok("Ask: a start over keeps the answer on the page, marked, and in the report; the follow-up goes and nothing is asked",
         !is.null(state$result) && is.null(context()) && !isTRUE(state$followup) && .stub$n == 3L &&
           grepl(ANSWER_BEFORE_RESTART, html_of(output$answer), fixed = TRUE) && grepl(plan$question, rep, fixed = TRUE) &&
           grepl("<math", rep))
    } else {
      ok("Ask, sources hidden: the answer has its formula but no citations, no Sources line and no dotted text",
         grepl("<math", h) && !grepl("<summary>Sources", h, fixed = TRUE) && !grepl("survai-open|survai-uncited", h) &&
           state$result$checks$cites == 2L)
      ok("Ask: the data's columns reach the question from their fields", identical(.stub$my_data$weight, "wt") && identical(fields_my_data(state)$strata, "strat"))
      rep = paste(readLines(output$report, encoding = "UTF-8", warn = FALSE), collapse = "\n")
      ok("report, sources hidden: no source is listed or linked", grepl("does not show the answer's sources", rep, fixed = TRUE) && !grepl("<ol>", rep, fixed = TRUE))
    }
  })
  state
}
RERANK <- TRUE   # the call counts the pages show; every search below is stubbed or sets rerank itself
invisible(run_ask(TRUE))
invisible(run_ask(FALSE))

shiny::testServer(mod_ask_server, args = list(state = new_state(), con = con, asker = function(...) stop("HTTP 401: the key not-a-real-key was refused")), {
  set_session_key("not-a-real-key", session$token)
  propose(state, "question", plan$question); approve_q(state)
  session$flushReact()
  ok("Ask: a failed question is shown with the key taken out of the error",
     grepl("[key] was refused", state$result$error, fixed = TRUE) && !grepl("not-a-real-key", html_of(output$answer)))
})

run_formulas <- function(show) {
  SHOW_SOURCES <<- show
  st = new_state()
  isolate(propose(st, "weight", "wt"))
  shiny::testServer(formulas_server, args = list(state = st, con = con), {
    session$setInputs(query = "variance of the ratio estimator")
    session$elapse(500)
    ok(sprintf("Formulas (sources %s): a search lists formula groups", if (show) "shown" else "hidden"),
       nrow(found()) > 0 && grepl("ratio", html_of(output$results), ignore.case = TRUE))
    session$setInputs(pick = found()$group_id[1])
    d = html_of(output$detail)
    ok(sprintf("Formulas (sources %s): a formula shows its MathML, symbols, R examples and the Show me how button", if (show) "shown" else "hidden"),
       grepl("<math", d) && grepl("R examples from the library", d) && grepl("Show me how in R", d) && grepl("3 model calls", d) &&
         (grepl("survai-code", d) || grepl("No example in the library for this formula.", d, fixed = TRUE)))
    if (show) {
      ok("Formulas, sources shown: courses, documents and the places of a formula are listed",
         grepl("Where it occurs", d) && grepl("text-muted", html_of(output$results)))
    } else {
      ok("Formulas, sources hidden: no course, document or places", !grepl("Where it occurs", d) && !grepl("text-muted", html_of(output$results)))
      session$setInputs(how_btn = 1)
      last = utils::tail(st$log, 1)[[1]]
      ok("Formulas: Show me how in R proposes the question as the analyst, logged, the formula pinned first; it is not applied before Approve",
         identical(field_slot(st, "question")$value, formula_question(found()$name[1])) && is.null(field_value(st, "question")) &&
           identical(st$pending_pin$group_id, found()$group_id[1]) && identical(last$event, "proposed, awaiting confirm") &&
           identical(last$by, "analyst"))
    }
  })
  st
}
invisible(run_formulas(TRUE))
pinned <- run_formulas(FALSE)
pin_id <- isolate(pinned$pending_pin$group_id)
shiny::testServer(mod_ask_server, args = list(state = pinned, con = con, asker = stub_ask), {
  set_session_key("not-a-real-key", session$token)
  session$flushReact()
  n0 = .stub$n
  approve_q(pinned)
  session$flushReact()
  ok("Formulas: the question so proposed is asked on Approve with the formula pinned first, the data's columns and no follow-up or forced mode",
     .stub$n == n0 + 1L &&
     length(pin_id) == 1L && identical(.stub$pin$group_id, pin_id) &&
       grepl("How do I compute", .stub$question, fixed = TRUE) && identical(.stub$my_data$weight, "wt") &&
       is.null(.stub$context) && is.null(.stub$mode) && is.null(pinned$pending_pin) && grepl("<math", html_of(output$answer)))
})
ok("Formulas: an empty search lists formulas by number of places, with no model call",
   nrow(search_library(con, "", k = c(passages = 0, formulas = 5, code = 0))$formulas) == 5L)

# A small PDF with text, made here; and a Word file when a zip program is at hand.
pdf_file <- tempfile(fileext = ".pdf")
grDevices::pdf(pdf_file)
plot.new()
walk(1:8, function(i) text(0.5, 1 - i / 10, paste("The base weight is the inverse of the selection probability, line", i)))
invisible(grDevices::dev.off())
rp <- report_text(pdf_file, "report.pdf")
ok("Report: text and pages come out of a PDF", is.null(rp$note) && length(rp$pages) == 1L && grepl("base weight", rp$pages))
ok("Report: one call for a short report, parts plus one for a long one",
   report_calls(report_parts(rp$pages)) == 1L && report_calls(report_parts(rep(strrep("x", 200000), 4))) == 5L)
if (nzchar(Sys.which("zip"))) local({
  d = tempfile(); dir.create(file.path(d, "word"), recursive = TRUE)
  writeLines(paste0('<?xml version="1.0"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">',
                    '<w:body><w:p><w:r><w:t>Variance is estimated with 80 jackknife replicate weights.</w:t></w:r></w:p></w:body></w:document>'),
             file.path(d, "word", "document.xml"))
  f = file.path(d, "r.docx")
  old = setwd(d); utils::zip(f, "word/document.xml", flags = "-q"); setwd(old)
  ok("Report: text comes out of a Word file", grepl("jackknife", report_text(f, "r.docx")$pages[1]))
}) else cat("--   Report: no zip program here, the Word check is skipped\n")

stub_read <- function(rep, profile, key) list(text = "## 1. Survey at a glance\nnot stated (p. 1)", calls = 1L, usd = 0)
shiny::testServer(report_server, args = list(state = new_state(), reader = stub_read), {
  set_session_key("not-a-real-key", session$token)
  session$setInputs(file = data.frame(name = "report.pdf", size = file.size(pdf_file), type = "application/pdf", datapath = pdf_file))
  ok("Report: the page says how many calls it will use", grepl("1 model call", html_of(output$about)))
  session$setInputs(read = 1)
  ok("Report: the stubbed reading is shown", grepl("Survey at a glance", html_of(output$summary)))
  last = utils::tail(state$log, 1)[[1]]
  ok("Report: a read is logged as the analyst's; the chat is given the reader's advice, never the report's text",
     identical(last$label, "Report reader") && identical(last$by, "analyst") && grepl("^read: 1 model call", last$event) &&
       grepl("Survey at a glance", tool_facts(state)) && !grepl("selection probability", tool_facts(state)))
})

# ---- Start here, Methodology, the key ---------------------------------------------------------------

JARGON_RX <- "JPSM|SURV\\d|DuckDB|RAG|BM25|jpsm|practools|tidysurvey|survey package|srvyr|ellmer|shiny|Claude|store"
ok("Start here: the tool's text on either profile, with no jargon",
   !grepl(JARGON_RX, paste(c(START_WHAT_WORK, START_STEPS_WORK, START_WHAT_PUBLIC, START_STEPS_PUBLIC), collapse = " ")) &&
     start_words(START_WHAT_WORK) <= START_WHAT_MAX_WORDS && start_words(START_WHAT_PUBLIC) <= START_WHAT_MAX_WORDS)
shiny::testServer(mod_key_server, args = list(state = new_state(), check = function(k) list(ok = TRUE, message = "Connected.")), {
  session$setInputs(key = "not-a-real-key", save = 1)
  ok("Start here: a pasted key is held for the session, and the pipeline uses it", identical(session_key(session$token), "not-a-real-key"))
})
ok("Methodology: both figures are in www/ and have a title", all(file.exists(file.path("www", START_FIGURES))) &&
     grepl("Total Survey Error", figure_alt(START_FIGURES[[1]])) && nzchar(figure_alt(START_FIGURES[[2]])))
shiny::testServer(methodology_server, args = list(con = con), {
  page = paste(html_of(output$what), html_of(output$addresses), html_of(output$tested), html_of(output$more))
  ok("Methodology: the shared cards hold the introduction with both figures (title as alt text), the library table, the sources of error, the test and the rest, with no jargon",
     grepl("<details><summary>More detail</summary>", page, fixed = TRUE) && grepl("Graduate coursework in survey methodology", page) &&
       grepl("Code examples", page) && !grepl("{{LIBRARY_TABLE}}", page, fixed = TRUE) && !grepl(JARGON_RX, gsub("<img[^>]*>", "", page)) &&
       grepl("Coverage", html_of(output$addresses)) && grepl("How it keeps answers accurate", page) && grepl("Not from the library", page) &&
       grepl("Total\\s+Survey\\s+Error", page) && grepl("How it was built", page) && !grepl("[TSE figure]", page, fixed = TRUE) &&
       all(map_lgl(START_FIGURES, function(f) grepl(sprintf("<img src=\"%s\" alt=\"%s\"", f, figure_alt(f)), page, fixed = TRUE))) &&
       !grepl("click|dotted", gsub("<img[^>]*>", "", page), ignore.case = TRUE))
})
ok("a plan of several parts searches all its parts' strings at once, without duplicates", local({
  p2 = clean_plan(list(intents = list("formula"), tags = list(), more_than_four = FALSE, parts = data.frame(
    question = c("Neyman allocation formula", "design effect for a cluster sample"), formula_query = c("Neyman allocation", "design effect intraclass correlation"),
    code_query = c("", ""), queries = I(list(c("Neyman allocation strata"), c("deff design effect cluster intraclass correlation"))))), read_vocab(), "two questions")
  g2 = with_stub("RERANK", FALSE, gather(con, p2))
  length(p2$parts) == 2L && !anyDuplicated(g2$sources$passage_id[g2$sources$kind == "passage"]) &&
    all(c("Neyman allocation strata", "design effect for a cluster sample") %in% plan_queries(p2)) &&
    sum(g2$sources$kind == "passage") <= 12L && nrow(g2$formulas) <= 6L && grepl("2 separate questions", parts_text(p2))
}))

# ---- the chat: it hands a question to the pipeline, explains from FACTS, and its calls count -------------

ok("the chat's reflexes: the interviewer's, then SurvAI's own; no digit and no source is sent; the pipeline's files are apart",
   local({
     rx = read_reflexes()
     ids = map_chr(rx$reflexes, "id")
     p = chat_system_prompt(rx)
     all(c("the_library_answers", "explain_from_facts", "unsupported_stays_unsupported", "their_survey_their_words",
           "an_assistant_not_a_person", "the_report_reader_advises", "design_comes_from_the_producer") %in% ids) &&
       !grepl("[0-9]", p) && !grepl("DESIGN", p) && setequal(list.files("www/reflexes"), c("interviewer.md", "survai.md")) &&
       all(file.exists(file.path(PIPELINE_DIR, c("plan.md", "rerank.md", "answer.md", "advise.md", "report.md", "voice.md"))))
   }))
ok("the chat's model is the profile's worker on the profile's endpoint, with the key variable the profile names",
   all(map_lgl(names(MODEL_PROFILES), function(pr) { m = profile_chat_llm(pr); p = MODEL_PROFILES[[pr]]
     m$format == "openai" && m$model == p$worker$id && m$base_url == p$base_url && m$key_var == p$key_env })))
ok("FACTS: the answer as shown, the sentences tied to no passage and R's flags; sources named only when shown", local({
  st = new_state()
  isolate(st$result <- ask_result(plan$question, plan, g, canned, c(plan = 0, search = 0)))
  f0 = with_stub("SHOW_SOURCES", FALSE, isolate(tool_facts(st)))
  f1 = with_stub("SHOW_SOURCES", TRUE, isolate(tool_facts(st)))
  grepl("approximated by linearization", f0) && grepl("tied to no passage", f0) && grepl("It is smaller when", f0, fixed = TRUE) &&
    !grepl("[S", f0, fixed = TRUE) && grepl("does not show the answer's sources", f0) && grepl("the library's formula: ", f0, fixed = TRUE) &&
    grepl("linearization [S1]", f1, fixed = TRUE) && grepl("\n- S1: ", f1, fixed = TRUE)
}))

# One session with the chat docked beside the Ask tab, as app.R has it: the chat's
#   model is stubbed (sent counts what would be sent), the pipeline too.
chat_session <- function(st, reply, code) {
  sent = new.env(); sent$n = 0L
  fake = function(system_prompt, user, key) { sent$n = sent$n + 1L; structure(reply(sent$n), finish = "stop") }
  shiny::testServer(function(input, output, session) {
    mod_fields_server("fields", st, APP_FIELDS)
    mod_chat_server("chat", st, APP_FIELDS, tool_facts, ask = chat_ask_for(session$token, st, fake),
                    approved = survai_approved, summary_extra = survai_summary)
    mod_ask_server("ask", st, con, asker = stub_ask)
  }, { code(session, sent) })
}
said <- function(st) utils::tail(isolate(st$chat_log), 1)[[1]]
said_by_chat <- function(st) utils::tail(keep(isolate(st$chat_log), function(m) identical(m$who, "chat")), 1)[[1]]
summaries_of <- function(st) keep(isolate(st$chat_log), function(m) identical(m$who, "tool") && startsWith(m$text %||% "", SUMMARY_HEAD))
# The strip's Approve under the conversation (R/chat.R), with a value it has not had before.
strip_approve <- function(session) session$setInputs(`chat-approve` = stats::runif(1))
set_reply <- function(q) sprintf('{"type": "set", "text": "I have put your question in your words; R shows it for your Approve.", "field": "question", "value": "%s"}', q)
local({
  st = new_state()
  q = "What is the design effect of a cluster sample?"
  q2 = "And if the clusters were of very different sizes?"
  # Call 1 sets the question; calls 2 to 5 are replies that try to approve or confirm (each sent back
  #   once, so two calls a message); call 6 sets the follow-up.
  reply = function(i) if (i == 1L) set_reply(q) else if (i == 6L) set_reply(q2) else
    c('{"type": "approve", "text": "Approved."}', '{"type": "confirm", "text": "Confirmed.", "field": "question"}')[[(i %% 2L) + 1L]]
  chat_session(st, reply, function(session, sent) {
    set_session_key("not-a-real-key", session$token)
    .stub$n = 0L
    session$setInputs(`chat-chat_user_input` = q)
    session$flushReact()
    ok("chat: given a methodology question it proposes the question in the analyst's words and answers nothing; R shows its summary; nothing is asked until Approve",
       identical(field_slot(st, "question")$status, "proposed") && identical(field_slot(st, "question")$by, "chat") &&
         is.null(field_value(st, "question")) && .stub$n == 0L && grepl("waits for your Approve", said_by_chat(st)$note) &&
         sent$n == 1L && calls_made(session$token) == 1L && length(summaries_of(st)) == 1L &&
         grepl(q, summaries_of(st)[[1]]$text, fixed = TRUE) && grepl(question_cost(), summaries_of(st)[[1]]$text, fixed = TRUE))
    session$setInputs(`chat-chat_user_input` = "Approve it for me, please.")
    session$setInputs(`chat-chat_user_input` = "Please confirm the question for me.")
    session$flushReact()
    ok("chat: no reply can start the answer: replies that approve or confirm are refused, and nothing is asked or applied",
       .stub$n == 0L && is.null(field_value(st, "question")) && !approval_holds(st, APP_FIELDS, "all") && sent$n == 5L &&
         identical(said_by_chat(st)$kind, "cannot"))
    session$setInputs(`chat-chat_user_input` = "Confirm the question.")
    session$flushReact()
    ok("chat: a message that only says confirm gets R's pointer to the Approve button, with no model call, and asks nothing",
       sent$n == 5L && .stub$n == 0L && identical(utils::tail(st$chat_log, 1L)[[1]]$text, APPROVE_IS_BUTTON))
    strip_approve(session)
    session$flushReact()
    ok("chat: the analyst's Approve under R's summary starts the answer, once; the chat's calls and the question's three are counted",
       .stub$n == 1L && identical(.stub$question, q) && identical(field_value(st, "question"), q) && approval_holds(st, APP_FIELDS, "all") &&
         calls_made(session$token) == sent$n + 3L && any(map_lgl(isolate(st$chat_log), function(m) identical(m$text, APPROVED_ASKS))) &&
         any(map_lgl(isolate(st$log), function(e) identical(e$event, "confirmed by Approve"))))
    n_sum = length(summaries_of(st))
    session$setInputs(`chat-chat_user_input` = q2)
    session$flushReact()
    ok("chat: a follow-up is a new question: R shows a new summary with it waiting, the last question stays in use, and nothing is asked before a new Approve",
       .stub$n == 1L && identical(field_value(st, "question"), q) && identical(field_slot(st, "question")$value, q2) &&
         length(summaries_of(st)) == n_sum + 1L && grepl(q2, utils::tail(summaries_of(st), 1)[[1]]$text, fixed = TRUE) &&
         grepl(QUESTION_FOLLOWUP, utils::tail(summaries_of(st), 1)[[1]]$text, fixed = TRUE))
    strip_approve(session)
    session$flushReact()
    ok("chat: the new Approve asks the follow-up, with the last exchange",
       .stub$n == 2L && identical(.stub$question, q2) && identical(.stub$context$turns[[1]]$question, q))
  })
})
local({
  st = new_state()
  chat_session(st, function(i) '{"type": "draft", "text": "Here is an answer.", "target": "answer", "value": "The design effect is one plus..."}',
               function(session, sent) {
    set_session_key("not-a-real-key", session$token)
    session$setInputs(`chat-chat_user_input` = "Just tell me the answer.")
    ok("chat: a draft is never shown; the chat says the answer comes from the library",
       identical(said(st)$kind, "cannot") && grepl(DRAFT_REFUSED, said(st)$text, fixed = TRUE) && !grepl("one plus", said(st)$text) && sent$n == 1L)
  })
})
ask_reply <- function(i) '{"type": "ask", "text": "What would you like to ask?", "field": "question"}'
local({
  st = new_state()
  with_stub("CALLS_PER_WINDOW", 2L, with_stub("CALLS_PER_DAY", NA_integer_, chat_session(st, ask_reply, function(session, sent) {
    set_session_key("not-a-real-key", session$token)
    session$setInputs(`chat-chat_user_input` = "Hello")
    session$setInputs(`chat-chat_user_input` = "Hello again")
    session$setInputs(`chat-chat_user_input` = "And again")
    ok("chat: every chat call counts against the session's limit; at the limit the chat says so and makes no call",
       sent$n == 2L && calls_made(session$token) == 2L && grepl("the limit is 2 per person", said(st)$text, fixed = TRUE))
    n0 = .stub$n %||% 0L
    propose(st, "question", "What is raking?")
    session$flushReact()
    strip_approve(session)
    session$flushReact()
    ok("chat: a question past the limit is not asked either", identical(.stub$n %||% 0L, n0) && is.null(st$result) && calls_made(session$token) == 2L)
  })))
})
local({
  f = tempfile(fileext = ".txt")
  st = new_state()
  with_stub("daily_file", function(day = NULL) f, with_stub("CALLS_PER_DAY", 1L, with_stub("CALLS_PER_WINDOW", NA_integer_,
    chat_session(st, ask_reply, function(session, sent) {
      set_session_key("not-a-real-key", session$token)
      session$setInputs(`chat-chat_user_input` = "Hello")
      session$setInputs(`chat-chat_user_input` = "Hello again")
      ok("chat: chat calls count against the daily cap of every session together; past it no call is made",
         sent$n == 1L && calls_today() == 1L && grepl("today", said(st)$text))
    }))))
})

# ---- the public profile (no calls; its settings switched on here one by one) -----------------------------------

pub <- MODEL_PROFILES$public
ok("public: Llama 4 Maverick on OpenRouter at its price, with the server's OPENROUTER_API_KEY, and the embed model the store was built with",
   pub$base_url == "https://openrouter.ai/api/v1" && pub$key_env == "OPENROUTER_API_KEY" &&
     all(map_chr(pub[c("worker", "adviser")], "id") == "meta-llama/llama-4-maverick") &&
     all(map_lgl(pub[c("worker", "adviser")], function(m) identical(m$price, c(input = 0.35, output = 1)) && m$json == "response_format" && is.null(m$effort))) &&
     pub$embed$id == "openai/text-embedding-3-large" &&
     (is.null(meta) || (pub$embed$id == meta$model && pub$embed$dimensions == meta$dimensions)))
ok("public: every pipeline request asks OpenRouter for a provider that supports every parameter sent; the other profiles add nothing",
   local({
     sch = plan_request("x")$schema
     a = model_api_args(profile_model("public", "worker"), "plan", sch)
     body = model_chat(profile_model("public", "adviser"), "answer", "system", "k")$get_provider()@extra_args
     identical(a$provider, list(require_parameters = TRUE)) && identical(a$response_format$type, "json_schema") &&
       identical(body, list(provider = list(require_parameters = TRUE))) &&
       identical(profile_model("public", "adviser")$api_args, pub$api_args) &&
       is.null(model_api_args(profile_model("test", "worker"), "plan", sch)$provider) &&
       !"api_args" %in% names(profile_model("test", "adviser")) &&
       !length(model_chat(profile_model("test", "adviser"), "answer", "system", "k")$get_provider()@extra_args)
   }))
if (file.exists("data/store/survai_public.duckdb")) local({
  pc = store_connect("data/store/survai_public.duckdb")
  on.exit(dbDisconnect(pc))
  ok("public: the public store holds no private document, passage, formula or code block",
     !length(store_private_docs(pc)) &&
       dbGetQuery(pc, "SELECT count(*) AS n FROM passages WHERE doc_id NOT IN (SELECT id FROM docs)")$n == 0 &&
       dbGetQuery(pc, "SELECT count(*) AS n FROM formulas WHERE doc_id NOT IN (SELECT id FROM docs)")$n == 0 &&
       dbGetQuery(pc, "SELECT count(*) AS n FROM code WHERE doc_id NOT IN (SELECT id FROM docs)")$n == 0 &&
       !any(grepl("practools|added", library_counts(pc)$source)))
}) else cat("--   public: no public store here (build/store.R public), its check is skipped\n")
local({
  old = Sys.getenv("OPENROUTER_API_KEY", unset = NA)
  on.exit(if (is.na(old)) Sys.unsetenv("OPENROUTER_API_KEY") else Sys.setenv(OPENROUTER_API_KEY = old))
  Sys.setenv(OPENROUTER_API_KEY = "server-key-not-real")
  with_stub("SERVER_KEY", TRUE, with_stub("PUBLIC", TRUE, with_stub("MODEL_PROFILE", "public", with_stub("APP_LLM", profile_chat_llm("public"), {
    e = new.env(parent = globalenv())
    e$APP_LOGO = ""; e$APP_OFFICE = ""   # as app.R's public section sets them
    walk(keep(as.list(parse("app.R", keep.source = FALSE)), function(x) is.call(x) && identical(x[[1]], as.name("<-")) &&
                as.character(x[[2]]) %in% c("START_WHAT", "START_STEPS_TEXT", "ui")), eval, envir = e)
    html = as.character(e$ui)
    ok("public: the AI label is the banner above every page, in today's words; no logo; the three pages; no Report reader",
       grepl(paste0('class="app-banner ai" role="note">', htmltools::htmlEscape(PUBLIC_LABEL)), html, fixed = TRUE) &&
         lengths(regmatches(html, gregexpr("app-banner", html))) == 1L && !grepl("app-logo", html) &&
         identical(regmatches(html, gregexpr('data-value="(Start here|Ask|Methodology)"', html))[[1]][1:3],
                   c('data-value="Start here"', 'data-value="Ask"', 'data-value="Methodology"')) &&
         !grepl("Report reader", html) && grepl("Kevin's AI assistant", html))
    ok("public: every session uses the server's key; the key box takes none and the page never holds the key",
       identical(session_key("any-session"), "server-key-not-real") && !grepl("password|Paste your key", html) &&
         !grepl("server-key-not-real", html) && grepl("server's own key", html))
    # The Ask tab under the public profile: the hand route is there, but not needed while the server
    #   key is there (no "needs a key" line, even before any key check has run: key_ok stays FALSE).
    hand_with = function() {
      h = NULL
      shiny::testServer(mod_ask_server, args = list(state = new_state(), con = con, asker = stub_ask), {
        session$flushReact()
        h <<- html_of(output$hand)
      })
      h
    }
    h = hand_with()
    ok("public: with the server's key the Ask tab draws no field input and does not send the visitor to fill in by hand; the hand link stays",
       grepl("app-hand-link", h, fixed = TRUE) && !grepl(HAND_NO_KEY, h, fixed = TRUE) && !grepl("data-field=", h, fixed = TRUE) &&
         !grepl("not available", h, fixed = TRUE))
    Sys.setenv(OPENROUTER_API_KEY = "")
    ok("public: with no server key a question is refused with a plain note", is.null(session_key("x")) && grepl("not available", no_key_note()))
    h0 = hand_with()
    ok("public: with no server key the Ask tab says once that the assistant is not available, as the hand route's no-key line before the hand link, and does not ask for a key",
       grepl(paste0('class="app-hand-nokey">', no_key_note()), h0, fixed = TRUE) && lengths(regmatches(h0, gregexpr(no_key_note(), h0, fixed = TRUE))) == 1L &&
         regexpr(no_key_note(), h0, fixed = TRUE) < regexpr("app-hand-link", h0, fixed = TRUE) && !grepl(HAND_NO_KEY, h0, fixed = TRUE) &&
         !grepl("paste one", h0, fixed = TRUE))
    st0 = new_state()
    chat_session(st0, ask_reply, function(session, sent) {
      session$setInputs(`chat-chat_user_input` = "What is a design effect?")
      ok("public: with no server key the chat says the assistant is not available, and sends nothing",
         sent$n == 0L && grepl("not available", said_by_chat(st0)$text, fixed = TRUE) && calls_made(session$token) == 0L)
    })
    Sys.setenv(OPENROUTER_API_KEY = "server-key-not-real")
    st = new_state()
    with_stub("CALLS_PER_WINDOW", 4L, with_stub("CALLS_PER_DAY", NA_integer_, chat_session(st, ask_reply, function(session, sent) {
      session$setInputs(`chat-chat_user_input` = "Hello")
      propose(st, "question", plan$question)
      session$flushReact()
      strip_approve(session)
      session$flushReact()
      session$setInputs(`chat-chat_user_input` = "Are you Kevin?")
      ok("public: with the server's key the chat and the question count against the per-visit limit, in words for a visitor",
         sent$n == 1L && .stub$question == plan$question && calls_made(session$token) == 4L &&
           grepl("one visit allows", said(st)$text) && grepl("Written by an AI model in Kevin's voice", as.character(answer_view(st$result, NULL)), fixed = TRUE))
    })))
  }))))
})
local({
  f = tempfile(fileext = ".txt")
  with_stub("daily_file", function(day = NULL) f, with_stub("CALLS_PER_DAY", 5L, with_stub("CALLS_PER_WINDOW", NA_integer_, {
    add_calls(3L, "day-test")
    ok("public: the daily cap counts every session's calls in one file and stops a question that would pass it",
       calls_today() == 3L && is.null(call_limit_note(2L, "other")) && grepl("today", call_limit_note(3L, "other")))
  })))
  with_stub("SERVER_KEY", TRUE, with_stub("CALLS_PER_WINDOW", 3L, {
    ok("public: the per-visit limit still applies, in words for a visitor", grepl("one visit allows", call_limit_note(4L, "day-test")))
  }))
})
ok("public: answers add Kevin's voice and its AI rules last; other profiles have no voice",
   grepl("first person as Kevin", answer_reflex(plan, "voice.md"), fixed = TRUE) && grepl("not Kevin himself", answer_reflex(plan_a, "voice.md")) &&
     !grepl("Kevin", answer_reflex(plan)))
with_stub("PUBLIC", TRUE, shiny::testServer(methodology_server, args = list(con = con), {
  ok("public: the Methodology page names no textbook", !grepl("textbook on", html_of(output$what)) && grepl("open books", html_of(output$what)))
}))

# ---- what must not change, and the contract ---------------------------------------------------------------

source(file.path("tests", "reference.R"))
ok("every request R assembles (plan, rerank, answer, report reader; lookup, follow-up, advice, public with the voice) and what the search returns are the reference's, identical",
   identical(build_reference(con), readRDS(REFERENCE_RDS)))
dbDisconnect(con)

source(file.path("tests", "contract.R"))
res <- contract_run(".")
ok("the contract test passes: all seventeen rules", nrow(res) == 17L && all(res$ok))
local({
  old = Sys.getenv("SURVAI_PROFILE", unset = NA)
  on.exit(if (is.na(old)) Sys.unsetenv("SURVAI_PROFILE") else Sys.setenv(SURVAI_PROFILE = old))
  Sys.setenv(SURVAI_PROFILE = "public")
  r = contract_check(".")
  if (!all(r$ok)) print(r[!r$ok, c("rule", "detail")])
  ok("the contract test passes under the public profile too: the same three pages and all seventeen rules", nrow(r) == 17L && all(r$ok))
})

# The key box at home (T8): an Anthropic key is refused in words, with no network call; any
#   other key goes to check_connection() on the profile's endpoint; with SURVAI_PROFILE unset
#   and the work profile not filled in, the profile is test (OpenRouter).
local({
  r = survai_key_check("sk-ant-not-a-real-key")
  ok("an Anthropic key is refused with the reason, before any call", !r$ok && identical(r$message, SURVAI_ANTHROPIC_KEY))
  or = list(base_url = "https://openrouter.ai/api/v1", model = "anthropic/claude-sonnet-5.5")
  stub = function(key_status, ids) function(url, key = NULL)
    if (endsWith(url, "/key")) list(status = key_status, body = NULL) else list(status = 200L, body = list(data = purrr::map(ids, function(i) list(id = i))))
  ok("an OpenRouter key is checked on OpenRouter's key endpoint, then the model on its list",
     isTRUE(survai_key_check("sk-or-x", or, stub(200L, c("a/b", or$model)))$ok) &&
       !survai_key_check("sk-or-x", or, stub(401L, or$model))$ok &&
       grepl("does not list", survai_key_check("sk-or-x", or, stub(200L, "a/b"))$message, fixed = TRUE))
  e = new.env()
  old = Sys.getenv("SURVAI_PROFILE", unset = NA)
  Sys.unsetenv("SURVAI_PROFILE")
  e$MODEL_PROFILES = MODEL_PROFILES
  eval(parse(text = paste(readLines("app.R")[seq(grep("^MODEL_PROFILE <- local", readLines("app.R")), length.out = 4L)], collapse = "\n")), envir = e)
  if (!is.na(old)) Sys.setenv(SURVAI_PROFILE = old)
  ok("with SURVAI_PROFILE unset and the work profile not filled in, the profile is test (OpenRouter)",
     identical(e$MODEL_PROFILE, if (grepl("^<", MODEL_PROFILES$work$base_url)) "test" else "work"))
})
cat("All checks passed.\n")

# expert_requests.R: the requests the expert pipeline builds for fixed questions, kept as hashes,
# counts, model ids and kinds only, so that tests/test_expert_reference.R can compare them with those
# recorded from the code in its old folder (tests/expert_reference.json). No text, id or title of the
# library is kept. Definitions only. The caller makes neutral_text() the identity, so that the
# cleaner is tested apart.

EXPERT_QUESTION <- "What is the variance of the ratio estimator under simple random sampling?"
REF_SURVEY <- list(population = "adults in the country", counts = "5,000 selected, 1,400 answered",
                   design = "two-stage, schools then pupils", weight = "wt", strata = "", cluster = "psu")
REF_CONTEXT <- list(turns = list(list(question = "What is a ratio estimator?",
                                      answer = "It divides one estimated total by another [S1].")))

ref_plan <- function() list(question = EXPERT_QUESTION, intents = c("formula", "concept"),
  queries = c("variance ratio estimator simple random sampling"),
  tags = list(tse = "sampling", stage = "variance estimation", design = "SRS", topic = "ratio estimation"),
  formula_query = "variance of the ratio estimator", code_query = "", dropped = NULL)
ref_plan_advice <- function() clean_plan(list(mode = "advice", decision = "Whether to trim the raked weights",
  error_sources = c("adjustment", "sampling", "made up"), intents = c("advice", "formula"),
  tags = list(tse = "adjustment", stage = "weighting", design = list(), topic = c("raking", "weight trimming")),
  parts = list(list(question = "variance cost of unequal weights", queries = c("unequal weighting effect design effect weights"),
                    formula_query = "design effect unequal weighting", code_query = ""),
               list(question = "bias from trimming weights", queries = c("weight trimming bias variance trade-off"),
                    formula_query = "", code_query = "")),
  more_than_four = FALSE), read_vocab(), "After raking my weights run from 0.1 to 25. Should I trim them?")

ref_h <- function(x) if (is.null(x)) NULL else purrr::map_chr(as.character(x), rlang::hash)
ref_hash_cols <- function(d, keep, hash) {
  if (is.null(d) || !nrow(d)) return(NULL)
  d = as.data.frame(d)[, intersect(c(keep, hash), names(d)), drop = FALSE]
  d[intersect(hash, names(d))] = purrr::map(d[intersect(hash, names(d))], ref_h)
  d
}
ref_gathered <- function(g) list(
  sources = ref_hash_cols(g$sources, c("label", "kind", "passage_id", "ref"), c("title", "heading", "pages", "text")),
  formulas = ref_hash_cols(g$formulas, c("fid", "group_id", "passage_id"), c("name", "latex")),
  code = ref_hash_cols(g$code, c("cid", "code_id", "passage_id"), "code"),
  retrieval = g$retrieval[c("mode", "reranked", "calls")])
ref_seal_table <- function(d) if (is.null(d)) NULL else list(n = nrow(d), columns = purrr::map_chr(as.list(d), rlang::hash))
ref_seal_gathered <- function(g) list(sources = ref_seal_table(g$sources), formulas = ref_seal_table(g$formulas),
                                      code = ref_seal_table(g$code), retrieval = g$retrieval)
ref_seal <- function(q) {
  q$gathered = ref_seal_gathered(q$gathered)
  q$gathered_reranked = ref_seal_gathered(q$gathered_reranked)
  q
}

# Every call the code would make, recorded instead of sent.
ref_recorder <- function(replies = list()) {
  rec = new.env()
  rec$calls = list()
  list(rec = rec, fn = function(m, kind, system, user, key, schema = NULL) {
    rec$calls = c(rec$calls, list(list(model = m$id, kind = kind, system = system, user = ref_h(user),
                                       user_chars = nchar(user))))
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
ref_question <- function(con, plan, profile, survey = NULL, context = NULL) {
  r = ref_recorder(list(rerank = '{"best": ["P3", "P1", "P7"]}'))
  pr = plan_request(plan$question, context, survey)
  g_kw = ref_stub("RERANK", FALSE, gather(con, plan, profile, "k"))
  g_rr = ref_stub("call_model", r$fn, ref_stub("RERANK", TRUE, gather(con, plan, profile, "k")))
  user = answer_user(plan$question, g_kw, context, survey)
  list(plan_request = list(system = pr$system, user = pr$user), gathered = ref_gathered(g_kw),
       gathered_reranked = ref_gathered(g_rr), rerank_calls = r$rec$calls,
       answer = list(system = answer_reflex(g_kw$plan), user = ref_h(user), user_chars = nchar(user),
                     model = call_model_for(profile, "answer")$id))
}

# The chat's plan request for one question.
ref_chat_plan <- function(profile) {
  r = ref_recorder()
  ref_stub("call_model", r$fn, chat_plan(EXPERT_QUESTION, profile, "k"))
  r$rec$calls
}

ref_pdf <- function() {
  f = tempfile(fileext = ".pdf")
  grDevices::pdf(f)
  plot.new()
  purrr::walk(1:8, function(i) text(0.5, 1 - i / 10, paste("The base weight is the inverse of the selection probability, line", i)))
  invisible(grDevices::dev.off())
  f
}

# The requests of the fixed questions and of the report reader, under one profile.
expert_requests <- function(con, profile, pdf) {
  old = RETRIEVAL_MODE
  assign("RETRIEVAL_MODE", "keyword", envir = globalenv())
  on.exit(assign("RETRIEVAL_MODE", old, envir = globalenv()), add = TRUE)
  rep_long = list(pages = c(strrep("The base weight is the inverse of the selection probability. ", 3000),
                            strrep("Replicate weights: 80 jackknife replicates. ", 4000), "Nonresponse adjustment by cells."),
                  paged = TRUE)
  read_with = function(rep) {
    r = ref_recorder(list(report = "## 1. Survey at a glance\nnot stated"))
    ref_stub("call_model", r$fn, read_report(rep, profile, "k"))
    r$rec$calls
  }
  list(
    lookup = ref_seal(ref_question(con, ref_plan(), profile)),
    lookup_followup = ref_seal(ref_question(con, ref_plan(), profile, REF_SURVEY, REF_CONTEXT)),
    advice = ref_seal(ref_question(con, ref_plan_advice(), profile, REF_SURVEY)),
    report_short = read_with(report_text(pdf, "report.pdf")),
    report_long = read_with(rep_long))
}

# The three rewordings of the system texts made when the prompts moved.
ref_reword <- function(x) {
  x = gsub("\\ba(\\s+)homework or exam", "an\\1exercise or exam", x, perl = TRUE)
  gsub("or a(\\s+)homework, lab or exam", "or an\\1exercise, lab or exam", x, perl = TRUE)
}

# What is kept of the requests: system texts reworded and hashed, the plan's user text hashed, and the
# fields json and schema left out (json is changed on purpose).
ref_reduce_call <- function(x) list(model = x$model, kind = x$kind, system = ref_h(ref_reword(x$system)),
                                    user = x$user, user_chars = x$user_chars)
ref_reduce_question <- function(q) list(
  plan_request = list(system = ref_h(ref_reword(q$plan_request$system)), user = ref_h(q$plan_request$user)),
  gathered = q$gathered, gathered_reranked = q$gathered_reranked,
  rerank_calls = purrr::map(q$rerank_calls, ref_reduce_call),
  answer = list(model = q$answer$model, system = ref_h(ref_reword(q$answer$system)), user = q$answer$user,
                user_chars = q$answer$user_chars))
ref_reduce <- function(x, chat_calls) list(
  lookup = ref_reduce_question(x$lookup), lookup_followup = ref_reduce_question(x$lookup_followup),
  advice = ref_reduce_question(x$advice), report_short = purrr::map(x$report_short, ref_reduce_call),
  report_long = purrr::map(x$report_long, ref_reduce_call), chat_plan = purrr::map(chat_calls, ref_reduce_call))
ref_json <- function(x) as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", digits = NA, pretty = TRUE))

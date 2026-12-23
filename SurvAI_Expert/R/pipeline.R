# pipeline.R: the question-answering logic. plan_question() (one call to the worker), gather() (the
#   search: search_library() in R/retrieve.R, with its rerank call), answer_question() (one call to
#   the adviser) and ask(), which runs them with the check and the rendering of R/render.R. Models are
#   called through ellmer only; the key is passed to each call as credentials and never kept.
#   Function definitions and constants only.

LLM_MAX_TOKENS <- c(plan = 4000L, rerank = 4000L, answer = 16000L, judge = 6000L, report = 32000L, convert = 8000L, label = 8000L, skill = 8000L, manager = 4000L)   # thinking counts against these
LLM_ROLE <- c(plan = "worker", rerank = "worker", answer = "adviser", judge = "adviser", report = "adviser", convert = "worker", label = "worker", skill = "worker", manager = "manager")   # the profile entry each kind of call uses
LLM_TIMEOUT_S <- 600
INTENTS <- c("formula", "code", "advice", "concept")
MODES <- c("lookup", "advice")   # lookup: the answer is in the library; advice: a situation to weigh (www/pipeline/advise.md)
ADVICE_KINDS <- c("guidance", "worked example", "definition")   # kinds of passage raised in the ranking for advice
GATHER_PASSAGES <- c(lookup = 10L, advice = 12L)
GATHER_FORMULAS <- 6L
GATHER_CODE <- 4L          # when the plan wants code or a formula
PLAN_LIMITS <- c(tse = 2L, stage = 2L, design = 2L, topic = 3L)
PLAN_QUERIES <- 3L        # per part
PLAN_PARTS <- 4L          # a message with more distinct questions is answered for the first PLAN_PARTS
SOURCE_TEXT_CHARS <- 3000L

.store <- new.env(parent = emptyenv())

# The library store as the app reads it: the memory store of MEMORY_DIR (R/memory.R), loaded once per R
#   process; every call after the first returns the same object. No database package is used.
store_con <- function() {
  if (is.null(.store$con)) {
    if (!file.exists(file.path(MEMORY_DIR, "meta.rds")))
      stop("The store ", MEMORY_DIR, " is missing: run build/store.R", if (isTRUE(PUBLIC)) " public", " export first.", call. = FALSE)
    .store$con = memory_store(MEMORY_DIR)
  }
  .store$con
}

# One role of the profile ("worker", "adviser", "manager" or "embed") with the profile's base_url; a setting
#   still holding a <placeholder> stops with a plain message.
profile_model <- function(profile = MODEL_PROFILE, role = "adviser") {
  p = MODEL_PROFILES[[profile]]
  m = p[[role]]
  if (is.null(m)) stop("There is no '", role, "' role in profile '", profile, "' in MODEL_PROFILES (app.R).", call. = FALSE)
  ph = c(placeholders(p[c("base_url", "key_env")]), paste0(role, "$", placeholders(m))[length(placeholders(m)) > 0])
  if (length(ph)) stop("The '", profile, "' profile is not filled in yet: set ", paste(ph, collapse = ", "),
                       " in MODEL_PROFILES in app.R.", call. = FALSE)
  # A role's own base_url (the embed role where the chat models' endpoint has no embeddings) comes before the profile's.
  c(m[names(m) != "base_url"], list(base_url = m$base_url %||% p$base_url), if (!is.null(p$api_args)) list(api_args = p$api_args))
}

# The key of a profile, from the environment variable it names (console, tests, build).
profile_key <- function(profile = MODEL_PROFILE, var = MODEL_PROFILES[[profile]]$key_env) Sys.getenv(var %||% "")

# The key one role's calls carry: the role's own where it names one (embed$key_env), else the key given.
role_key <- function(m, key) if (is.null(m$key_env)) key else profile_key(var = m$key_env)

# The model a kind of call uses.
call_model_for <- function(profile, kind) profile_model(profile, LLM_ROLE[[kind]])

# The instruction files are in PIPELINE_DIR (www/pipeline/).
read_reflex <- function(name) paste(readLines(file.path(PIPELINE_DIR, name), warn = FALSE, encoding = "UTF-8"), collapse = "
")
read_vocab <- function() utils::read.csv(VOCAB_CSV, colClasses = "character", encoding = "UTF-8")

# The body fields one kind of call adds: reasoning effort, the JSON schema, then the profile's own
#   api_args (the public profile's OpenRouter routing preference, app.R).
model_api_args <- function(m, kind, schema = NULL)
  c(compact(list(reasoning_effort = if (is.na(m$effort[kind] %||% NA)) NULL else unname(m$effort[kind]),
                 response_format = if (!is.null(schema) && identical(m$json, "response_format"))
                   list(type = "json_schema", json_schema = list(name = "reply", schema = schema, strict = TRUE)))),
    m$api_args)

# The ellmer chat for one kind of call.
model_chat <- function(m, kind, system, key, schema = NULL) {
  if (is.null(key) || !nzchar(key)) stop("No key: set the variable the profile's key_env names, or pass key =.", call. = FALSE)
  if (grepl("openrouter[.]ai", m$base_url) && grepl("anthropic|claude", m$id, ignore.case = TRUE))
    stop("Claude models are not called through OpenRouter: use a Claude API profile (SURVAI_PROFILE test or sonnet).", call. = FALSE)
  ellmer::chat_openai_compatible(
    base_url = m$base_url, name = sub("^[a-z]+://([^/]+).*$", "\\1", m$base_url), system_prompt = system,
    credentials = function() key, model = m$id, params = ellmer::params(max_tokens = LLM_MAX_TOKENS[[kind]]), echo = "none",
    api_args = model_api_args(m, kind, schema))
}

# Tokens, seconds and an approximate cost of a finished chat.
chat_usage <- function(chat, m, t0) {
  tk = chat$get_tokens()
  tok = c(input = sum(tk$input), output = sum(tk$output), cached = sum(tk$cached_input))
  list(tokens = tok, sec = as.numeric(difftime(Sys.time(), t0, units = "secs")), usd = sum(tok[c("input", "output")] * m$price[c("input", "output")]) / 1e6)
}

# A failed call's message with the key removed. When the endpoint refuses a feature, say which of the
#   profile's three settings to change (app.R): nothing is switched off silently.
call_error <- function(e, key) {
  msg = gsub(key, "[key]", conditionMessage(e), fixed = TRUE)
  hint = c("response_format|json_schema|structured" = "set json = \"prompt\"", "reasoning|effort" = "set effort = NULL")
  h = hint[map_lgl(names(hint), function(rx) grepl(rx, msg, ignore.case = TRUE))]
  if (length(h)) paste0(msg, "\nIf the endpoint does not support this, ", paste(h, collapse = " or "), " in this profile in app.R.") else msg
}

# One call: the reply text with attribute usage.
call_model <- function(m, kind, system, user, key, schema = NULL) {
  chat = model_chat(m, kind, system, key, schema)
  t0 = Sys.time()
  old = options(ellmer_timeout_s = getOption("survai_timeout_s", LLM_TIMEOUT_S))   # the agent loop shortens it (R/agent.R)
  on.exit(options(old), add = TRUE)
  txt = tryCatch(chat$chat(user), error = function(e) stop(call_error(e, key), call. = FALSE))
  structure(as.character(txt), usage = chat_usage(chat, m, t0))
}

parse_json_reply <- function(txt) {
  j = str_sub(txt, str_locate(txt, fixed("{"))[1], str_locate_all(txt, fixed("}"))[[1]] |> (function(x) x[nrow(x), 1])())
  tryCatch(jsonlite::fromJSON(j, simplifyVector = TRUE), error = function(e) stop("The model's reply is not valid JSON.", call. = FALSE))
}

# ---- plan ---------------------------------------------------------------------------------------------------

plan_schema <- function(v) {
  arr = function(items) list(type = "array", items = items)
  enum = function(x) list(type = "string", enum = as.list(x))
  f = names(PLAN_LIMITS)
  tags = list(type = "object", additionalProperties = FALSE, required = as.list(f),
              properties = set_names(map(f, function(x) arr(enum(v$value[v$facet == x]))), f))
  part = list(type = "object", additionalProperties = FALSE, required = list("question", "queries", "formula_query", "code_query"),
              properties = list(question = list(type = "string"), queries = arr(list(type = "string")),
                                formula_query = list(type = "string"), code_query = list(type = "string")))
  list(type = "object", additionalProperties = FALSE,
       required = list("mode", "decision", "error_sources", "intents", "tags", "parts", "more_than_four"),
       properties = list(mode = enum(MODES), decision = list(type = "string"), error_sources = arr(enum(v$value[v$facet == "tse"])),
                         intents = arr(enum(INTENTS)), tags = tags, parts = arr(part), more_than_four = list(type = "boolean")))
}

# Fields checked in R: unknown intents and tag values are dropped (and listed in $dropped); at most
#   PLAN_PARTS parts. A single part searches with the whole message as its question. $queries,
#   $formula_query and $code_query join the parts', for reports.
clean_plan <- function(p, v, question) {
  tags = imap(PLAN_LIMITS, function(lim, f) unique(as.character(unlist(p$tags[[f]]))))
  ok = imap(tags, function(x, f) head(x[x %in% v$value[v$facet == f]], PLAN_LIMITS[[f]]))
  raw = if (is.data.frame(p$parts)) pmap(p$parts, list) else p$parts %||% list()
  parts = map(raw, function(x) {
    q = str_squish(as.character(x$question %||% ""))
    qs = head(discard(str_squish(as.character(unlist(x$queries))), function(y) !nzchar(y)), PLAN_QUERIES)
    list(question = q, queries = if (length(qs)) qs else q,
         formula_query = str_squish(as.character(x$formula_query %||% "")), code_query = str_squish(as.character(x$code_query %||% "")))
  }) |> discard(function(x) !any(nzchar(c(x$question, x$queries))))
  more = isTRUE(p$more_than_four) || length(parts) > PLAN_PARTS
  parts = head(parts, PLAN_PARTS)
  if (!length(parts)) parts = list(list(question = question, queries = question, formula_query = "", code_query = ""))
  if (length(parts) == 1L) parts[[1]]$question = question
  first = function(x) { x = x[nzchar(x)]; if (length(x)) x[1] else "" }
  list(question = question, mode = if (identical(as.character(p$mode %||% ""), "advice")) "advice" else "lookup",
       decision = str_squish(as.character(p$decision %||% "")[1]),
       error_sources = intersect(as.character(unlist(p$error_sources)), setdiff(v$value[v$facet == "tse"], "none")),
       intents = intersect(as.character(unlist(p$intents)), INTENTS), tags = ok, parts = parts,
       more_than_four = more, queries = unique(unlist(map(parts, "queries"))),
       formula_query = first(map_chr(parts, "formula_query")), code_query = first(map_chr(parts, "code_query")),
       dropped = unlist(imap(tags, function(x, f) if (length(setdiff(x, ok[[f]]))) paste0(f, ": ", setdiff(x, ok[[f]])))))
}

# No sampling setting is sent: some endpoints refuse a non-default temperature.
plan_request <- function(question, context = NULL, my_data = NULL) {
  v = read_vocab()
  w = v[v$facet %in% names(PLAN_LIMITS), ]
  list(v = v, schema = plan_schema(v), user = paste0(context_text(context), question, survey_text(my_data)),
       system = paste0(read_reflex("plan.md"), "\n\nVocabulary (facet: value: definition):\n",
                       paste(w$facet, w$value, w$definition, sep = ": ", collapse = "\n")))
}

# A reply that is not valid JSON (possible when the profile's json is "prompt") is asked for once more.
JSON_AGAIN <- "\n\nYour last reply was not one valid JSON object. Reply again with the JSON object only: no words before or after it, no code fence."

# Usage of two calls made for one purpose, added up; $calls is how many they were (a usage without it is one call).
add_usage <- function(a, b) if (is.null(a)) b else list(calls = usage_calls(a) + usage_calls(b), tokens = a$tokens + b$tokens, sec = a$sec + b$sec, usd = a$usd + b$usd)

usage_calls <- function(u) if (is.null(u)) 0L else u$calls %||% 1L

# One call whose reply must be a JSON object (the plan, the judges): the parsed reply with attribute
#   usage, asked for once more when the reply is not valid JSON; the usage counts both calls.
call_json <- function(m, kind, system, user, key, schema = NULL) {
  r = call_model(m, kind, system, user, key, schema)
  tryCatch(structure(parse_json_reply(r), usage = attr(r, "usage")), error = function(e) {
    r2 = call_model(m, kind, system, paste0(user, JSON_AGAIN), key, schema)
    structure(parse_json_reply(r2), usage = add_usage(attr(r, "usage"), attr(r2, "usage")))
  })
}

plan_question <- function(question, profile = MODEL_PROFILE, key = profile_key(profile), context = NULL, my_data = NULL) {
  req = plan_request(question, context, my_data)
  j = call_json(call_model_for(profile, "plan"), "plan", req$system, req$user, key, req$schema)
  structure(clean_plan(j, req$v, question), usage = attr(j, "usage"))
}

# A mode given by the caller (the tests, the console) replaces the plan's; in the app the plan decides.
force_mode <- function(plan, mode = NULL) {
  if (!is.null(mode) && mode %in% MODES) plan$mode = mode
  plan
}

# ---- the chat's turn ----------------------------------------------------------------------------------------
# One message: the plan decides whether it is a lookup or advice, and may instead hold a short reply to a
#   message no search could help with (a greeting, "who are you?", something too vague): www/pipeline/chat.md.
#   Such a reply makes no search and no other call. R shows it only when it is short and holds no formula,
#   number, code or citation; otherwise the message is searched and answered as any other.
REPLY_MAX_CHARS <- 600L
chat_reply_text <- function(x) {
  x = str_trim(as.character(unlist(x) %||% "")[1])
  if (is.na(x) || !nzchar(x) || nchar(x) > REPLY_MAX_CHARS || str_detect(x, "[0-9`$=<>]|\\[S|\\{\\{")) return(NULL)
  x
}
chat_plan <- function(question, profile = MODEL_PROFILE, key = profile_key(profile), context = NULL) {
  req = plan_request(question, context)
  req$schema$properties$reply = list(type = "string")
  req$schema$required = c(req$schema$required, "reply")
  system = paste(c(req$system, read_reflex("chat.md"), read_reflex("persona.md"), if (!is.null(VOICE_REFLEX)) read_reflex(VOICE_REFLEX),
                   "Reply with the JSON object only."), collapse = "\n\n")
  j = call_json(call_model_for(profile, "plan"), "plan", system, req$user, key, req$schema)
  plan = structure(clean_plan(j, req$v, question), usage = attr(j, "usage"))
  plan$reply = chat_reply_text(j$reply)
  plan
}
# ask() for the chat: list(reply, calls, usd) for a plain reply, else ask()'s result.
converse <- function(question, profile = MODEL_PROFILE, key = profile_key(profile), con = store_con(), context = NULL, ...,
                     on_stage = function(s) NULL) {
  on_stage("plan")
  plan = chat_plan(question, profile, key, context)
  u = attr(plan, "usage")
  if (!is.null(plan$reply)) return(list(question = question, reply = plan$reply, calls = usage_calls(u), usd = u$usd))
  r = ask(question, profile, key, con, plan = plan, context = context, ..., on_stage = function(s) if (s != "plan") on_stage(s))
  r$sec[["plan"]] = u$sec
  r
}

# ---- gather -------------------------------------------------------------------------------------------------

# The parts of a plan; a plan made without parts (an older plan, or a test's) is one part.
plan_parts <- function(plan) plan$parts %||%
  list(list(question = plan$question, queries = plan$queries, formula_query = plan$formula_query %||% "", code_query = plan$code_query %||% ""))

# Every string a plan searches with: each part's queries, question, formula and code queries.
plan_queries <- function(plan) {
  x = unlist(map(plan_parts(plan), function(p) c(p$queries, p$question, p$formula_query, p$code_query)))
  unique(x[nzchar(x %||% "")])
}

# What the answer is given: the search of a plan's strings (advice raises guidance, worked examples
#   and definitions; tags boost, never filter), with labels S1, S2, ... for the sources, F1, ... for
#   the formulas and C1, ... for the code. pin: a formula group given first, as F1.
gather <- function(con, plan, profile = MODEL_PROFILE, key = profile_key(profile), pin = NULL) {
  advice = identical(plan$mode, "advice")
  parts = plan_parts(plan)
  want_c = any(c("code", "formula") %in% plan$intents) || !is.null(pin) || any(nzchar(map_chr(parts, function(p) p$code_query %||% "")))
  r = search_library(con, plan_queries(plan), question = plan$question, profile = profile, key = key,
                     k = c(passages = GATHER_PASSAGES[[if (advice) "advice" else "lookup"]], formulas = GATHER_FORMULAS, code = if (want_c) GATHER_CODE else 0L),
                     tags = plan_tags(plan))
  gathered_from(r, plan, pin)
}

# The tags a search boosts with: the plan's, and for advice the kinds of passage it raises.
plan_tags <- function(plan) if (identical(plan$mode, "advice")) c(plan$tags, list(kind = ADVICE_KINDS)) else plan$tags

# What gather() returns, from what search_library() returned (or the merge of several searches, R/agent.R):
#   the sources labelled S1, ... with the pinned formula first among the formulas.
gathered_from <- function(r, plan, pin = NULL) {
  Fm = bind_rows(pin, r$formulas)
  if (nrow(Fm)) Fm = Fm |> distinct(group_id, .keep_all = TRUE) |> mutate(fid = paste0("F", row_number()))
  Kc = r$code
  if (nrow(Kc)) Kc = mutate(Kc, cid = paste0("C", row_number()))
  col = function(d, x) if (x %in% names(d)) d[[x]] else character()
  src = bind_rows(tibble(kind = "passage", passage_id = r$passages$passage_id, ref = r$passages$passage_id),
                  tibble(kind = "formula", passage_id = col(Fm, "passage_id"), ref = col(Fm, "fid")),
                  tibble(kind = "code", passage_id = col(Kc, "passage_id"), ref = col(Kc, "cid"))) |>
    mutate(label = paste0("S", row_number()), .before = 1, doc_id = str_remove(passage_id, "#[^#]*$")) |>
    left_join(distinct(r$cards, id, .keep_all = TRUE), by = c(passage_id = "id")) |> rename(heading = heading_path) |>
    mutate(across(c(title, markdown, heading, pages, description, text), function(x) coalesce(x, "")))
  list(plan = plan, sources = src, formulas = Fm, code = Kc, known_fns = r$functions,
       retrieval = r[c("mode", "note", "reranked", "rerank_note", "calls", "usd")])
}

# Teaching material carries paths, course codes, homework and exam names and Kevin's name, in headings, text
#   and code. This takes them out of what a model reads, so that it cannot repeat them. It changes only the
#   request: the store, ids, search and citation labels are untouched. The public copy (Kevin's voice) is left
#   as it is. A quoted path becomes "my_data.<ext>" or "my_folder"; SURV000 becomes "survey", which stays a
#   valid piece of an R name.
PRIVATE_PATH_PART <- "(?:UMD|jpsm|SURV(?:Meth)?[ _-]?[0-9]{3}|Linares|homework|midterm)"
NEUTRAL_RULES <- c(
  "(?i)([\"'])(?=[^\"'\n]*[/\\\\])(?=[^\"'\n]*%s)[^\"'\n]*?\\.([A-Za-z0-9]{1,8})\\1" = "\\1my_data.\\2\\1",
  "(?i)([\"'])(?=[^\"'\n]*[/\\\\])(?=[^\"'\n]*%s)[^\"'\n]*\\1" = "\\1my_folder\\1",
  "(?i)(?:[A-Za-z]:|~)?(?:[A-Za-z0-9_.-]*[/\\\\])+(?=[A-Za-z0-9_./\\\\-]*%s)[A-Za-z0-9_./\\\\-]+" = "my_folder",
  "([\"'])(?:[A-Za-z]:|~)[/\\\\]+(?:Users|repos|OneDrive)[^\"'\n]*?\\.([A-Za-z0-9]{1,8})\\1" = "\\1my_data.\\2\\1",
  "(?<![A-Za-z])(?:[A-Za-z]:|~)[/\\\\]+(?:Users|repos|OneDrive)[^\\s\"')]*" = "my_folder",
  "(?i)(?:Kevin[ _]+)?Linares(?:,? +(?:MA|MS|PhD)\\b)*|\\bKevin\\b" = "the analyst",
  "(?i)University of Maryland|Joint Program in Survey Methodology" = "the university",
  "(?<![A-Za-z])(?:UMD|JPSM)(?![A-Za-z])|(?i:jpsm)(?=[_/])" = "the university",
  "(?i)(?<![A-Za-z])SURV(?:Meth)?[ _-]?[0-9]{3}(?![0-9])" = "survey",
  "(?<![A-Za-z])(?:[Hh]omework|HOMEWORK|HW|hw)[ _#-]*(?=[0-9])|(?<![A-Za-z])(?:[Aa]ssignment|ASSIGNMENT)[ _#-]*(?=[0-9])" = "exercise_",
  "(?i)(?<![A-Za-z])(?:homeworks?|midterms?|mid-term)(?![A-Za-z])|(?<![A-Za-z])final exam(?![A-Za-z])" = "exercise")
neutral_text <- function(x, public = isTRUE(PUBLIC)) {
  if (public || !length(x)) return(x)
  rules = set_names(unname(NEUTRAL_RULES), str_replace_all(names(NEUTRAL_RULES), fixed("%s"), PRIVATE_PATH_PART))
  reduce(seq_along(rules), function(t, i) str_replace_all(t, names(rules)[i], rules[[i]]), .init = x)
}

# The sources as the answering model reads them.
sources_text <- function(g) {
  s = g$sources
  title = if ("markdown" %in% names(s)) source_title(s$markdown, s$title) else s$title
  pmap_chr(list(s$label, s$kind, s$ref, title, s$heading, s$pages, s$text), function(l, k, r, ti, h, pg, tx) {
    head_line = paste(discard(c(ti, h, pg), function(x) !nzchar(x)), collapse = " | ")
    switch(k,
      passage = paste0("[", l, "] ", head_line, "\n", str_trunc(tx, SOURCE_TEXT_CHARS)),
      formula = with(g$formulas[g$formulas$fid == r, ], paste0(
        "[", l, "] Formula ", r, ": ", name, ". Role: ", role, "; design: ", design, "; general: ", general,
        if (nzchar(coalesce(symbols, ""))) paste0("\nSymbols: ", symbols) else "",
        if (nzchar(coalesce(condition, ""))) paste0("\nCondition: ", condition) else "",
        "\nLaTeX (for reading only; show it with the token {{F:", r, "}}): ", latex)),
      code = with(g$code[g$code$cid == r, ], paste0("[", l, "] R code ", r, " from ", head_line, ": ", task,
                                                    "\nPackages: ", packages, "\n```r\n", code, "\n```")))
  }) |> neutral_text() |> paste(collapse = "\n\n")
}

# ---- answer and ask -----------------------------------------------------------------------------------------

# A follow-up: the last CONTEXT_TURNS questions and answers (each answer cut to CONTEXT_ANSWER_CHARS),
#   so a discussion can build. context is list(turns = list(list(question, answer), ...)); the older
#   list(question, answer) is one turn.
CONTEXT_ANSWER_CHARS <- 1500L
CONTEXT_TURNS <- 3L
context_turns <- function(context) {
  if (is.null(context)) return(list())
  if (!is.null(context$turns)) return(tail(context$turns, CONTEXT_TURNS))
  if (nzchar(context$question %||% "")) list(context[c("question", "answer")]) else list()
}
add_turn <- function(context, question, answer)
  compact(list(turns = tail(c(context_turns(context), list(list(question = question, answer = answer))), CONTEXT_TURNS), report = context$report))
# context$report, list(name, text), is the summary of the report uploaded last: kept for the whole conversation.
CONTEXT_REPORT_CHARS <- 12000L
report_context <- function(context) {
  r = context$report
  if (is.null(r)) return("")
  paste0("The person uploaded a survey's technical report, ", r$name, ". Its summary:\n", str_trunc(r$text, CONTEXT_REPORT_CHARS),
         "\n\nWhen the question is about that report, take facts about it from this summary only, begin the sentence with \"The report\", ",
         "and give its page instead of a citation.\n\n")
}
context_text <- function(context) {
  t = context_turns(context)
  if (!length(t)) return(if (is.null(context$report)) "" else paste0(report_context(context), "Question:\n"))
  paste0(report_context(context), paste(map_chr(t, function(x) paste0("Earlier question:\n", x$question, "\n\nEarlier answer:\n", str_trunc(x$answer %||% "", CONTEXT_ANSWER_CHARS))),
               collapse = "\n\n"),
         "\n\nThe new question follows up on that exchange.\n\nQuestion:\n")
}

# my_data: the survey in the person's words (SURVEY_KEYS), then the columns of their
#   data file, for the R code. Empty fields are left out.
#   The chat passes none (what the person says there is in the question); the console can.
DATA_FIELDS <- c(population = "Who the survey is about", selection = "How people were chosen",
                 collection = "How they answered", counts = "How many were selected and how many answered",
                 estimates = "What must be estimated, and for which groups", limits = "Limits (budget, time, what cannot change)",
                 design = "About the design",
                 weight = "Weight variable", strata = "Strata variable", cluster = "Cluster (PSU) variable",
                 fpc = "Population size (finite population correction) variable", replicates = "Replicate weight variables",
                 outcomes = "Outcome variables")
SURVEY_KEYS <- c("population", "selection", "collection", "counts", "estimates", "limits", "design")
survey_block <- function(my_data, keys, head) {
  x = keep(my_data %||% list(), function(v) is.character(v) && nzchar(str_squish(v)))
  x = x[intersect(keys, names(x))]
  if (!length(x)) return("")
  paste0("\n\n", head, "\n", paste0("- ", DATA_FIELDS[names(x)], ": ", str_squish(unlist(x)), collapse = "\n"))
}
survey_text <- function(my_data) survey_block(my_data, SURVEY_KEYS, "The person's survey (take it into account):")
data_text <- function(my_data) paste0(survey_text(my_data),
  survey_block(my_data, setdiff(names(DATA_FIELDS), SURVEY_KEYS), "The person's data (use these names in any R code):"))

# Advice: the decision and the sources of error the plan named.
advice_text <- function(plan) {
  if (!identical(plan$mode, "advice")) return("")
  paste0(if (nzchar(plan$decision %||% "")) paste0("\n\nThe decision the person faces: ", plan$decision) else "",
         if (length(plan$error_sources)) paste0("\nSources of error at stake: ", paste(plan$error_sources, collapse = ", ")) else "")
}

# What the answering model is told: who it is (persona.md); advise.md for advice, answer.md for a lookup; then, under the public
#   profile, the voice it speaks in (VOICE_REFLEX, app.R), which comes last so that it wins.
answer_reflex <- function(plan, voice = VOICE_REFLEX)
  paste0(read_reflex("persona.md"), "\n\n", read_reflex(if (identical(plan$mode, "advice")) "advise.md" else "answer.md"),
         if (!is.null(voice)) paste0("\n\n", read_reflex(voice)) else "")

# A message of several parts: the parts to answer, each under its own heading.
parts_text <- function(plan) {
  parts = plan_parts(plan)
  if (identical(plan$mode, "advice")) return("")   # an advice plan's parts are search angles, not separate questions
  more = if (isTRUE(plan$more_than_four)) paste0("\nThe message holds more than ", PLAN_PARTS, " questions. Answer only these ",
                                                 PLAN_PARTS, ", and end with one line asking the person to send the others separately.") else ""
  if (length(parts) < 2L) return(more)
  paste0("\n\nThe message asks ", length(parts), " separate questions. Answer each under its own short heading:\n",
         paste0(seq_along(parts), ". ", map_chr(parts, "question"), collapse = "\n"), more)
}

answer_user <- function(question, gathered, context = NULL, my_data = NULL) {
  no_f = if (!nrow(gathered$formulas)) "\n\nNo formula ids were given with these sources: write no {{F:...}} tokens." else ""
  q = if (nzchar(context_text(context))) paste0(context_text(context), question) else paste0("Question:\n", question)
  paste0(q, parts_text(gathered$plan), advice_text(gathered$plan), data_text(my_data), "\n\nSources:\n\n", sources_text(gathered), no_f)
}

answer_question <- function(question, gathered, profile = MODEL_PROFILE, key = profile_key(profile), context = NULL, my_data = NULL)
  call_model(call_model_for(profile, "answer"), "answer", answer_reflex(gathered$plan), answer_user(question, gathered, context, my_data), key)

# pin: a formula group to give first.
#   mode: "lookup" or "advice" to choose; NULL lets the plan decide.
#   gathered: a gather() already made for this plan (the tests), so it is not paid for twice.
#   on_stage("plan" | "search" | "answer") as each starts (the app's progress bar).
#   on_search(text): in agent mode (RETRIEVAL_MODE, app.R), called just before each search with "Searching: <query>".
ask <- function(question, profile = MODEL_PROFILE, key = profile_key(profile), con = store_con(), plan = NULL, context = NULL,
                my_data = NULL, pin = NULL, mode = NULL, gathered = NULL, open_input = NULL, on_stage = function(s) NULL,
                on_search = function(text) NULL) {
  t0 = Sys.time()
  on_stage("plan")
  plan = force_mode(plan %||% plan_question(question, profile, key, context, my_data), mode)
  t1 = Sys.time()
  on_stage("search")
  g = gathered %||% if (identical(RETRIEVAL_MODE, "agent")) agent_gather(con, plan, profile, key, pin, on_search) else gather(con, plan, profile, key, pin)
  t2 = Sys.time()
  on_stage("answer")
  a = answer_question(question, g, profile, key, context, my_data)
  ask_result(question, plan, g, a, c(plan = as.numeric(difftime(t1, t0, units = "secs")),
                                     search = as.numeric(difftime(t2, t1, units = "secs"))), open_input)
}

# What ask() and the app's ask_async() return: the answer checked (against the sources as given),
#   then its sources renumbered in citation order and rendered; $cited lists the cited sources.
ask_result <- function(question, plan, g, a, sec, open_input = NULL) {
  rn = renumber_sources(a, g)
  r = render_answer(rn$answer, rn$gathered, open_input)
  use = compact(list(plan = attr(plan, "usage"), answer = attr(a, "usage")))
  list(question = question, plan = plan, mode = plan$mode %||% "lookup", gathered = g, answer = as.character(a), checks = check_answer(a, g),
       html = r$html, cited = rn$cited, retrieval = g$retrieval, sec = c(sec, answer = attr(a, "usage")$sec %||% NA_real_),
       usd = sum(map_dbl(use, "usd"), g$retrieval$usd, na.rm = TRUE), calls = sum(map_int(use, usage_calls)) + (g$retrieval$calls %||% 0L))
}

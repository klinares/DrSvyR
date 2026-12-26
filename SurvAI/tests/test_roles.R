# test_roles.R: the postdoc and faculty roles with scripted replies. No model and no network.
# Run from inside SurvAI/: Rscript --no-init-file tests/test_roles.R

source("tests/load.R")
source("tests/scripted_chat.R")

store <- store_open("../SurvAI_Expert/data/store/mem/full")
data(api, package = "survey")

# ---- planted respondent values ------------------------------------------------------------------

planted <- sprintf("ZQXRESPONDENT%04d", seq_len(nrow(apistrat)))
apistrat$secret_name <- planted
secret <- planted[7]
school_code <- as.character(apistrat$cds[1])

chunks <- doc_read("tests/fixtures/api/apistrat.md")
chunk_with <- function(x, pattern) x$chunk_id[grepl(pattern, x$text)][1]
sample_id <- chunk_with(chunks, "200 schools")
weight_id <- chunk_with(chunks, "sampling weight")

library_query <- "stratified sample variance estimation with finite population correction"
passage_ids <- store_search(store, library_query, k = ROLE_PASSAGES)$passage_id
ok("the library query finds passages", length(passage_ids) > 0)

requests <- list(
  list(id = "r1", variable = "api00", stat = "mean", event = NULL, domain = list(), by = character(),
       label = paste("Mean score, not", secret, "or", school_code)),
  list(id = "r2", variable = "sch.wide", stat = "proportion",
       event = list(op = "==", value = "Yes"),
       domain = list(list(var = "stype", op = "==", value = "E")), by = character(),
       label = "Elementary schools meeting the target"))

new_ctx <- function(chunks_ = chunks, ...) {
  list2env(list(data = apistrat, chunks = chunks_, store = store, requests = requests,
                answers = list(), dictionary = NULL, log_dir = file.path(tempdir(), "est_roles_log"),
                ...), envir = new.env(parent = emptyenv()))
}

proposal <- function(passages = library_ref(passage_ids[1:2]), report_chunks = c(sample_id, weight_id),
                     documented = list(n_cases = "200", n_strata = "3", n_clusters = ""),
                     evidence = list(n_cases = list(sample_id), n_strata = list(sample_id),
                                     n_clusters = list(), all_taken = list(),
                                     no_design_documented = list(), weight_only_reason = list()),
                     answers = list(all_taken = "not_known", no_design_documented = "not_known",
                                    weight_only_reason = ""),
                     reasons = list("Schools were sampled by type."), questions = list()) {
  list(sampling = "probability", weight = "pw", weight_sums_to = "population",
       strata = list("stype"), cluster = list(), nest = FALSE, fpc = list("fpc"),
       replicate_weights = FALSE, variance_method = "taylor_fpc", documented = documented,
       answers = answers, evidence = evidence, passages = as.list(passages),
       report_chunks = as.list(report_chunks), reasons = reasons, questions = questions)
}

# ---- a postdoc run with real tool execution -----------------------------------------------------

POSTDOC_TOOLS <- c("search_library", "search_report", "list_columns", "design_check",
                   "btw_tool_skill", "btw_tool_docs_help_page")
FACULTY_TOOLS <- c("search_library", "search_report", "btw_tool_skill")

trial <- proposal()
trial$questions <- NULL
s <- scripted_chat(list(
  say_tools(btw_tool_skill = skill_call("choose-variance-estimator")),
  say_tools(search_report = list(query = "sample strata weights"),
            search_library = list(query = library_query),
            list_columns = list()),
  say_tools(design_check = list(declaration = trial)),
  say_tools(btw_tool_skill = skill_call("review-bias-variance")),
  say("I have what I need."),
  say_reply(proposal(reasons = list(paste("Schools were sampled by type, unlike", secret),
                                    "Each type is a stratum."),
                     questions = list(list(id = "fpc", explain = paste("About", secret),
                                           ask = "Is this right?"))))))
ctx <- new_ctx(about = "File: apistrat marker")
decl <- s$run(role_postdoc(ctx, s$make_chat))

ok("every scripted reply was used", s$left() == 0)
ok("the postdoc's task holds R's candidate columns and what is known of the survey",
   grepl("CANDIDATE COLUMNS FOUND IN THE FILE", s$text(1), fixed = TRUE) && grepl("Weight candidates: pw", s$text(1), fixed = TRUE) &&
     grepl("File: apistrat marker", s$text(1), fixed = TRUE))
ctx_shown <- new_ctx(about = "File: apistrat marker")
ctx_shown$decl <- decl
task <- role_review_task(ctx_shown, "design")
ok("and so does the faculty's task",
   all(map_lgl(c("CANDIDATE COLUMNS FOUND IN THE FILE", "Weight candidates: pw", "File: apistrat marker"),
               grepl, x = task, fixed = TRUE)) && !grepl("ZQXRESPONDENT", task))
ok("the postdoc returns a declaration", !inherits(decl, "est_refusal") && startsWith(decl$design_id, "d-"))
ok("it is the one proposed", decl$weight == "pw" && identical(decl$strata, "stype") &&
     decl$documented$n_cases == 200 && decl$documented$n_strata == 3 &&
     identical(decl$design_id, design_id(decl)))
ok("with its passage ids, which the search returned",
   identical(decl$passages, passage_ids[1:2]) && all(passage_ids %in% ctx$retrieved))
ok("and the design can be built", inherits(design_build(apistrat, decl), "survey.design"))
ok("the passages are recorded without their text",
   setequal(ctx$passages$passage_id, passage_ids) && !"text" %in% names(ctx$passages))
ok("the search was logged", file.exists(file.path(ctx$log_dir, "retrieval.jsonl")))
sent <- s$text()
ok("the report chunk came back from search_report", grepl(paste("chunk id:", sample_id), sent, fixed = TRUE))
ok("the passages came back from search_library", grepl(paste("passage id:", library_ref(passage_ids[1])), sent, fixed = TRUE))
ok("list_columns ran", grepl("\"n_distinct\"", sent, fixed = TRUE))
ok("design_check returned messages", grepl("The checks found nothing|C1: The counts were not compared", sent))
ok("the skill was loaded", grepl("# Choose the variance estimator", sent, fixed = TRUE))
ok("another role's skill is refused",
   grepl("That skill is not one of yours", sent, fixed = TRUE) &&
     !grepl("# Review: bias and variance", sent, fixed = TRUE))
ok("the system prompt names the postdoc's three skills",
   all(map_lgl(ROLE_SKILLS$postdoc, function(n) grepl(paste0("- ", n, ": "), s$text(1), fixed = TRUE))))
ok("the postdoc was asked for as 'postdoc'", identical(s$roles, "postdoc"))
ok("its tool list is exactly the expected names", setequal(s$tools(1), POSTDOC_TOOLS) &&
     length(s$tools(1)) == length(POSTDOC_TOOLS) &&
     setequal(names(s$chats[[1]]$get_tools()), POSTDOC_TOOLS))
ok("the typed reply is asked for", !is.null(s$bodies[[length(s$bodies)]]$response_format))
ok("free text in the declaration has the planted value removed",
   !grepl(secret, paste(c(decl$reasons, unlist(decl$questions)), collapse = " "), fixed = TRUE) &&
     any(grepl("[removed]", decl$reasons, fixed = TRUE)) && length(decl$questions) == 1)
ok("no postdoc request holds a contrast table",
   !grepl("DESIGN CONTRAST TABLE|\"se_ratio\"", sent))
postdoc_sent <- sent

# ---- citations ----------------------------------------------------------------------------------

propose <- function(reply, ctx = new_ctx(), search = TRUE) {
  s <- scripted_chat(c(
    if (search) list(say_tools(search_library = list(query = library_query))),
    list(say("Done."), say_reply(reply))))
  s$run(role_postdoc(ctx, s$make_chat))
}
refused <- function(x, pattern) inherits(x, "est_refusal") && grepl(pattern, x$message)

ok("a passage id that was never retrieved is rejected",
   refused(propose(proposal(passages = c(library_ref(passage_ids[1]), "lib-aaaaaaaa"))), "no search returned"))
ok("a real passage id that no search returned in this session is rejected",
   refused(propose(proposal(), search = FALSE), "no search returned"))
ok("a report chunk that does not exist is rejected",
   refused(propose(proposal(report_chunks = "apistrat.md#c999")), "does not exist"))
ok("so is one cited only as evidence",
   refused(propose(proposal(evidence = list(n_cases = list("apistrat.md#c999")))), "does not exist"))
ok("a proposal that cites nothing is rejected",
   refused(propose(proposal(passages = character(), report_chunks = character(),
                            evidence = list())), "cites no library passage"))
ok("a reply that is not the declaration is no proposal", {
  s <- scripted_chat(list(say("Done."), say("not json")))
  x <- s$run(role_postdoc(new_ctx(), s$make_chat))
  refused(x, "no usable proposal") && !grepl("HTTP|call to the model", x$message)
})
ok("a rejected key is named as such, apart from an unusable reply", {
  s <- scripted_chat(list(say_status(401)))
  refused(s$run(role_postdoc(new_ctx(), s$make_chat)), "The key was rejected \\(HTTP 401\\)")
})
ok("so is a call that fails when the typed reply is asked for", {
  s <- scripted_chat(list(say("Done."), say_status(400)))
  refused(s$run(role_postdoc(new_ctx(), s$make_chat)), "call to the model failed \\(HTTP 400\\)")
})

# ---- the limit on tool calls --------------------------------------------------------------------

over <- 2L
many <- stats::setNames(rep(list(list(query = "strata")), ROLE_MAX_TOOL_CALLS + over),
                        rep("search_report", ROLE_MAX_TOOL_CALLS + over))
s <- scripted_chat(list(do.call(say_tools, many), say("Done."), say_reply(proposal(passages = character()))))
invisible(s$run(role_postdoc(new_ctx(), s$make_chat)))
results_back <- keep(s$bodies[[2]]$messages, function(m) identical(m$role, "tool"))
limited <- map_lgl(results_back, function(m) {
  grepl("limit on tool calls is reached", paste(unlist(m$content), collapse = " "))
})
ok("calls beyond the limit, and only those, are refused",
   length(results_back) == ROLE_MAX_TOOL_CALLS + over &&
     identical(which(limited), ROLE_MAX_TOOL_CALLS + seq_len(over)))

# ---- counts and 'user' evidence -----------------------------------------------------------------

forged <- proposal(
  documented = list(n_cases = "200", n_strata = "5", n_clusters = "757"),
  evidence = list(n_cases = list(sample_id), n_strata = list("user"), n_clusters = list(sample_id),
                  all_taken = list("user"), weight_only_reason = list("user"),
                  count_difference_reason = list("user")),
  answers = list(all_taken = "yes", no_design_documented = "not_known",
                 weight_only_reason = "Only a weight.",
                 count_difference_reason = "The file was trimmed."))
checked <- propose(forged)
ok("an invented documented count is set to NA",
   is.na(checked$documented$n_clusters) && "n_clusters" %in% checked$dropped &&
     checked$documented$n_cases == 200)
ok("evidence 'user' from the postdoc is stripped",
   !"user" %in% unlist(checked$evidence) && is.na(checked$documented$n_strata) &&
     checked$answers$all_taken == "not_known" && is.null(checked$answers$weight_only_reason))
ok("the postdoc cannot set count_difference_reason",
   is.null(checked$answers$count_difference_reason) && "count_difference_reason" %in% checked$dropped)

answered <- new_ctx()
answered$answers <- list(count_difference_reason = "Some schools closed.", all_taken = "Yes",
                         n_clusters = "200")
by_user <- propose(forged, answered)
ok("the user's own answers are applied with evidence 'user'",
   by_user$answers$count_difference_reason == "Some schools closed." &&
     by_user$answers$all_taken == "yes" && by_user$documented$n_clusters == 200 &&
     all(map_chr(by_user$evidence[c("count_difference_reason", "all_taken", "n_clusters")], 1) == "user"))

# ---- issues sent back to the postdoc ------------------------------------------------------------

revising <- new_ctx()
revising$issues <- tibble::tibble(field = "strata", problem = paste("Type is missing", secret),
                                  consequence = "variance", se = 99.123)
s <- scripted_chat(list(say_tools(search_library = list(query = library_query)), say("Done."),
                        say_reply(proposal())))
invisible(s$run(role_postdoc(revising, s$make_chat)))
ok("a revision request holds the field, problem and consequence only",
   grepl("Type is missing [removed]", s$text(1), fixed = TRUE) && !grepl("99.123", s$text(), fixed = TRUE))
postdoc_sent <- paste(postdoc_sent, s$text())

# ---- the faculty: verdicts ----------------------------------------------------------------------

verdict <- function(decision = "approve", weight_only = "not_applicable", issues = list(),
                    cited = list(sample_id)) {
  list(decision = decision, bias = paste("The weight is the documented one, not", secret),
       variance = "Strata and fpc are declared.", weight_only = weight_only, issues = issues,
       cited = cited)
}
issue <- list(list(field = "fpc", problem = "Check the sizes.", consequence = "variance"))

reviewed <- new_ctx()
reviewed$decl <- decl
reviewed$retrieved <- ctx$retrieved
reviewed$passages <- ctx$passages
review <- function(reply, stage = "design", ctx = reviewed, format = "openai", first = list()) {
  s <- scripted_chat(c(first, list(say("I have checked."), reply)), format = format)
  list(verdict = s$run(role_faculty(ctx, stage, s$make_chat)), s = s)
}

approve <- review(say_reply(verdict()), first = list(
  say_tools(btw_tool_skill = skill_call("review-bias-variance"),
            search_report = list(query = "sample strata"),
            search_library = list(query = library_query)),
  say_tools(btw_tool_skill = skill_call("choose-variance-estimator"))))
v <- approve$verdict
ok("an approve verdict parses", v$decision == "approve" && v$weight_only == "not_applicable" &&
     nrow(v$issues) == 0 && identical(v$cited, sample_id) && approve$s$left() == 0)
ok("R stamps stage, model, time and ids",
   v$stage == "design" && v$reviewer == profile_model(role = "faculty")$id && nzchar(v$at) &&
     v$design_id == decl$design_id && v$data_id == data_id(apistrat) &&
     is.na(v$request_hash) && is.na(v$match_id))
ok("the model's free text is cleaned", !grepl(secret, v$bias, fixed = TRUE))
revise <- review(say_reply(verdict("revise", issues = issue)))$verdict
ok("a revise verdict parses with its issues",
   revise$decision == "revise" && identical(revise$issues$field, "fpc") &&
     identical(revise$issues$consequence, "variance"))
asks <- review(say_reply(verdict("ask_user", weight_only = "not_accepted", issues = issue,
                                 cited = list("made/up#p1"))))$verdict
ok("an ask_user verdict parses; an unknown cited id is set aside",
   asks$decision == "ask_user" && asks$weight_only == "not_accepted" &&
     !length(asks$cited) && asks$cited_unverified == 1)

broken <- list(
  "text that is not JSON" = say("Approved."),
  "a decision outside the list" = say_reply(verdict("approved")),
  "a missing field" = say_reply(verdict()[-3]),
  "no issues entry" = say_reply(verdict()[c("decision", "bias", "variance", "weight_only", "cited")]),
  "a malformed issue" = say_reply(verdict("revise", issues = list(list(field = "fpc")))),
  "a bad weight_only" = say_reply(verdict(weight_only = "yes")))
iwalk(broken, function(reply, what) {
  b <- review(reply)$verdict
  ok(paste("no verdict:", what), b$decision == "no_verdict" && b$stage == "design" &&
       b$design_id == decl$design_id)
})
s <- scripted_chat(list(say_status(401)))
failed <- s$run(role_faculty(reviewed, "design", s$make_chat))
ok("a failed call is no verdict, and the note says why",
   failed$decision == "no_verdict" && grepl("The key was rejected (HTTP 401).", failed$note, fixed = TRUE))
ok("so is a review with no declaration", {
  s <- scripted_chat(list(say("x"), say_reply(verdict())))
  s$run(role_faculty(new_ctx(), "design", s$make_chat))$decision == "no_verdict"
})

# The default format of APP_LLM, scripted too.
anth <- review(say_reply(verdict()), format = "anthropic", first = list(
  say_tools(search_report = list(query = "sample strata"))))
ok("the Anthropic format gives the same verdict",
   anth$verdict$decision == "approve" && anth$s$left() == 0 &&
     all(anth$s$urls == paste0(SCRIPTED_URL, "/messages")) &&
     !is.null(anth$s$bodies[[3]]$output_config) && setequal(anth$s$tools(1), FACULTY_TOOLS))

design_sent <- approve$s$text()
ok("the faculty tool list is exactly the expected names",
   setequal(approve$s$tools(1), FACULTY_TOOLS) && length(approve$s$tools(1)) == 3 &&
     setequal(names(approve$s$chats[[1]]$get_tools()), FACULTY_TOOLS))
ok("the faculty loads its skill and no other",
   grepl("# Review: bias and variance", design_sent, fixed = TRUE) &&
     grepl("That skill is not one of yours", design_sent, fixed = TRUE) &&
     !grepl("# Choose the variance estimator", design_sent, fixed = TRUE))
ok("the design request holds the requests, declaration, findings and report",
   all(map_lgl(c("REQUESTS", "DECLARATION", "FINDINGS OF THE CHECKS", "The counts were not compared: clusters",
                 "TECHNICAL REPORT", "Schools were sampled by type"), grepl, x = design_sent, fixed = TRUE)))
ok("the design request holds no contrast table and no estimates",
   !grepl("DESIGN CONTRAST TABLE|\"se_ratio\"|\"moe\"", design_sent))
ok("nor the postdoc's conversation or questions",
   !grepl("I have what I need|Is this right", design_sent))

# ---- the results review -------------------------------------------------------------------------

results <- new_ctx()
results$decl <- decl
results$estimates <- apply_report_rules(bind_rows(map(requests, function(r) {
  estimate_request(apistrat, decl, r)
})))
mean_printed <- sprintf("%.2f", results$estimates$estimate[1])
results$figures <- tibble::tibble(
  figure_id = "f1", request = list(list(id = "f1", variable = "api00", stat = "mean")),
  published_estimate = mean_printed, published_se = "", unit = "value",
  source = paste("Table of", secret), page = "1")
results$figures_choice <- "figures"
results$match <- match_figures(apistrat, decl, results$figures, "figures")
res <- review(say_reply(verdict()), stage = "results", ctx = results)
r <- res$verdict
ok("a results verdict is bound to requests and figures",
   r$decision == "approve" && r$stage == "results" && r$request_hash == request_hash(requests) &&
     r$match_id == attr(results$match, "match_id"))
results_sent <- res$s$text()
ok("the results request holds the exact contrast sentence above the table",
   grepl(paste0(CONTRAST_WARNING, "\nDESIGN CONTRAST TABLE"), results_sent, fixed = TRUE) &&
     grepl("\"se_ratio\"", results_sent, fixed = TRUE))
ok("and the estimates and the Match result",
   grepl("\"moe\"", results_sent, fixed = TRUE) && grepl("status: matched_estimates_only", results_sent, fixed = TRUE) &&
     grepl("\"estimate_result\": \"reproduced\"", results_sent, fixed = TRUE))
ok("but none of our own values from the Match", !grepl("\"our_estimate\"|\"our_se\"", results_sent))
ok("results with no estimates give no verdict", {
  bare <- new_ctx()
  bare$decl <- decl
  review(say_reply(verdict()), stage = "results", ctx = bare)$verdict$decision == "no_verdict"
})

# Estimates and a Match that are not those of the stamp: no verdict, and the model is not asked.
stale <- function(what, change) {
  x <- list2env(as.list(results), envir = new.env(parent = emptyenv()))
  change(x)
  out <- review(say_reply(verdict()), stage = "results", ctx = x)
  ok(paste("no verdict and no call:", what),
     out$verdict$decision == "no_verdict" && out$s$used == 0 &&
       grepl("do not belong", out$verdict$note, fixed = TRUE))
}
weight_only <- decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
                        answers = list(weight_only_reason = "No design was used."),
                        evidence = list(weight_only_reason = "user"))
other_estimates <- apply_report_rules(bind_rows(map(requests, function(r) {
  estimate_request(apistrat, weight_only, r)
})))
stale("estimates from another design", function(x) x$estimates <- other_estimates)
stale("estimates from other data", function(x) x$estimates$data_id <- "f-0000000000")
stale("a request with no estimate", function(x) {
  x$estimates <- x$estimates[x$estimates$request_id == "r1", ]
})
stale("an estimate with no request", function(x) x$requests <- x$requests[1])
stale("a Match of other figures", function(x) x$figures$published_estimate <- "1.00")
stale("a Match under another design", function(x) {
  x$match <- match_figures(apistrat, weight_only, x$figures, "figures")
})
stale("no Match", function(x) x$match <- NULL)

# ---- a held small group -------------------------------------------------------------------------

small <- list(id = "r3", variable = "api00", stat = "mean", event = NULL,
              domain = list(list(var = "stype", op = "==", value = "H"),
                            list(var = "api00", op = "<", value = 560)),
              by = character(), label = "Low scoring high schools")
n_small <- sum(apistrat$stype == "H" & apistrat$api00 < 560)
held_ctx <- list2env(as.list(results), envir = new.env(parent = emptyenv()))
held_ctx$requests <- c(requests, list(small))
held_ctx$estimates <- apply_report_rules(bind_rows(map(held_ctx$requests, function(r) {
  estimate_request(apistrat, decl, r)
})))
ok("the small domain is held, and design_contrast() keeps its df",
   n_small >= 10 && n_small < 30 &&
     held_ctx$estimates$status[held_ctx$estimates$request_id == "r3"] == "held" &&
     any(!is.na(design_contrast(apistrat, decl, small)$df)))
held <- review(say_reply(verdict()), stage = "results", ctx = held_ctx)
task_sent <- held$s$bodies[[1]]$messages[[2]]$content
task_sent <- paste(unlist(task_sent), collapse = "\n")
block <- sub("(?s).*\nrequest r3\n(\\[.*?\n\\]).*", "\\1", task_sent, perl = TRUE)
rows <- jsonlite::fromJSON(block)
ok("no contrast row of the held group has a number, df included",
   held$verdict$decision == "approve" && nrow(rows) > 1 &&
     all(map_lgl(rows[c("estimate", "se", "df", "se_ratio")], function(x) all(is.na(x)))))
estimate_block <- sub("(?s).*\nESTIMATES\n(\\[.*?\n\\]).*", "\\1", task_sent, perl = TRUE)
r3 <- jsonlite::fromJSON(estimate_block)
r3 <- r3[r3$request_id == "r3", ]
ok("nor do the estimates give its n",
   nrow(r3) == 1 && is.na(r3$n) && is.na(r3$df) && is.na(r3$n_eff) && is.na(r3$estimate))
ok("and its size is nowhere in the request as a case count or df",
   !grepl(sprintf("\"(n|df)\": \"?(%d|%d|%d)\\b", n_small, n_small - 1, n_small - 3), task_sent))

# ---- the Match table ----------------------------------------------------------------------------

worded <- list2env(as.list(results), envir = new.env(parent = emptyenv()))
worded$figures <- tibble::tibble(
  figure_id = c("f1", "f2"),
  request = list(list(id = "f1", variable = "sch.wide", stat = "proportion",
                      event = list(op = "==", value = "Yes"),
                      domain = list(list(var = "stype", op = "==", value = "M"))),
                 list(id = "f2", variable = "api00", stat = "mean")),
  published_estimate = c("68.0", paste("see", secret)), published_se = c(paste("about", secret), ""),
  unit = c("percent", "value"), source = "A table", page = "1")
worded$match <- match_figures(apistrat, decl, worded$figures, "figures")
shown <- paste(role_match(worded), collapse = "\n")
ok("free text typed as a published figure is not sent",
   !grepl(secret, shown, fixed = TRUE) && !grepl("about|see ", shown) &&
     grepl("\"published_estimate\": \"68.0\"", shown, fixed = TRUE) &&
     grepl("\"published_se\": \"(not a number)\"", shown, fixed = TRUE))
ok("each figure carries its event and group",
   grepl("\"event\"", shown, fixed = TRUE) && grepl("\"value\": \"Yes\"", shown, fixed = TRUE) &&
     grepl("\"value\": \"M\"", shown, fixed = TRUE))

# ---- who cleared a STOP -------------------------------------------------------------------------

cleared_ctx <- new_ctx()
cleared_ctx$decl <- weight_only
ok("a STOP cleared by the user says so",
   any(grepl("CLEARED A1.*Cleared on the user's answer", role_findings(cleared_ctx))))
cleared_ctx$decl <- decl_new(sampling = "probability", weight = "pw",
                             weight_sums_to = "population",
                             answers = list(weight_only_reason = "No design was used."),
                             evidence = list(weight_only_reason = sample_id))
ok("one cleared by the postdoc's citation names the chunk and says R did not check it",
   any(grepl(paste0("CLEARED A1.*citation of report chunk ", sample_id,
                    "; the tool has not checked that the chunk supports it"), role_findings(cleared_ctx))))

# ---- a long report ------------------------------------------------------------------------------

filler <- chunks[rep(1, 3), ]
filler$chunk_id <- paste0("long.md#c", 1:3)
filler$heading <- c("Weights", "Selection of school districts", "Response")
filler$text <- paste(c("alpha", "bravo", "charlie"), strrep("word ", 4000))
long_ctx <- new_ctx(chunks_ = bind_rows(chunks, filler))
long_ctx$decl <- decl
document <- paste(role_document(long_ctx), collapse = "\n")
ok("a long report lists every chunk and gives the text of the cited ones only",
   sum(nchar(long_ctx$chunks$text)) > ROLE_MAX_REPORT_CHARS &&
     all(map_lgl(long_ctx$chunks$chunk_id, grepl, x = document, fixed = TRUE)) &&
     grepl("long.md#c2 | Selection of school districts", document, fixed = TRUE) &&
     !grepl("bravo", document, fixed = TRUE) && grepl("200 schools", document, fixed = TRUE))

# ---- the gate and the report text ---------------------------------------------------------------

everything <- paste(postdoc_sent, design_sent, results_sent, anth$s$text())
ok("no request holds a planted long respondent value",
   !grepl("ZQXRESPONDENT", everything, fixed = TRUE))
ok("nor the planted school code", !grepl(school_code, everything, fixed = TRUE))
ok("the removal is visible where it happened", grepl("Mean score, not [removed]", everything, fixed = TRUE))

note <- doc_read("tests/fixtures/nhanes/design_note.md")
noted <- new_ctx(chunks_ = note)
noted$decl <- decl
s <- scripted_chat(list(say_tools(search_report = list(query = "primary sampling units strata")),
                        say("Read."), say_reply(verdict(cited = list()))))
invisible(s$run(role_faculty(noted, "design", s$make_chat)))
sentence <- "with 2 PSU in each stratum."
ok("the '2 per stratum' sentence of the NHANES note arrives unchanged, in the task and in the search result",
   grepl(sentence, s$text(1), fixed = TRUE) &&
     grepl(sentence, s$bodies[[2]]$messages[[length(s$bodies[[2]]$messages)]]$content, fixed = TRUE))

# ---- the reader of the goal ----------------------------------------------------------------------

goal_data <- data.frame(
  who = sprintf("ZQXWHO%03d", 1:40), note = rep(c("ZQXNOTE one", "ZQXNOTE two"), 20),
  strata = factor(rep(c("ZQXNORTH", "ZQXSOUTH"), 20)), age = rep(20:39, 2))
goal_data$liked <- haven::labelled(rep(c(1, 2), 20), c("Yes" = 1, "No" = 2))
reply <- list(columns = list("liked", "nowhere", "who"), stat = "", event = "", by = "nowhere", domain = list(),
              reasons = list("It asks what they liked.", "No such column.", "An identifier."), question = "")
s <- scripted_chat(list(say_tools(list_columns = list(),
                                  read_categories = list(columns = list("liked", "who", "note", "strata", "age"))),
                        say("Read."), say_reply(reply)))
goal <- s$run(role_goal(goal_data, "What did people like?", s$make_chat))
ok("the reader has two tools and no other", identical(s$tools(1), c("list_columns", "read_categories")))
ok("an unknown column and an identifier are dropped, with their reasons",
   identical(goal$columns, "liked") && identical(goal$reasons, "It asks what they liked.") && is.null(goal$by))
ok("read_categories gives codebook labels only", grepl("liked: Yes | No", s$text(2), fixed = TRUE) &&
     grepl("who: an identifier, not read", s$text(2), fixed = TRUE) &&
     grepl("strata: a design column, not read", s$text(2), fixed = TRUE) &&
     grepl("note: no category labels", s$text(2), fixed = TRUE))
ok("no value of the data reaches the reader", !grepl("ZQX", s$text()))
ok("a reply that cannot be used is none",
   is.null(role_goal_read(list(columns = list("nowhere"), question = ""), list(data = goal_data))))
ok("a reply that names no column and asks nothing says so",
   identical(role_goal_read(list(columns = list(), question = ""), list(data = goal_data)),
             list(columns = character(), none = TRUE)))
score_data <- tibble(score = 401:440, kind = rep(c("a", "b"), 20), code = sprintf("ZQX%02d", 1:40))
read <- role_goal_read(list(columns = list("score", "kind", "code"), by = "kind", question = ""),
                       list(data = score_data))
ok("a whole number with many values is kept, a text identifier is not",
   identical(read$columns, c("score", "kind")))
ok("a breakdown by a chosen column is dropped", is.null(read$by))

# ---- the live constructor, never called ---------------------------------------------------------

forbid <- function(req) stop("a request was sent")
httr2::with_mocked_responses(forbid, {
  walk(c("anthropic", "openai"), function(format) {
    # A temporary profile of this format, on an address of its own.
    url <- paste0("https://", format, ".example.test/v1")
    MODEL_PROFILES[[paste0("test_", format)]] <<- utils::modifyList(MODEL_PROFILES$home,
                                                                  list(format = format, base_url = url))
    make <- make_chat_live("fake-key", paste0("test_", format))
    walk(EST_ROLES, function(role) {
      chat <- make(role, role_system(role))
      ok(paste("make_chat_live builds the", role, "for format", format),
         inherits(chat, "Chat") && chat$get_model() == MODEL_PROFILES$home[[role]]$id &&
           chat$get_provider()@base_url == url &&
           grepl("Anthropic", class(chat$get_provider())[1]) == (format == "anthropic") &&
           !length(chat$get_turns()))
    })
    ok(paste("a new chat each time,", format),
       !identical(make("postdoc", "a"), make("postdoc", "a")))
  })
})
ok("the models are the home profile's",
   identical(map_chr(set_names(EST_ROLES), function(role) profile_model("home", role)$id),
             c(postdoc = "claude-haiku-5-5", faculty = "claude-sonnet-5-6")))
ok_error("no key is refused", make_chat_live(""), "No key")

cat("All checks passed.\n")

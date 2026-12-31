# The app end to end, with scripted replies only: no model and no network.
# Run from inside SurvAI/: Rscript --no-init-file tests/smoke.R
# 1. The contract test (all 17 rules) and tests/test_app_fields.R. Under tests/run_all.R, which runs
#    test_app_fields.R itself (and with it the contract), this part is left to that file.
# 2. The live run, driven with shiny::testServer(): the chat module's Approve, the tool's page
#    and a scripted postdoc and faculty. The clock is testServer's (session$elapse), so each turn
#    of the event loop is one call.
# NOT covered here: what a browser draws, real models, streaming.
stopifnot("Run from inside SurvAI/" = file.exists("app.R") && file.exists("tests/smoke.R"))
local({
  side <- "C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix"
  if (dir.exists(side)) .libPaths(c(side, .libPaths()))
})
Sys.unsetenv(c("ANTHROPIC_API_KEY", "SURVAI_PROFILE"))

# ---- 1. the contract and the fields ------------------------------------------------------------

if (nzchar(Sys.getenv("SURVAI_RUN_ALL"))) {
  cat("ok  the contract and test_app_fields.R are run by tests/run_all.R\n")
} else {
  fields_status <- system2(file.path(R.home("bin"), "Rscript"),
                           c("--no-init-file", "tests/test_app_fields.R"))
  if (!identical(fields_status, 0L)) stop("FAILED: tests/test_app_fields.R", call. = FALSE)
  source("tests/contract.R")
  contract <- contract_run(".")
  if (nrow(contract) != 17L || !all(contract$ok)) stop("FAILED: the contract", call. = FALSE)
  cat("ok  test_app_fields.R passed and all 17 contract rules pass\n")
}

source("tests/load.R")
source("tests/scripted_chat.R")

invisible(list2env(list(RETRIEVAL_MODE = "keyword", RERANK = FALSE),
         envir = globalenv()))
options(btw.skills.paths = normalizePath("www/skills", winslash = "/"))
# new_state() as app.R defines it.
purrr::walk(purrr::keep(as.list(parse("app.R")), function(e) {
  is.call(e) && identical(e[[1]], as.name("<-")) && identical(deparse(e[[2]]), "new_state")
}), eval, envir = globalenv())

ok("app code never turns the reviewer off",
   !any(grepl("reviewer\\s*=\\s*FALSE", unlist(lapply(c("app.R", "R/tool_run.R",
                                                        "R/tool_estimator.R"), readLines)))))

# ---- 2. helpers --------------------------------------------------------------------------------

server_with <- function(live_chat) {
  force(live_chat)
  function(input, output, session) {
    state <- new_state()
    mod_chat_server("chat", state, APP_FIELDS, tool_facts, stages = APP_STAGE_NAMES,
                    approved = est_approved, summary_extra = est_summary, own = est_own)
    mod_tool_server("tool", state, live_chat)
  }
}

propose <- function(state, values) {
  problems <- unlist(purrr::imap(values, function(value, id) {
    field_set(state, APP_FIELDS, id, value, by = "analyst")
  }))
  if (length(problems)) stop("A value was refused: ", paste(problems, collapse = " "))
}
press <- function(session) {
  session$flushReact()
  session$setInputs(`chat-approve` = stats::runif(1))
  session$flushReact()
}
turn <- function(session, n = 1) {
  purrr::walk(seq_len(n), function(i) session$elapse(PANEL_STEP_MS + 50))
}
click <- function(session, id) {
  do.call(session$setInputs, stats::setNames(list(stats::runif(1)), paste0("tool-", id)))
  session$flushReact()
}
live_of <- function(session) session$userData$estimator_run
page <- function(output, id) paste(as.character(output[[paste0("tool-", id)]]$html), collapse = " ")
holds <- function(state, stage) approval_holds(state, APP_FIELDS, stage)
# The file of a permitted download, else NULL.
download <- function(output) tryCatch(output$`tool-report`, error = function(e) NULL)
refused <- function(output) {
  is.null(download(output)) &&
    grepl("cannot be downloaded", page(output, "download"), fixed = TRUE)
}
trace_steps <- function(session) live_of(session)$ctx$trace$step

request_values <- function(variable = "api00") {
  list(data = "api example (apiclus1)", report = "api example description",
       description = "A cluster sample of California schools.", variable = variable, stat = "mean")
}
# The request filled in, with nothing approved: the postdoc can start from it.
fill_request <- function(state, session, variable = "api00") {
  propose(state, request_values(variable))
  session$flushReact()
}
vignette <- list(estimate = "644.17", se = "23.542", unit = "value",
                 source = "survey package vignette", page = "2", variance_method = "taylor",
                 fpc_used = "yes", weight = "pw")
approve_figures <- function(state, session, figure = vignette) {
  propose(state, list(figures_choice = "I have published figures", figure_1 = figure))
  press(session)
}
hand_design <- list(weight = "pw", strata = "none", cluster = "dnum", nest = "no", fpc = "fpc",
                    counts = list(n_cases = "183", n_clusters = "15"),
                    sample_type = "probability", all_taken = "yes")

# --- what the scripted models say

chunk <- "api-example#c001"
proposal <- function(change = list()) {
  given <- list(
    sampling = "probability", weight = "pw", weight_sums_to = "population", strata = list(),
    cluster = list("dnum"), nest = FALSE, fpc = list("fpc"), replicate_weights = FALSE,
    variance_method = "taylor_fpc",
    documented = list(n_cases = "183", n_strata = "", n_clusters = "15"),
    answers = list(all_taken = "yes", no_design_documented = "not_known", weight_only_reason = ""),
    evidence = list(n_cases = list(chunk), n_strata = list(), n_clusters = list(chunk),
                    all_taken = list(chunk), no_design_documented = list(),
                    weight_only_reason = list()),
    passages = list(), report_chunks = list(chunk),
    reasons = list("Districts were drawn and every school in them was taken."), questions = list())
  given[names(change)] <- change
  given
}
postdoc <- function(p = proposal()) list(say("I have what I need."), say_reply(p))
verdict <- function(decision = "approve") {
  list(say("Checked."),
       say_reply(list(decision = decision, bias = "The design follows the report.",
                      variance = "The margin of error is honest for this design.",
                      weight_only = "not_applicable", issues = list(), cited = list())))
}
interpretation <- list(say("See the table."))
script <- function(...) scripted_chat(c(...))

# ---- 3. the whole path: propose, Approve, figures, report --------------------------------------

s <- script(postdoc(), verdict(), interpretation, verdict(),          # the full run
            interpretation, verdict(),                               # the request changed
            verdict(), interpretation, verdict())                    # the design edited
first_live <- NULL
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  ok("before the request is filled there is no run",
     !grepl("Propose the design", page(output, "run"), fixed = TRUE))
  fill_request(state, session)
  live <- live_of(session)
  first_live <<- live
  ok("filling the request starts nothing by itself",
     is.null(live$ctx) && s$used == 0 &&
       grepl("Propose the design", page(output, "run"), fixed = TRUE))
  click(session, "propose")
  ok("the page names the step before it is run",
     s$used == 0 && grepl("The postdoc is proposing the design", page(output, "run"), fixed = TRUE) &&
       grepl("finishes first", page(output, "run"), fixed = TRUE))
  turn(session)
  ok("one turn runs one step", identical(trace_steps(session), "propose"))
  turn(session)
  ok("and the next turn the next", identical(trace_steps(session), c("propose", "check")))
  turn(session, 5)
  ok("both roles ran and the design waits for the analyst",
     identical(s$roles, c("postdoc", "faculty")) && live$ctx$status == "await_approval")
  ok("the proposal is in the design fields, shown but not applied",
     identical(field_slot(state, "weight")$status, "proposed") &&
       identical(field_slot(state, "weight")$value, "pw") &&
       is.null(field_value(state, "weight")) &&
       identical(field_slot(state, "cluster")$status, "proposed") &&
       identical(field_slot(state, "counts")$value, list(n_cases = "183", n_clusters = "15")) &&
       identical(field_slot(state, "all_taken")$value, "yes") && is.null(live$unfilled))
  ok("the run is not approved by the model", is.null(live$ctx$approval) && !holds(state, "plan"))
  ok("the page shows the verdict on bias and on variance and the explanation",
     grepl("On bias", page(output, "run")) && grepl("On variance", page(output, "run")) &&
       grepl("every school in them was taken", page(output, "run")))
  turn(session, 3)
  ok("nothing is estimated before the Approve",
     is.null(live$ctx$estimates) && s$used == 4 && refused(output))
  approve_figures(state, session)
  ok("the one Approve applies it, and only then the run is approved",
     holds(state, "plan") && identical(field_value(state, "weight"), "pw") &&
       identical(live$ctx$approval$design_id, live$ctx$decl$design_id) && !isTRUE(live$changed))
  turn(session, 8)
  ok("match, estimates, text and results review end in done",
     live$ctx$status == "done" && s$used == 7 &&
       identical(utils::tail(s$roles, 2), c("postdoc", "faculty")))
  calc <- calc_new(live$ctx$data, live$ctx$decl, live$ctx$requests)
  direct <- calc_run(calc, "r1")
  ok("the estimate equals calc_run()",
     isTRUE(all.equal(state$run$estimates$estimate, direct$estimate)) &&
       isTRUE(all.equal(state$run$estimates$se, direct$se)))
  result <- page(output, "result")
  ok("the result is on the page as reviewed, margin of error first, with the Match sentence",
     grepl("Reviewed", result, fixed = TRUE) && !grepl("Not reviewed", result, fixed = TRUE) &&
       local({
         table <- substring(result, regexpr("estimator-label", result))
         regexpr(">Margin of error<", table) < regexpr(">Estimate<", table)
       }) &&
       grepl("reproduces 1 published figure", state$run$sentence) && grepl(state$run$sentence, result, fixed = TRUE))
  file <- download(output)
  ok("the report download is permitted and written",
     !is.null(file) && file.exists(file) &&
       !grepl("NOT REVIEWED", paste(readLines(file, warn = FALSE), collapse = " "), fixed = TRUE) &&
       grepl("Download report", page(output, "download"), fixed = TRUE) &&
       !grepl("cannot be downloaded", page(output, "download"), fixed = TRUE))

  # A changed request: the results review is void, the design review is not.
  design_id_before <- live$ctx$decl$design_id
  propose(state, list(by = "stype"))
  press(session)
  ok("a changed request keeps the design verdict and the approval",
     run_design_passed(live$ctx) && run_approved(live$ctx) &&
       live$ctx$decl$design_id == design_id_before)
  ok("it voids the estimates and the results review, and the download",
     is.null(live$ctx$estimates) && !run_results_passed(live$ctx) && refused(output))
  turn(session, 8)
  ok("only the results are reviewed again, and the report is permitted again",
     live$ctx$status == "done" && s$used == 10 && NROW(state$run$estimates) == 3L &&
       sum(purrr::map_chr(live$ctx$verdicts, "stage") == "design") == 1L &&
       !is.null(download(output)))

  # A design edited by the analyst needs a new review.
  propose(state, list(counts = list(n_cases = "183")))
  session$flushReact()
  ok("a value waiting for Approve leaves the approved design in use",
     holds(state, "plan"))
  press(session)
  ok("an edited design has a new id and no verdict yet",
     live$ctx$decl$design_id != design_id_before && !run_design_passed(live$ctx) &&
       !run_approved(live$ctx) && refused(output))
  ok("the page says the design is reviewed again",
     grepl("design is reviewed again", page(output, "run"), fixed = TRUE))
  ok("what was left as proposed keeps its evidence, what was changed is the analyst's",
     identical(live$ctx$decl$evidence$all_taken, chunk) &&
       identical(live$ctx$decl$evidence$n_cases, chunk) &&
       is.null(live$ctx$decl$evidence$n_clusters))
  turn(session, 12)
  ok("after its review and the other steps the report is permitted again",
     live$ctx$status == "done" && s$left() == 0 && run_design_passed(live$ctx) &&
       !is.null(download(output)))
}))
ok("the steps end with the session", isTRUE(first_live$closed))

# ---- 4. refusals -------------------------------------------------------------------------------

s <- script(postdoc(), verdict(), interpretation, list(say("Checked."), say("not a verdict")),
            verdict())
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  click(session, "propose")
  turn(session, 6)
  approve_figures(state, session)
  turn(session, 8)
  ok("with no results verdict the download is refused",
     s$left() == 2 && live_of(session)$ctx$status == "needs_user" &&
       !is.null(state$run$estimates) && !isTRUE(state$run$reviewed) && refused(output))
  ok("and the page offers to try the call again",
     grepl("Try again", page(output, "run"), fixed = TRUE))
  click(session, "resume")
  turn(session, 4)
  ok("trying again asks the reviewer once more, and then the report is permitted",
     s$left() == 0 && live_of(session)$ctx$status == "done" && !is.null(download(output)))
}))

# A question from the postdoc: asked on the page, answered through ctx$answer().
asking <- proposal(list(questions = list(list(
  id = "clusters", explain = "The report does not say how schools were drawn.",
  ask = "Were whole districts drawn first?"))))
s <- script(postdoc(asking), postdoc(), verdict())
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  click(session, "propose")
  turn(session, 4)
  live <- live_of(session)
  ok("the postdoc's one question is shown with its explanation",
     grepl("Were whole districts drawn first?", page(output, "run"), fixed = TRUE) &&
       grepl("how schools were drawn", page(output, "run")) && s$used == 2 &&
       identical(field_slot(state, "weight")$status, "empty"))
  session$setInputs(`tool-answer_text` = "Yes, districts were drawn first.")
  click(session, "answer")
  turn(session, 5)
  ok("the answer goes to the run and the proposal follows",
     identical(live$ctx$answers$clusters, "Yes, districts were drawn first.") && s$left() == 0 &&
       live$ctx$status == "await_approval" &&
       identical(field_slot(state, "weight")$status, "proposed"))
}))

# Withdrawing a figure that failed: one Approve, and the design and its review stand.
s <- script(postdoc(), verdict(), interpretation, verdict())
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  click(session, "propose")
  turn(session, 6)
  wrong <- utils::modifyList(vignette, list(se = "9.000"))
  approve_figures(state, session, wrong)
  turn(session, 6)
  live <- live_of(session)
  id <- live$ctx$decl$design_id
  ok("a failed figure withholds the estimates", is.null(state$run$estimates) && s$used == 4)
  approve_figures(state, session, c(wrong, list(withdrawn = "yes", reason = "I cannot explain it")))
  turn(session, 8)
  ok("withdrawn and approved once: the same design, its review standing, and a report",
     identical(live$ctx$decl$design_id, id) && run_design_passed(live$ctx) && s$left() == 0 &&
       sum(purrr::map_chr(live$ctx$verdicts, "stage") == "design") == 1L && !is.null(download(output)))
}))

# ---- the goal said in the chat ------------------------------------------------------------------

data(api, package = "survey")
items <- apiclus1
codes <- c("Very" = 1, "Somewhat" = 2, "A little" = 3, "Not at all" = 4)
purrr::iwalk(c(item_a = 1L, item_b = 2L, item_c = 3L, item_d = 5L), function(step, name) {
  items[[name]] <<- haven::labelled(as.numeric((seq_len(nrow(items)) * step) %/% 3L %% 4L + 1L), codes)
})
say_to_chat <- function(session, text) {
  session$setInputs(`chat-chat_user_input` = text)
  session$flushReact()
}
use_items <- function(state, session) {
  state$files <- c(state$files, list(items = items))
  propose(state, list(data = "items"))
  session$flushReact()
}
said <- function(state) paste(purrr::map_chr(state$chat_log, function(m) paste(m$text, collapse = " ")),
                              collapse = "\n")
summaries <- function(state) {
  purrr::keep(purrr::map_chr(state$chat_log, function(m) paste(m$text, collapse = " ")), startsWith, SUMMARY_HEAD)
}
times <- function(text, words) length(strsplit(paste0(text, " "), words, fixed = TRUE)[[1]]) - 1L
reader <- function(columns) {
  list(say_tools(list_columns = list()), say("Read."),
       say_reply(list(columns = as.list(columns), stat = "", event = "", by = "", domain = list(),
                      reasons = as.list(paste("Asked for as", columns)), question = "")))
}
assumed <- proposal(list(
  fpc = list(), variance_method = "taylor_wr", report_chunks = list(),
  documented = list(n_cases = "", n_strata = "", n_clusters = ""),
  answers = list(all_taken = "not_known", no_design_documented = "not_known", weight_only_reason = ""),
  evidence = list(n_cases = list(), n_strata = list(), n_clusters = list(), all_taken = list(),
                  no_design_documented = list(), weight_only_reason = list()),
  reasons = list("The weight pw and the cluster dnum are assumed from the file, not documented.")))

# With no report the proposal must cite a library passage that its own search returned.
asked_of_library <- "variance estimation when the sample design is not documented"
cited <- library_ref(store_search(store_open(), asked_of_library, store_design_facts(NULL),
                                  k = ROLE_PASSAGES)$passage_id[1])
searching <- c(list(say_tools(search_library = list(query = asked_of_library))),
               postdoc(`[[<-`(assumed, "passages", list(cited))))
columns <- paste0("item_", c("a", "b", "c", "d"))
s <- script(reader(columns), searching, verdict(), interpretation, verdict())
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  use_items(state, session)
  say_to_chat(session, "How did people answer the four items?")
  ok("the reader picks the columns, and R sets the statistic and the event",
     identical(fld_columns(fld_now(state, "variable")), columns) &&
       identical(fld_now(state, "stat"), "by column type") && identical(fld_now(state, "event"), "every answer") &&
       identical(s$tools(1), c("list_columns", "read_categories")) && grepl("Columns chosen: item_a", said(state)))
  turn(session, 6)
  ok("the postdoc starts without a button, and the whole design is proposed",
     identical(field_slot(state, "weight")$status, "proposed") && identical(fld_now(state, "cluster"), "dnum") &&
       is.null(state$run$estimates))
  summary <- summaries(state)
  ok("one summary is shown", length(summary) == 1L)
  ok("it lists the four columns, the reason, the counts and that there is no report",
     all(purrr::map_lgl(c(paste0(columns, ": share of each answer"), "assumed from the file, not documented",
                          "Counted in the file, not documented: 183 cases", "No technical report",
                          "faculty reviewer approved"), grepl, x = summary, fixed = TRUE)))
  press(session)
  turn(session, 8)
  ok("one Approve gives sixteen estimates and a reviewed report",
     holds(state, "plan") && nrow(state$run$estimates) == 16L && isTRUE(state$run$reviewed) &&
       s$left() == 0 && !is.null(download(output)))
  ok("the report prints the reason the design was assumed",
     any(grepl("assumed from the file, not documented", readLines(download(output), warn = FALSE), fixed = TRUE)))
  ok("and the file's counts were never written as documented ones",
     all(is.na(unlist(live_of(session)$ctx$decl$documented))))
  propose(state, list(cluster = "none"))
  session$flushReact()
  ok("a cluster changed by hand takes the old reasons out of the summary",
     !any(grepl("Why this design", est_summary(state, "plan"), fixed = TRUE)))
}))

s <- script(postdoc(), verdict())
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  say_to_chat(session, "find the design variables")
  turn(session, 4)
  ok("asking to find the design starts the postdoc, never the interviewer",
     identical(s$roles, c("postdoc", "faculty")) && s$left() == 0 && is.null(state$chat_calls) &&
       identical(field_slot(state, "weight")$status, "proposed"))
}))

s <- script(postdoc(asking), postdoc(), verdict())
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  click(session, "propose")
  turn(session, 4)
  ok("the run's question is said in the chat once", times(said(state), "Were whole districts drawn first?") == 1L)
  say_to_chat(session, "Yes, districts were drawn first.")
  turn(session, 5)
  ok("an answer in the chat reaches the run, which goes on",
     identical(live_of(session)$ctx$answers$clusters, "Yes, districts were drawn first.") &&
       s$left() == 0 && live_of(session)$ctx$status == "await_approval" && is.null(state$chat_calls))
}))

s <- script(postdoc(proposal(list(strata = list("cname")))))
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  click(session, "propose")
  turn(session, 4)
  counties <- unique(as.character(apiclus1$cname))
  ok("a question from R's checks is said without a stratum code",
     grepl("The run stopped on a question", said(state), fixed = TRUE) &&
       grepl("S3", paste(live_of(session)$ctx$checks$check, collapse = " "), fixed = TRUE) &&
       !any(purrr::map_lgl(counties, grepl, x = said(state), fixed = TRUE)))
}))

s <- script(list(say_status(400)))
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  use_items(state, session)
  say_to_chat(session, "How did people answer the four items?")
  ok("a reader that fails leaves the message to the interviewer",
     is.null(fld_now(state, "variable")) && grepl("needs a key", said(state), fixed = TRUE))
}))

shiny::testServer(server_with(function() NULL), {
  session$flushReact()
  use_items(state, session)
  say_to_chat(session, "How did people answer the four items?")
  ok("with no key the hand route is named and nothing is filled",
     is.null(fld_now(state, "variable")) && grepl("Fill in by hand", said(state), fixed = TRUE))
})

# ---- 5. Stop -----------------------------------------------------------------------------------

s <- script(postdoc(), verdict())
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  click(session, "propose")
  turn(session)
  click(session, "stop")
  turn(session, 8)
  live <- live_of(session)
  ok("Stop after the first step leaves the later steps unrun",
     identical(trace_steps(session), "propose") && s$used == 2 && !length(live$ctx$verdicts) &&
       is.null(live$ctx$checks) && identical(field_slot(state, "weight")$status, "empty") &&
       grepl("Stopped", page(output, "run")))
  propose(state, list(description = "A cluster sample of schools in California."))
  press(session)
  turn(session, 4)
  ok("a later field change does not restart a stopped run", s$used == 2)
  click(session, "resume")
  turn(session, 6)
  ok("Continue goes on from there", live$ctx$status == "await_approval" && s$left() == 0)
}))

# ---- 6. no key: the hand route -----------------------------------------------------------------

shiny::testServer(server_with(function() NULL), {
  session$flushReact()
  fill_request(state, session)
  ok("with no key there is no proposal button, and the page says why",
     !grepl("tool-propose", page(output, "run"), fixed = TRUE) &&
       grepl("There is no key", page(output, "run"), fixed = TRUE))
  propose(state, hand_design)
  approve_figures(state, session)
  live <- live_of(session)
  ok("the hand route runs through run_step() with no model, at once",
     identical(trace_steps(session), c("check", "match", "estimate")) &&
       is.null(live$make_chat) && live$ctx$status == "not_reviewed" && live$ctx$not_reviewed &&
       !is.null(state$run$estimates))
  ok("it is marked 'Not reviewed' and gives no report",
     grepl("Not reviewed", page(output, "result"), fixed = TRUE) && refused(output))
})

# ---- 7. Start over and another file keep failed comparisons ------------------------------------

shiny::testServer(server_with(function() NULL), {
  session$flushReact()
  fill_request(state, session)
  propose(state, hand_design)
  approve_figures(state, session, utils::modifyList(vignette, list(se = "9.000")))
  ok("a failed comparison shows no estimate and is kept once",
     attr(state$run$match, "status") == "failed" && is.null(state$run$estimates) &&
       length(state$attempts) == 1L)
  session$setInputs(`chat-restart` = 1)
  session$setInputs(`chat-restart_yes` = 1)
  session$flushReact()
  ok("Start over ends the run and keeps the attempt",
     is.null(live_of(session)$ctx) && length(state$attempts) == 1L)
  fill_request(state, session)
  propose(state, hand_design)
  approve_figures(state, session)
  ok("the new context is given it",
     length(live_of(session)$ctx$attempts) == 1L &&
       grepl("after 1 failed attempt", state$run$sentence) && length(state$attempts) == 1L)

  # The same survey with one constant column added is another data id.
  state$files <- c(state$files, list(v2 = dplyr::mutate(fld_data(state), extra = 1)))
  propose(state, utils::modifyList(request_values(), list(data = "v2")))
  propose(state, hand_design)
  approve_figures(state, session)
  live <- live_of(session)
  ok("a changed file is still given the failed attempt",
     identical(live$data_id, data_id(state$files$v2)) && length(live$ctx$attempts) == 1L && grepl("after 1 failed attempt", state$run$sentence))
  ok("the page and the report's log say it was made on another version",
     grepl("made on another version", page(output, "run"), fixed = TRUE) &&
       any(purrr::map_lgl(live$ctx$log, function(e) grepl("another version", e$value))))
})

# ---- 8. asked again: a refusal is not washed away ----------------------------------------------

# The results review says "revise"; the same design is then proposed again, and once more after
# Start over. Neither time is the results reviewer asked again.
s <- script(postdoc(), verdict(), interpretation, verdict("revise"),   # refused
            postdoc(), interpretation,                                 # proposed again
            postdoc(), verdict(), interpretation)                      # after Start over
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  to_results <- function() {
    click(session, "propose")
    turn(session, 6)
    approve_figures(state, session)
    turn(session, 8)
  }
  fill_request(state, session)
  to_results()
  live <- live_of(session)
  first <- live$ctx
  ok("a refused results review gives no download",
     s$used == 7 && first$status == "needs_user" && refused(output))
  click(session, "propose")
  ok("asked again, the older result is marked as from an earlier run",
     grepl("From an earlier run", page(output, "result"), fixed = TRUE))
  turn(session, 6)
  ok("the same context is kept, with its verdicts",
     identical(live$ctx, first) && sum(purrr::map_chr(live$ctx$verdicts, "stage") == "results") == 1L)
  press(session)
  turn(session, 8)
  ok("the same design and figures are not put to the results reviewer again",
     s$used == 10 && s$left() == 5 && live$ctx$status == "needs_user" &&
       live$ctx$blocked$source == "results" && !isTRUE(state$run$reviewed) && refused(output) &&
       run_last_verdict(live$ctx, "results")$decision == "revise")
  session$setInputs(`chat-restart` = 1)
  session$setInputs(`chat-restart_yes` = 1)
  session$flushReact()
  fill_request(state, session)
  to_results()
  ok("nor after Start over on the same file",
     s$left() == 0 && !identical(live$ctx, first) && live$ctx$blocked$source == "results" &&
       run_last_verdict(live$ctx, "results")$decision == "revise" && refused(output))
}))

# ---- 9. the analyst's design sent back, and a proposal that fails over an approved one ----------

s <- script(postdoc(), verdict(),                                        # first proposal
            verdict("revise"), postdoc(), verdict(),                     # the edit, sent back
            interpretation, verdict(),                                   # approved: the results
            list(say_status(400)),                                       # propose again fails
            interpretation,                                              # the approved one again
            interpretation, verdict())                                   # with a published figure
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  click(session, "propose")
  turn(session, 6)
  press(session)
  live <- live_of(session)
  propose(state, list(counts = list(n_cases = "183")))
  press(session)
  turn(session, 6)
  ok("a revision after the analyst's edit says which values it replaces",
     grepl("replaces the values you gave", page(output, "run"), fixed = TRUE) &&
       grepl(fld_field("counts")$label, page(output, "run"), fixed = TRUE) &&
       identical(field_slot(state, "counts")$status, "proposed") && is.null(live$ctx$approval))
  press(session)
  turn(session, 6)
  approved_id <- live$ctx$decl$design_id
  click(session, "propose")
  turn(session, 3)
  ok("a failed proposal over an approved design offers that design",
     live$ctx$status == "needs_user" &&
       grepl("Go back to the earlier design", page(output, "run"), fixed = TRUE))
  click(session, "restore")
  turn(session, 6)
  ok("it is restored and approved without a new design review",
     live$ctx$decl$design_id == approved_id && run_approved(live$ctx) && run_design_passed(live$ctx))
  approve_figures(state, session)
  turn(session, 8)
  ok("and the run goes on to a report", s$left() == 0 && !is.null(download(output)))
}))

# ---- 10. two stages, and a weight with nothing else --------------------------------------------

two_stage <- proposal(list(
  cluster = list("dnum", "snum"), fpc = list("fpc1", "fpc2"),
  documented = list(n_cases = "", n_strata = "", n_clusters = ""),
  answers = list(all_taken = "no", no_design_documented = "not_known", weight_only_reason = ""),
  evidence = list(n_cases = list(), n_strata = list(), n_clusters = list(), all_taken = list(chunk),
                  no_design_documented = list(), weight_only_reason = list())))
s <- script(postdoc(two_stage), verdict())
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  api <- new.env()
  utils::data("api", package = "survey", envir = api)
  state$files <- c(state$files, list(two_stage = tibble::as_tibble(api$apiclus2)))
  propose(state, utils::modifyList(request_values(), list(data = "two_stage")))
  session$flushReact()
  click(session, "propose")
  turn(session, 6)
  live <- live_of(session)
  ok("a two-stage proposal fills the fields",
     identical(field_slot(state, "cluster")$value, c("dnum", "snum")) &&
       identical(field_slot(state, "fpc")$value, c("fpc1", "fpc2")) && is.null(live$unfilled))
  press(session)
  ok("and is approved under the same design id",
     holds(state, "plan") && run_approved(live$ctx) && !isTRUE(live$changed) && s$left() == 0)
}))

weight_only <- proposal(list(
  cluster = list(), fpc = list(), variance_method = "taylor_wr",
  documented = list(n_cases = "183", n_strata = "", n_clusters = ""),
  answers = list(all_taken = "not_known", no_design_documented = "not_known",
                 weight_only_reason = "The report gives a weight and nothing else."),
  evidence = list(n_cases = list(chunk), n_strata = list(), n_clusters = list(), all_taken = list(),
                  no_design_documented = list(), weight_only_reason = list(chunk))))
reason_verdict <- function(weight_only_is) {
  list(say("Checked."), say_reply(list(
    decision = "approve", bias = "Stated.", variance = "Stated.", weight_only = weight_only_is,
    issues = list(), cited = list())))
}
s <- script(postdoc(weight_only), reason_verdict("accepted"), reason_verdict("not_accepted"))
s$run(shiny::testServer(server_with(function() s$make_chat), {
  session$flushReact()
  fill_request(state, session)
  click(session, "propose")
  turn(session, 6)
  live <- live_of(session)
  ok("a weight-only proposal with its reason fills the fields",
     live$ctx$status == "await_approval" && is.null(live$unfilled) &&
       identical(field_slot(state, "weight_only_reason")$status, "proposed"))
  press(session)
  ok("and is approved", run_approved(live$ctx))
  propose(state, list(counts = list(counts = FLD_NOT_STATED)))
  press(session)
  turn(session, 6)
  ok("after an edit the postdoc's reason is still not the user's word",
     !"user" %in% live$ctx$decl$evidence$weight_only_reason)
  ok("and a reviewer who does not accept it blocks the run",
     s$left() == 0 && live$ctx$status == "needs_user" && !run_design_passed(live$ctx) &&
       !run_approved(live$ctx))
}))

# ---- 11. two sessions --------------------------------------------------------------------------

a <- script(postdoc(), verdict())
b <- script(postdoc(), verdict())
live_a <- NULL
a$run(shiny::testServer(server_with(function() a$make_chat), {
  session$flushReact()
  fill_request(state, session, "api00")
  click(session, "propose")
  turn(session, 6)
  live_a <<- live_of(session)
  ctx_a <- live_a$ctx
}))
b$run(shiny::testServer(server_with(function() b$make_chat), {
  session$flushReact()
  live <- live_of(session)
  ok("a second session starts with no run, attempts or proposal",
     !identical(live, live_a) && is.null(live$ctx) && !length(state$attempts) &&
       identical(field_slot(state, "weight")$status, "empty"))
  fill_request(state, session, "enroll")
  click(session, "propose")
  turn(session, 6)
  ok("and has its own context, data binding and chats",
     !identical(live$ctx, live_a$ctx) && length(b$chats) == 2L &&
       !any(purrr::map_lgl(b$chats, function(x) any(purrr::map_lgl(a$chats, identical, x)))))
}))
ok("neither session's requests reached the other's model",
   !grepl("Mean of enroll", a$text(), fixed = TRUE) && grepl("Mean of api00", a$text(), fixed = TRUE) &&
     !grepl("Mean of api00", b$text(), fixed = TRUE) && grepl("Mean of enroll", b$text(), fixed = TRUE))

cat("All checks passed.\n")

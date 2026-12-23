# The run from proposal to HTML report, with scripted replies only. No model and no network.
# Run from inside Surv_estimatoR/: Rscript --no-init-file tests/test_run.R
source("tests/load.R")
source("tests/scripted_chat.R")
source("tests/faults.R")

data(api, package = "survey")
cases <- fault_read_cases()
out_dir <- tempfile("run")
dir.create(out_dir)

# ---- the surveys ------------------------------------------------------------------------------

chunk_with <- function(chunks, pattern) chunks$chunk_id[grepl(pattern, chunks$text)][1]

plant <- function(data) {
  data$secret_name <- sprintf("ZQXRESPONDENT%05d", seq_len(nrow(data)))
  data
}

api_chunks <- doc_read("tests/fixtures/api/apistrat.md")
api_survey <- list(
  case = cases$right_apistrat, data = plant(apistrat), chunks = api_chunks,
  count_id = chunk_with(api_chunks, "200 schools"), strata_id = chunk_with(api_chunks, "3 strata"),
  cluster_id = chunk_with(api_chunks, "200 schools"))

nhanes_file <- nhanes_path()
nhanes <- if (!is.null(nhanes_file)) {
  chunks <- doc_read("tests/fixtures/nhanes/design_note.md")
  list(case = cases$right_nhanes, data = plant(survey_read(nhanes_file)), chunks = chunks,
       count_id = chunk_with(chunks, "9544 of them"), strata_id = chunk_with(chunks, "15 strata"),
       cluster_id = chunk_with(chunks, "30 primary"))
}
main <- nhanes %||% api_survey
cat("The full run uses:", main$case$survey, "\n")
secret <- main$data$secret_name[7]

# ---- what the scripted models say ---------------------------------------------------------------

proposal <- function(survey, change = list()) {
  truth <- survey$case$true_declaration
  counted <- function(x) if (is.null(x)) "" else as.character(x)
  given <- list(
    sampling = "probability", weight = truth$weight, weight_sums_to = truth$weight_sums_to,
    strata = as.list(truth$strata), cluster = as.list(truth$cluster), nest = isTRUE(truth$nest),
    fpc = as.list(truth$fpc), replicate_weights = FALSE, variance_method = truth$variance_method,
    documented = list(n_cases = counted(truth$documented$n_cases),
                      n_strata = counted(truth$documented$n_strata),
                      n_clusters = counted(truth$documented$n_clusters)),
    answers = list(all_taken = "not_known", no_design_documented = "not_known",
                   weight_only_reason = ""),
    evidence = list(n_cases = list(survey$count_id), n_strata = list(survey$strata_id),
                    n_clusters = list(survey$cluster_id), all_taken = list(),
                    no_design_documented = list(), weight_only_reason = list()),
    passages = list(), report_chunks = list(survey$count_id),
    reasons = list("The design follows the report."), questions = list())
  given[names(change)] <- change
  given
}

postdoc <- function(p) list(say("I have what I need."), say_reply(p))

verdict <- function(decision = "approve", weight_only = "not_applicable", issues = list(),
                    bias = "The design follows the report.") {
  list(say("Checked."),
       say_reply(list(decision = decision, bias = bias,
                      variance = "The margin of error is honest for this design.",
                      weight_only = weight_only, issues = issues, cited = list())))
}

issue <- list(list(field = "strata", problem = "Strata are named in the report.",
                   consequence = "variance"))

# The agent runs one approved measure and then says `text`.
agent_says <- function(design, request, text) {
  list(say_tools(call_measure = list(
         name = paste0("design_", request$stat),
         arguments = as.character(jsonlite::toJSON(
           list(request_id = request$id, design_id = design), auto_unbox = TRUE)))),
       say(text))
}

script <- function(...) scripted_chat(c(...))
design <- function(ctx, s, ...) s$run(run_design(ctx, s$make_chat, ...))
estimates <- function(ctx, s, ...) s$run(run_estimates(ctx, s$make_chat, ...))

context <- function(survey, figures = survey$case$figures, ...) {
  given <- list(data = survey$data, dictionary = NULL, chunks = survey$chunks, store = NULL,
                requests = survey$case$requests, figures = figures, log_dir = out_dir)
  more <- list(...)
  given[names(more)] <- more
  do.call(est_context, given)
}

report <- function(ctx, name = "report.html") {
  path <- file.path(out_dir, name)
  unlink(path)
  made <- run_report(ctx, path)
  list(path = path, refused = inherits(made, "est_refusal") && !file.exists(path),
       written = !inherits(made, "est_refusal") && file.exists(path))
}
page_text <- function(path) {
  xml2::xml_text(xml2::read_html(path, encoding = "UTF-8"))
}
result_cells <- function(path) {
  doc <- xml2::read_html(path, encoding = "UTF-8")
  rows <- xml2::xml_find_all(doc, "//table[.//th[text()='Unweighted n']]/tbody/tr")
  map(rows, function(r) xml2::xml_text(xml2::xml_find_all(r, "./td")))
}

# A run taken as far as a finished report's state, with the reviewer approving both stages.
approved_run <- function(survey, ...) {
  ctx <- context(survey, ...)
  s <- script(postdoc(proposal(survey)), verdict())
  design(ctx, s)
  invisible(ctx$approve(ctx$decl$design_id))
  s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."), verdict())
  estimates(ctx, s)
  ctx
}

# ---- 1. the full run, from proposal to report ----------------------------------------------------

ctx <- context(main, figures = NULL)
ok("a new run starts at the proposal", ctx$next_step == "propose" && ctx$status == "running")
s <- script(postdoc(proposal(main, list(
  reasons = list(paste("The design follows the report, unlike", secret))))),
  verdict(bias = paste("No bias is added, even for", secret)))
first_round <- s
ok("the design is proposed, checked and reviewed, then waits for the analyst",
   design(ctx, s) == "await_approval" && s$left() == 0 &&
     identical(s$roles, c("postdoc", "faculty")) &&
     identical(ctx$trace$step, c("propose", "check", "review_design")))
ok("nothing is made before the approval",
   estimates(ctx, script()) == "await_approval" && is.null(ctx$match) && is.null(ctx$estimates))
ok("another design id approves nothing",
   !ctx$approve("d-0000000000") && ctx$status == "await_approval")
ok("the current design id approves", ctx$approve(ctx$decl$design_id) && ctx$status == "await_figures")
ok("no estimate is made before the published figures are settled",
   estimates(ctx, script()) == "await_figures" && is.null(ctx$estimates))
ok("the figures are taken", ctx$set_figures(main$case$figures))
first_id <- ctx$requests[[1]]$id
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]],
                       paste("The figure for", secret, "was 87.3 percent.")),
            verdict())
ok("match, estimates, text and results review end in done",
   estimates(ctx, s) == "done" && s$left() == 0 && identical(s$roles, c("postdoc", "faculty")))
ok("the match is made and the run is reviewed",
   attr(ctx$match, "status") == "matched" && run_reviewed(ctx) && !ctx$not_reviewed &&
     length(ctx$verdicts) == 2L)
done <- report(ctx, "full.html")
ok("the HTML report is written", done$written)

fresh <- calc_new(ctx$data, ctx$decl, ctx$requests)
direct <- bind_rows(map(fresh$request_ids, function(id) calc_run(fresh, id)))
ok("the run's estimates equal calc_run()",
   identical(ctx$estimates$request_id, direct$request_id) &&
     isTRUE(all.equal(ctx$estimates$estimate, direct$estimate)) &&
     isTRUE(all.equal(ctx$estimates$se, direct$se)))
shown <- map_chr(seq_len(nrow(direct)), function(i) {
  if (direct$stat[i] == "proportion") {
    estrep_pct(direct$estimate[i])
  } else {
    estrep_num(direct$estimate[i], estrep_decimals(direct$se[i], direct$estimate[i]))
  }
})
cells <- result_cells(done$path)
ok("the report prints calc_run()'s numbers", identical(map_chr(cells, 2), shown))
text <- page_text(done$path)
ok("the agent's other number is not in the report",
   !grepl("87.3 percent", text, fixed = TRUE) && grepl(ESTREP_DROPPED, text, fixed = TRUE))
ok("the report of a reviewed run is not marked NOT REVIEWED",
   !grepl("NOT REVIEWED", text, fixed = TRUE))

written <- paste(c(
  unlist(ctx$trace), unlist(ctx$log), text,
  unlist(calc_log(ctx$calc)),
  if (file.exists(file.path(out_dir, STORE_LOG_FILE))) {
    readLines(file.path(out_dir, STORE_LOG_FILE))
  }), collapse = " ")
ok("the trace, the logs and the report hold no planted value",
   !grepl("ZQXRESPONDENT", written, fixed = TRUE) && !grepl("ZQXRESPONDENT", s$text(), fixed = TRUE))
ok("the trace holds only step, status, ids and seconds",
   identical(names(ctx$trace), c("step", "status", "design_id", "data_id", "seconds")))

# ---- 2. a request changed after the approval --------------------------------------------------------

design_id_before <- ctx$decl$design_id
changed <- ctx$requests
if (main$case$survey == "nhanes") {
  changed[[1]]$event$value <- 200
} else {
  changed[[1]]$variable <- "api99"
}
ctx$set_requests(changed)
ok("a changed request keeps the design verdict and the approval",
   run_design_passed(ctx) && run_approved(ctx) && ctx$decl$design_id == design_id_before)
ok("it voids the estimates and the results verdict",
   is.null(ctx$estimates) && !run_results_passed(ctx) && ctx$next_step == "estimate")
ok("no report meanwhile", report(ctx)$refused)
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."), verdict())
ok("a new results review, and no new design review",
   estimates(ctx, s) == "done" && s$left() == 0 && identical(s$roles, c("postdoc", "faculty")) &&
     sum(map_chr(ctx$verdicts, "stage") == "design") == 1L)
ok("leads to a permitted report", report(ctx)$written)

# Changed by hand, with nothing told to the run: the key no longer fits.
ctx$requests <- main$case$requests
ok("a request changed by hand also blocks the report", report(ctx)$refused)

# ---- 3. rows removed from the file after the approval ------------------------------------------------

ctx <- approved_run(main)
ok("the run to swap is complete", report(ctx)$written)
whole <- ctx$data
ctx$data <- whole[-seq_len(100), ]
ok("with rows removed run_estimates() refuses",
   estimates(ctx, script()) == "needs_user" && ctx$message == RUN_SAY$data_changed)
ok("and run_step() refuses", run_step(ctx) == "needs_user")
ok("and run_report() refuses", report(ctx)$refused)
ctx$set_data(whole[-seq_len(100), ])
ok("given through set_data() it voids everything",
   is.null(ctx$decl) && is.null(ctx$estimates) && is.null(ctx$match) && !length(ctx$verdicts) &&
     is.null(ctx$approval) && ctx$next_step == "propose")
ok("run_estimates() refuses", estimates(ctx, script()) == "await_approval" && is.null(ctx$estimates))
ok("run_report() refuses", report(ctx)$refused)

# ---- 4. the reviewer removed -----------------------------------------------------------------------

ctx <- context(main)
s <- script(postdoc(proposal(main)))
ok("with reviewer = FALSE no reviewer is called",
   design(ctx, s, reviewer = FALSE) == "await_approval" && identical(s$roles, "postdoc"))
invisible(ctx$approve(ctx$decl$design_id))
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."))
ok("the run ends 'not_reviewed' and is marked",
   estimates(ctx, s, reviewer = FALSE) == "not_reviewed" && ctx$not_reviewed &&
     !is.null(ctx$estimates) && s$left() == 0)
ok("the report cannot be made with the reviewer removed", report(ctx)$refused)
direct_path <- file.path(out_dir, "unreviewed.html")
estimator_report(ctx, direct_path)
ok("the report writer itself marks such a run NOT REVIEWED",
   grepl("NOT REVIEWED", page_text(direct_path), fixed = TRUE))

# No key: the declaration is filled in by hand.
hand <- do.call(decl_new, c(
  list(sampling = "probability"),
  main$case$true_declaration[c("weight", "weight_sums_to", "strata", "cluster", "nest",
                               "variance_method", "fpc", "documented")] |>
    map(unlist, recursive = FALSE),
  list(evidence = list(n_cases = "user", n_strata = "user", n_clusters = "user"))))
ctx <- context(main, decl = hand)
ok("no key: a hand declaration is checked and waits for approval",
   run_design(ctx) == "await_approval")
invisible(ctx$approve(ctx$decl$design_id))
ok("no key: matched and estimated, status 'not_reviewed'",
   run_estimates(ctx) == "not_reviewed" && !is.null(ctx$estimates) && !is.null(ctx$match))
ok("no key: the report is refused", report(ctx)$refused)
ctx <- context(main)
ok("no key and no declaration: the user is asked", run_design(ctx) == "needs_user" &&
     ctx$message == RUN_SAY$no_key)

# ---- 5. a broken verdict ----------------------------------------------------------------------------

ctx <- context(main)
s <- script(postdoc(proposal(main)), list(say("Checked."), say("this is not a verdict")))
ok("a broken design verdict stops the run", design(ctx, s) == "needs_user")
ok("it cannot be approved", !ctx$approve(ctx$decl$design_id))
ok("run_estimates() makes nothing", estimates(ctx, script()) == "needs_user" &&
     is.null(ctx$estimates))
ok("and there is no report", report(ctx)$refused)
ctx$resume()
s <- script(verdict())
ok("resume() tries the failed review once more", design(ctx, s) == "await_approval" && s$left() == 0)

invisible(ctx$approve(ctx$decl$design_id))
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."),
            list(say("Checked."), say("this is not a verdict")))
ok("a broken results verdict stops the run", estimates(ctx, s) == "needs_user")
ok("and there is no report", report(ctx)$refused)

ctx <- context(main)
invisible(design(ctx, script(postdoc(proposal(main)), verdict())))
invisible(ctx$approve(ctx$decl$design_id))
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."),
            verdict("revise", issues = issue))
ok("'revise' on the results asks the user, with no automatic loop",
   estimates(ctx, s) == "needs_user" && s$left() == 0 && NROW(ctx$results_issues) == 1L &&
     estimates(ctx, script()) == "needs_user")
ctx$resume()
ok("resume() does not ask the reviewer again after 'revise'", ctx$status == "needs_user")
ok("no report", report(ctx)$refused)

# ---- 6. approval of an earlier design id -----------------------------------------------------------

ctx <- approved_run(main)
earlier <- ctx$decl$design_id
other <- ctx$decl
other$documented$n_cases <- NA_real_
other$design_id <- design_id(other)
ctx$set_decl(other)
ok("the earlier id approves nothing now", earlier != other$design_id && !ctx$approve(earlier))
ok("the earlier approval and verdict do not carry over",
   !run_approved(ctx) && !run_design_passed(ctx) && report(ctx)$refused)
invisible(run_design(ctx, reviewer = FALSE))
invisible(ctx$approve(ctx$decl$design_id))
ok("estimated again without the reviewer", run_estimates(ctx) == "not_reviewed")
ok("a faculty approval of an earlier design id gives no report", report(ctx)$refused)

# ---- 7. 'revise' leads to exactly one more attempt ---------------------------------------------------

ctx <- context(main)
s <- script(postdoc(proposal(main)), verdict("revise", issues = issue),
            postdoc(proposal(main)), verdict("revise", issues = issue))
ok("a second 'revise' stops at the user",
   design(ctx, s) == "needs_user" && s$left() == 0 &&
     identical(s$roles, c("postdoc", "faculty", "postdoc", "faculty")) &&
     grepl("Strata are named", ctx$question$explain, fixed = TRUE))
# Request 5 is the first of the second postdoc's chat: replies 1-4 were the first round.
ok("the second proposal was given the issues and no contrast table",
   grepl("Strata are named in the report", s$text(5), fixed = TRUE) &&
     !grepl("DESIGN CONTRAST", s$text(), fixed = TRUE))
ok("and the run stays stopped", run_step(ctx, s$make_chat) == "needs_user" && length(s$roles) == 4L)

ctx <- context(main)
s <- script(postdoc(proposal(main)), verdict("revise", issues = issue),
            postdoc(proposal(main)), verdict())
ok("'revise' then 'approve' goes on to the analyst",
   design(ctx, s) == "await_approval" && s$left() == 0 && is.null(ctx$issues))

# ---- 8. stop ------------------------------------------------------------------------------------------

ctx <- context(main)
s <- script(postdoc(proposal(main)), verdict())
invisible(s$run(run_step(ctx, s$make_chat)))
ctx$stop()
ok("a stop after step 1 leaves the later steps unrun",
   design(ctx, s) == "stopped" && run_step(ctx, s$make_chat) == "stopped" &&
     identical(s$roles, "postdoc") && is.null(ctx$checks) && !length(ctx$verdicts) &&
     !ctx$approve(ctx$decl$design_id) && estimates(ctx, s) == "stopped")
ctx$resume()
ok("resume() goes on from there", design(ctx, s) == "await_approval" && s$left() == 0)

# ---- 9. a wrong design that the reviewer approves ------------------------------------------------------

stopped_by_match <- function(ctx, replies) {
  s <- script(replies)
  ok("  the scripted reviewer approves the wrong design",
     design(ctx, s) == "await_approval" && s$left() == 0)
  invisible(ctx$approve(ctx$decl$design_id))
  ok("  Match stops it", estimates(ctx, script()) == "match_failed" &&
       attr(ctx$match, "status") == "failed")
  ok("  one attempt is kept, with no estimate and no report",
     length(ctx$attempts) == 1L && is.null(ctx$estimates) && report(ctx)$refused)
  ok("  running again adds no attempt",
     estimates(ctx, script()) == "match_failed" && run_step(ctx) == "match_failed" &&
       length(ctx$attempts) == 1L)
}

cat("Wrong design, apiclus1 with the clusters left out:\n")
clus_chunks <- doc_read("tests/fixtures/api/apiclus1.md")
clus <- list(case = cases$no_clusters_apiclus1, data = plant(apiclus1), chunks = clus_chunks,
             count_id = clus_chunks$chunk_id[1], strata_id = clus_chunks$chunk_id[1],
             cluster_id = clus_chunks$chunk_id[1])
weight_only <- function(survey, cited) {
  proposal(survey, list(
    sampling = "probability", weight = "pw", weight_sums_to = "population", strata = list(),
    cluster = list(), nest = FALSE, fpc = list("fpc"), variance_method = "taylor_fpc",
    documented = list(n_cases = "", n_strata = "", n_clusters = ""),
    answers = list(all_taken = "not_known", no_design_documented = "not_known",
                   weight_only_reason = "Schools are taken to be drawn one by one."),
    evidence = list(n_cases = list(), n_strata = list(), n_clusters = list(), all_taken = list(),
                    no_design_documented = list(), weight_only_reason = list(cited))))
}
vignette <- clus$case$figures
stopped_by_match(context(clus, figures = vignette),
                 c(postdoc(weight_only(clus, clus$count_id)),
                   verdict(weight_only = "accepted")))

if (!is.null(nhanes)) {
  cat("Wrong design, NHANES with the clusters left out:\n")
  wrong <- proposal(nhanes, list(
    cluster = list(), documented = list(n_cases = "9544", n_strata = "15", n_clusters = "")))
  stopped_by_match(context(nhanes), c(postdoc(wrong), verdict()))
} else {
  cat("SKIPPED: wrong NHANES design\n")
}

# ---- 10. the age-adjusted figure --------------------------------------------------------------------

if (!is.null(nhanes)) {
  adjusted <- cases$right_nhanes_age_adjusted
  survey <- nhanes
  survey$case <- adjusted
  ctx <- context(survey)
  invisible(design(ctx, script(postdoc(proposal(survey)), verdict())))
  invisible(ctx$approve(ctx$decl$design_id))
  ok("the right design with the age-adjusted 12.4 (0.86) fails",
     adjusted$figures$published_estimate == "12.4" && adjusted$figures$published_se == "0.86" &&
       estimates(ctx, script()) == "match_failed" && is.null(ctx$estimates))
  withdrawn <- adjusted$figures
  withdrawn$withdrawn <- TRUE
  withdrawn$reason <- "different definition"
  ctx$set_figures(withdrawn)
  s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."), verdict())
  ok("withdrawn with 'different definition' it gives estimates",
     estimates(ctx, s) == "done" && s$left() == 0 && !is.null(ctx$estimates) &&
       attr(ctx$match, "status") == "not_reproduced" && length(ctx$attempts) == 1L)
  done <- report(ctx, "withdrawn.html")
  text <- if (done$written) page_text(done$path) else ""
  ok("and a report carrying the notice and the attempt",
     done$written &&
       grepl("1 published figure tried and not reproduced (different definition)", text,
             fixed = TRUE) &&
       grepl("Failed attempt 1", text, fixed = TRUE))
} else {
  cat("SKIPPED: the age-adjusted NHANES figure\n")
}

# ---- 11. a postdoc's weight-only reason -------------------------------------------------------------

weight_ctx <- function() context(clus, figures = vignette)
proposed <- weight_only(clus, clus$count_id)

ctx <- weight_ctx()
s <- script(postdoc(proposed), verdict(weight_only = "not_accepted"))
ok("approved but without 'accepted' the postdoc's weight-only reason does not pass",
   design(ctx, s) == "needs_user" && ctx$question$id == "weight_only_reason" &&
     !ctx$approve(ctx$decl$design_id) && report(ctx)$refused)
ok("the user's own reason is enough", ctx$answer("weight_only_reason", paste("A list sample, not", secret)) &&
     run_design(ctx, script()$make_chat) == "await_approval" &&
     identical(ctx$decl$evidence$weight_only_reason, "user"))
ok("and the answer is logged without the planted value",
   !grepl("ZQXRESPONDENT", paste(unlist(ctx$log), collapse = " "), fixed = TRUE))

ctx <- weight_ctx()
s <- script(postdoc(proposed))
ok("with no reviewer the postdoc's weight-only reason does not pass",
   design(ctx, s, reviewer = FALSE) == "needs_user" && ctx$question$id == "weight_only_reason" &&
     !ctx$approve(ctx$decl$design_id))

# ---- 12. a silent document ----------------------------------------------------------------------------

silent_chunks <- doc_read("tests/fixtures/api/silent_on_clusters.md")
silent <- clus
silent$chunks <- silent_chunks
silent$count_id <- silent_chunks$chunk_id[1]
unsure <- weight_only(silent, silent$count_id)
unsure$answers$weight_only_reason <- ""
unsure$evidence$weight_only_reason <- list()
unsure$report_chunks <- list(silent$count_id)

ctx <- context(silent, figures = vignette)
s <- script(postdoc(unsure))
ok("a silent document leads to the user, with an explanation and one question",
   design(ctx, s) == "needs_user" && nzchar(ctx$question$explain) && nzchar(ctx$question$ask) &&
     ctx$question$id == "weight_only_reason" && is.null(ctx$estimates) &&
     identical(s$roles, "postdoc"))

asking <- unsure
asking$questions <- list(list(id = "clusters", explain = "The report does not say how schools were drawn.",
                              ask = "Were whole districts drawn first?"))
ctx <- context(silent, figures = vignette)
ok("the postdoc's own question is the one asked",
   design(ctx, script(postdoc(asking))) == "needs_user" && ctx$question$id == "clusters" &&
     ctx$question$ask == "Were whole districts drawn first?")
invisible(ctx$answer("clusters", "Yes, districts were drawn first."))
right_clus <- proposal(silent, list(
  weight = "pw", cluster = list("dnum"), strata = list(), fpc = list("fpc"),
  variance_method = "taylor_fpc", documented = list(n_cases = "", n_strata = "", n_clusters = ""),
  answers = list(all_taken = "yes", no_design_documented = "not_known", weight_only_reason = ""),
  evidence = list(n_cases = list(), n_strata = list(), n_clusters = list(),
                  all_taken = list(silent$count_id), no_design_documented = list(),
                  weight_only_reason = list()),
  report_chunks = list(silent$count_id)))
s <- script(postdoc(right_clus), verdict())
ok("the answer goes back to the postdoc and the run goes on",
   ctx$next_step == "propose" && design(ctx, s) == "await_approval" && s$left() == 0 &&
     grepl("districts were drawn first", s$text(1), fixed = TRUE))

# ---- 13. the report needs the approval of each stage -----------------------------------------------

# Design reviewed and approved, results not reviewed: nothing is blocked and the estimates stand.
ctx <- context(main)
invisible(design(ctx, script(postdoc(proposal(main)), verdict())))
invisible(ctx$approve(ctx$decl$design_id))
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."))
ok("with the design approved and no results review there is no report",
   estimates(ctx, s, reviewer = FALSE) == "not_reviewed" && run_design_passed(ctx) &&
     run_estimates_current(ctx) && is.null(ctx$blocked) && report(ctx)$refused)

ctx <- approved_run(main)
kept <- ctx$verdicts
ctx$verdicts <- keep(kept, function(v) v$stage == "results")
ok("with a results approval and no design verdict there is no report",
   run_results_passed(ctx) && report(ctx)$refused)
ctx$verdicts <- map(kept, function(v) {
  if (v$stage == "design") v$design_id <- "d-0000000000"
  v
})
ok("nor with a design verdict for another design", run_results_passed(ctx) && report(ctx)$refused)
ctx$verdicts <- kept
ok("with both it is written", report(ctx)$written)

# A step without a key, then a run approved at both stages, is not marked.
ctx <- context(main)
invisible(run_step(ctx))
ctx$resume()
invisible(design(ctx, script(postdoc(proposal(main)), verdict())))
ok("a run not yet approved after such a step is marked", ctx$not_reviewed)
invisible(ctx$approve(ctx$decl$design_id))
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."), verdict())
ok("approved at both stages it is not", estimates(ctx, s) == "done" && !ctx$not_reviewed)

# ---- 14. a new weight-only reason needs a new faculty review ----------------------------------------

second <- proposed
second$answers$weight_only_reason <- "The list was sampled directly, school by school."

finished_weight_only <- function() {
  ctx <- context(clus, figures = NULL, figures_choice = "none_exists")
  invisible(design(ctx, script(postdoc(proposed), verdict(weight_only = "accepted"))))
  invisible(ctx$approve(ctx$decl$design_id))
  s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."), verdict())
  ok("  an accepted weight-only run is finished",
     estimates(ctx, s) == "done" && report(ctx)$written)
  invisible(ctx$answer("note", "Please look at the design again."))
  ok("  with a new proposal pending there is no report",
     ctx$next_step == "propose" && report(ctx)$refused)
  ctx
}

ctx <- finished_weight_only()
id_before <- ctx$decl$design_id
s <- script(postdoc(second), verdict(weight_only = "not_accepted"))
ok("another reason under the same design id goes to the reviewer, who can refuse it",
   design(ctx, s) == "needs_user" && identical(s$roles, c("postdoc", "faculty")) &&
     ctx$decl$design_id == id_before && !run_design_passed(ctx) && !run_approved(ctx) &&
     report(ctx)$refused)

ctx <- finished_weight_only()
s <- script(postdoc(second), verdict(weight_only = "accepted"))
ok("an accepted new reason still needs the analyst",
   design(ctx, s) == "await_approval" && identical(s$roles, c("postdoc", "faculty")) &&
     report(ctx)$refused)

# ---- 15. answers given before a hand declaration ----------------------------------------------------

by_hand <- decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
                    fpc = "fpc", variance_method = "taylor_fpc")
ctx <- context(clus, figures = vignette, decl = by_hand,
               answers = list(weight_only_reason = "Drawn from a list, one by one."))
ok("a stored reason is used for a design filled in by hand",
   run_design(ctx) == "await_approval" &&
     identical(ctx$decl$evidence$weight_only_reason, "user"))

# A design handed in later is the user's latest word, not one to fill from earlier answers.
cluster_design <- function(cluster = "dnum", ...) {
  decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
           cluster = cluster, ...)
}
taken_design <- cluster_design(fpc = "fpc1", variance_method = "taylor_fpc")
public <- list(data = plant(apiclus2), dictionary = NULL, chunks = NULL, store = NULL,
               requests = api_survey$case$requests, figures_choice = "none_exists")
ctx <- do.call(est_context, c(public, list(decl = taken_design)))
invisible(run_design(ctx))
invisible(ctx$answer("all_taken", "yes"))
ok("an answer about all_taken clears the check", run_design(ctx) == "await_approval")
ctx$set_decl(taken_design)
ok("a later design with 'not_known' is not filled from that answer",
   run_design(ctx) == "needs_user" && ctx$question$id == "all_taken" &&
     ctx$decl$answers$all_taken == "not_known" && is.null(ctx$answers$all_taken) &&
     !ctx$approve(ctx$decl$design_id))

counted_design <- function(cluster, ...) {
  cluster_design(cluster, documented = list(n_cases = 130, n_clusters = 40),
                 evidence = list(n_cases = "user", n_clusters = "user"), ...)
}
explained <- function() {
  ctx <- do.call(est_context, c(public, list(decl = counted_design("dnum"))))
  invisible(run_design(ctx))
  invisible(ctx$answer("count_difference_reason", "Four schools had no score."))
  ok("  a count reason clears the check", run_design(ctx) == "await_approval")
  ctx
}
count_stopped <- function(ctx) {
  run_design(ctx) == "needs_user" && ctx$question$id == "count_difference_reason" &&
    !any(ctx$checks$action == "CLEARED") &&
    is.null(ctx$decl$answers$count_difference_reason)
}
ctx <- explained()
ctx$set_decl(counted_design("snum"))
ok("the reason does not pass to a design with a wrong cluster count", count_stopped(ctx))
# The same, with the reason copied into the new design, as an edit of the held one would.
ctx <- explained()
copied <- ctx$decl
copied$cluster <- "snum"
copied$design_id <- design_id(copied)
ctx$set_decl(copied)
ok("nor when the new design carries its text", count_stopped(ctx))
invisible(ctx$answer("count_difference_reason", "Four schools had no score."))
ok("given again for that design it clears", run_design(ctx) == "await_approval")

# The same through the postdoc: the answers it is given do not carry the reason across.
ctx <- explained()
moved <- ctx$decl
moved$cluster <- "snum"
ok("nor to a proposal with other counts",
   is.null(run_check_reason(ctx, moved)$answers$count_difference_reason) &&
     is.null(ctx$answers$count_difference_reason))

# ---- 16. a refused results review is not asked again -------------------------------------------------

ctx <- context(main)
invisible(design(ctx, script(postdoc(proposal(main)), verdict())))
invisible(ctx$approve(ctx$decl$design_id))
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."),
            verdict("revise", issues = issue))
invisible(estimates(ctx, s))
ctx$set_requests(ctx$requests)
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."))
ok("the same requests again get the same refusal, with no second review",
   estimates(ctx, s) == "needs_user" && identical(s$roles, "postdoc") &&
     NROW(ctx$results_issues) == 1L && report(ctx)$refused)
invisible(ctx$set_figures(ctx$figures))
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."))
ok("and so do the same figures again",
   estimates(ctx, s) == "needs_user" && identical(s$roles, "postdoc"))
other_requests <- ctx$requests
other_requests[[1]]$label <- paste(other_requests[[1]]$label, "again")
ctx$set_requests(other_requests)
s <- script(agent_says(ctx$decl$design_id, ctx$requests[[1]], "See the table."), verdict())
ok("changed requests are reviewed", estimates(ctx, s) == "done" && s$left() == 0)

cat("All checks passed.\n")

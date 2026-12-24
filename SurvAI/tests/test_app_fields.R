# The app that opens: the contract, the fields' three stages, R's checks and the
# hand route. No model is called. Run from inside SurvAI/:
#   Rscript --no-init-file tests/test_app_fields.R
local({
  side <- "C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix"
  if (dir.exists(side)) .libPaths(c(side, .libPaths()))
})

# No key reaches the app: nothing here may call a model.
Sys.unsetenv(c("ANTHROPIC_API_KEY", "SURVAI_PROFILE"))

app <- shiny::shinyAppDir(".")
source("tests/contract.R")

ok <- function(label, cond) {
  if (!isTRUE(cond)) stop("FAILED: ", label, call. = FALSE)
  cat("ok ", label, "\n")
}

res <- contract_run(".")
ok("all 17 contract rules pass", nrow(res) == 17L && all(res$ok))

# --- the code in R/ ------------------------------------------------------------
files <- list.files("R", "[.]R$", full.names = TRUE)
parsed <- lapply(files, parse, keep.source = TRUE)
tokens <- unlist(lapply(parsed, function(x) utils::getParseData(x)$token))
ok("no for, while or repeat in R/ or app.R",
   !any(c("FOR", "WHILE", "REPEAT") %in%
          c(tokens, utils::getParseData(parse("app.R", keep.source = TRUE))$token)))
top <- unlist(lapply(parsed, as.list), recursive = FALSE)
ok("R/ holds only definitions", all(vapply(top, function(e) call_name(e) %in% c("<-", "="), logical(1))))
names_defined <- vapply(top, function(e) as.character(e[[2]])[1], character(1))
ok("no name is defined twice", !anyDuplicated(names_defined))
ok("app.R holds no Windows library path", !any(grepl("win-library|[A-Z]:[/\\\\]", readLines("app.R"))))
ok("the reflex file has no digits", !any(grepl("[0-9]", readLines("www/reflexes/estimator.md"))))

# --- driving the app -----------------------------------------------------------
set <- function(state, id, value, by = "analyst") field_set(state, APP_FIELDS, id, value, by = by)
propose <- function(state, values) {
  problems <- unlist(purrr::imap(values, function(value, id) set(state, id, value)))
  if (length(problems)) stop("A value was refused: ", paste(problems, collapse = " "))
}
press <- function(session) {
  session$flushReact()
  session$setInputs(`chat-approve` = stats::runif(1))
  session$flushReact()
}
holds <- function(state, stage) approval_holds(state, APP_FIELDS, stage)
html <- function(output, id) paste(as.character(output[[id]]$html), collapse = " ")

request_values <- list(data = "api example (apiclus1)", report = "api example description",
                       description = "A cluster sample of California schools.",
                       variable = "api00", stat = "mean")
design_values <- list(weight = "pw", strata = "none", cluster = "dnum", nest = "no", fpc = "fpc",
                      counts = list(n_cases = "183", n_clusters = "15"), sample_type = "probability")
vignette <- list(estimate = "644.17", se = "23.542", unit = "value", source = "survey package vignette",
                 page = "2", variance_method = "taylor", fpc_used = "yes", weight = "pw")
wrong <- utils::modifyList(vignette, list(se = "9.000"))

approve_request <- function(state, session) {
  propose(state, request_values)
  press(session)
}
approve_design <- function(state, session) {
  propose(state, c(design_values, list(all_taken = "yes")))
  press(session)
}
approve_figures <- function(state, session, figure) {
  propose(state, list(figures_choice = "I have published figures", figure_1 = figure))
  press(session)
}

shiny::testServer(app, {
  session$flushReact()
  # Each stage waits for the one before.
  propose(state, request_values)
  set(state, "weight", "pw")
  propose(state, design_values)
  propose(state, list(all_taken = "yes", figures_choice = "none exists"))
  session$flushReact()
  ok("the stages are request, design, figures",
     identical(fields_stages(APP_FIELDS), c("request", "design", "figures")))
  ok("design and figures wait for the request",
     approval_ready(APP_FIELDS, state, "request") && !approval_ready(APP_FIELDS, state, "design") &&
       !approval_ready(APP_FIELDS, state, "figures"))
  press(session)
  ok("after the first Approve the design is next, and the figures still wait",
     holds(state, "request") && !holds(state, "design") && approval_ready(APP_FIELDS, state, "design") &&
       !approval_ready(APP_FIELDS, state, "figures"))
  press(session)
  ok("after the second, the figures", holds(state, "design") && !holds(state, "figures"))
  ok("no estimate before the third Approve", is.null(state$run))
  press(session)
  expected <- apply_report_rules(estimate_request(fld_data(state), fld_decl(state), fld_request(state)))
  ok("an estimate appears after the Approves and equals estimate_request()",
     holds(state, "figures") && identical(state$run$estimates, expected))
  page <- html(output, "tool-result")
  ok("it is on the page, labelled Not reviewed, margin of error before the estimate",
     grepl("Not reviewed", page, fixed = TRUE) && grepl("644.2", page, fixed = TRUE) &&
       regexpr("Margin of error", page) < regexpr(">Estimate<", page))
})

shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  propose(state, design_values)
  press(session)
  ok("a cluster and an fpc cannot be approved until 'everyone taken' is answered",
     !holds(state, "design") && !approval_ready(APP_FIELDS, state, "design") &&
       length(set(state, "all_taken", "no")) > 0)
  propose(state, list(all_taken = "yes"))
  press(session)
  ok("and can once it is", holds(state, "design"))
})

shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  propose(state, list(weight = "pw", strata = "none", cluster = "none", fpc = "none",
                      counts = list(counts = "not stated"), sample_type = "probability"))
  press(session)
  ok("a weight-only design cannot be approved without a reason",
     !holds(state, "design") && !approval_ready(APP_FIELDS, state, "design"))
  ok("the chat cannot give the reason",
     length(set(state, "weight_only_reason", "The design is surely simple random.", by = "chat")) > 0)
  propose(state, list(weight_only_reason = "The producer describes no strata and no clusters."))
  press(session)
  ok("and can with the analyst's reason", holds(state, "design"))
})

# No report and no counts: nothing is demanded, and R says the counts were not compared.
shiny::testServer(app, {
  session$flushReact()
  propose(state, request_values[c("data", "variable", "stat")])
  press(session)
  ok("with no report and no description the request is approved", holds(state, "request"))
  propose(state, c(design_values[names(design_values) != "counts"], list(all_taken = "yes")))
  press(session)
  found <- fld_checks(state)
  ok("with no report and no counts the design is approved, and C1 stays a warning",
     holds(state, "design") && identical(found$action[found$check == "C1"], "WARN") &&
       !length(fld_decl(state)$documented[!is.na(unlist(fld_decl(state)$documented))]))
})

# A constant weight is a self-weighting file: R warns and the chat may set it.
shiny::testServer(app, {
  session$flushReact()
  flat <- fld_example_data()
  flat$wt <- 1
  state$files <- c(state$files, list(flat = flat))
  propose(state, utils::modifyList(request_values, list(data = "flat")))
  press(session)
  ok("a constant weight set by the chat is accepted",
     !length(set(state, "weight", "wt", by = "chat")))
  propose(state, c(design_values[!names(design_values) %in% c("weight", "counts", "fpc")], list(fpc = "none")))
  press(session)
  ok("and approved, with the warning that every case weighs the same",
     holds(state, "design") && identical(field_value(state, "weight"), "wt") &&
       "W6" %in% fld_checks(state)$check)
})

shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  propose(state, utils::modifyList(design_values, list(counts = list(n_clusters = "40"))))
  propose(state, list(all_taken = "yes"))
  press(session)
  ok("a count that differs from the document needs the analyst's reason", !holds(state, "design"))
  propose(state, list(count_difference_reason = "Some districts were left out of the release."))
  press(session)
  ok("and is approved with it", holds(state, "design"))
})

# A typed figure reaches match_figures() as typed, through the hand control.
shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  approve_design(state, session)
  typed <- c(vignette, list(withdrawn = "no", group = ""))
  do.call(session$setInputs,
          stats::setNames(typed, paste0("tool-figure_1_", names(typed))))
  propose(state, list(figures_choice = "I have published figures"))
  session$setInputs(`tool-set_figure_1` = 1)
  press(session)
  m <- state$run$match
  ok("the typed figure reaches match_figures() exactly as typed",
     identical(attr(m, "figures")$published_estimate, "644.17") &&
       identical(attr(m, "figures")$published_se, "23.542"))
  ok("and is matched", attr(m, "status") == "matched" && !is.null(state$run$estimates))
  ok("the chat cannot invent a figure",
     length(set(state, "figure_2", vignette, by = "chat")) > 0)
})

shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  approve_design(state, session)
  approve_figures(state, session, wrong)
  ok("a wrong figure shows no estimate",
     attr(state$run$match, "status") == "failed" && is.null(state$run$estimates) &&
       !grepl("Margin of error", html(output, "tool-result")) && length(state$attempts) == 1L)

  set(state, "figure_1", c(wrong, list(withdrawn = "yes", reason = "I cannot explain it")))
  session$flushReact()
  ok("withdrawing a figure leaves the design approval standing",
     holds(state, "request") && holds(state, "design") && field_waiting(state, "figure_1") &&
       is.null(state$run$estimates))
  press(session)
  ok("after withdrawal with a reason the estimate appears with the notice",
     !is.null(state$run$estimates) && attr(state$run$match, "status") == "not_reproduced" &&
       grepl("tried and not reproduced (I cannot explain it)", html(output, "tool-result"), fixed = TRUE))
  ok("and the design approval still stands", holds(state, "design"))

  session$setInputs(`chat-restart` = 1)
  session$setInputs(`chat-restart_yes` = 1)
  session$flushReact()
  ok("Start over empties the fields and keeps the failed attempt",
     is.null(field_value(state, "weight")) && length(state$attempts) >= 1L)
  ok("and the earlier result is marked out of date", grepl("Out of date", html(output, "tool-result")))
  approve_request(state, session)
  approve_design(state, session)
  propose(state, list(figures_choice = "none exists"))
  press(session)
  ok("after Start over, saying none exists does not clear the failure",
     attr(state$run$match, "status") == "failed" && is.null(state$run$estimates))
})

# --- what is on the screen ------------------------------------------------------
shown_row <- function(estimate, se, stat = "mean") {
  row <- list(group = "Overall", stat = stat, estimate = estimate, se = se, moe = 1.96 * se,
              ci_low = estimate - 1.96 * se, ci_high = estimate + 1.96 * se, n = 100L,
              n_missing = 0L, df = 14,
              status = "shown", note = "")
  vapply(panel_row(row, FALSE)[2:5], function(x) paste(unlist(if (is.character(x)) x else x$children), collapse = ""),
         character(1))
}
ok("a mean near 100,000 keeps its units and decimals",
   identical(shown_row(100234.5, 12.3), c("+/- 24.1", "100,234.5", "100,210.4 to 100,258.6", "12.3")))
ok("exactly 100000 is not written in scientific notation", identical(shown_row(100000, 12.3)[2], "100,000.0"))
ok("a year-like mean is not rounded to a year", identical(shown_row(1975.34, 0.21)[2], "1,975.340"))
ok("a large SE never rounds away whole units", identical(shown_row(1234567, 4321)[2], "1,234,567"))
ok("a zero or missing SE still shows the estimate",
   identical(shown_row(54321.4, 0)[2], "54,321") && identical(shown_row(54321.4, NA_real_)[2], "54,321"))

# --- the group column, and answers that belong to one design ---------------------
shiny::testServer(app, {
  session$flushReact()
  propose(state, c(request_values, list(by = "dnum")))
  press(session)
  approve_design(state, session)
  propose(state, list(figures_choice = "none exists"))
  press(session)
  ok("grouping by the cluster column is refused in words",
     identical(state$run$problem, "Groups cannot be made from the cluster, weight or population size column."))
})

shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  propose(state, utils::modifyList(design_values, list(counts = list(n_clusters = "40"))))
  propose(state, list(all_taken = "yes", count_difference_reason = "Some districts were left out."))
  press(session)
  ok("a reason approves the difference it was given for", holds(state, "design"))
  set(state, "counts", list(n_cases = "900", n_clusters = "15"))
  session$flushReact()
  ok("a new difference asks for a new reason",
     is.null(field_value(state, "count_difference_reason")) && !approval_ready(APP_FIELDS, state, "design"))
  set(state, "cluster", "snum")
  session$flushReact()
  ok("'everyone taken' is not carried to other cluster columns", identical(field_slot(state, "all_taken")$status, "empty"))
})

# --- conditions typed by hand, and who the estimate is about ----------------------
condition <- function(session, i, var, op, value) {
  typed <- list(var, op, value)
  do.call(session$setInputs, stats::setNames(typed, paste0("tool-domain_", c("var", "op", "value"), "_", i)))
}
rows_of <- function(state) approval_rows(APP_FIELDS, state, "request", est_summary)
about <- function(state) rows_of(state)$value[rows_of(state)$id %in% "domain"]

shiny::testServer(app, {
  session$flushReact()
  propose(state, request_values)
  session$flushReact()
  ok("R's summary says the estimate is about everyone", identical(about(state), "everyone in the file"))
  purrr::walk(1:3, function(i) condition(session, i, "", "", ""))
  condition(session, 1, "stype", "", "E")
  session$setInputs(`tool-set_domain` = 1)
  ok("a condition with no operator is refused, not dropped",
     field_slot(state, "domain")$status == "empty" &&
       grepl("Condition 1 is not complete", tl_domain_problem(list(domain_var_1 = "stype", domain_value_1 = "E"))))
  condition(session, 1, "stype", "==", "E")
  condition(session, 2, "api99", ">=", "")
  session$setInputs(`tool-set_domain` = 2)
  ok("a complete condition beside an incomplete one is refused too", field_slot(state, "domain")$status == "empty")
  condition(session, 2, "", "", "")
  session$setInputs(`tool-set_domain` = 3)
  session$flushReact()
  ok("the summary names the population", identical(about(state), "only cases with stype == E"))
  press(session)
  approve_design(state, session)
  propose(state, list(figures_choice = "none exists"))
  press(session)
  ok("and so does the result",
     grepl("About: only cases with stype == E.", html(output, "tool-result"), fixed = TRUE) &&
       grepl("Mean of api00 (stype == E)", html(output, "tool-result"), fixed = TRUE))
})

# --- the missing count and the group's degrees of freedom -------------------------
shiny::testServer(app, {
  session$flushReact()
  data <- fld_example_data()
  data$api00[1:60] <- NA
  state$files <- c(state$files, list(holes = data))
  propose(state, utils::modifyList(request_values, list(data = "holes")))
  press(session)
  approve_design(state, session)
  propose(state, list(figures_choice = "none exists"))
  press(session)
  session$setInputs(`tool-show_review` = TRUE)
  estimates <- state$run$estimates
  cells <- panel_row(estimates[1, ], TRUE)
  ok("the missing count and the degrees of freedom are shown",
     identical(cells[[7]], "60") && identical(cells[[8]], as.character(estimates$df)) &&
       grepl("Missing", html(output, "tool-result")) && grepl("Degrees of freedom", html(output, "tool-result")))
})

# --- a repeated cluster code after 'no' -------------------------------------------
shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  propose(state, list(weight = "pw", cluster = "dnum", nest = "no"))
  ok("the refusal says which answer to change",
     grepl("set that field to yes first", paste(set(state, "strata", "stype"), collapse = " ")))
})

# --- what the chat may fill --------------------------------------------------------
say <- function(state, text, asked = NULL) {
  state$chat_log <- c(state$chat_log, if (!is.null(asked)) list(list(who = "chat", text = asked)),
                      list(list(who = "you", text = text)))
}
refused <- function(state, id, value) length(set(state, id, value, by = "chat")) > 0

shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  propose(state, design_values)
  taken <- "Was everyone in each selected cluster taken?"
  ok("chat: 'everyone taken' is refused with nothing said", refused(state, "all_taken", "yes"))
  say(state, "Yes, pw is the weight.")
  ok("chat: a yes to something else does not count", refused(state, "all_taken", "yes"))
  say(state, "No, only some of them.", taken)
  ok("chat: a no does not count", refused(state, "all_taken", "yes"))
  say(state, "yes", taken)
  ok("chat: a yes to the question counts", !refused(state, "all_taken", "yes"))
  say(state, "Actually not every school in each district was taken.")
  field_clear(state, APP_FIELDS, "all_taken", "test")
  ok("chat: the latest word decides", refused(state, "all_taken", "yes"))
  say(state, "Every school in each selected district was taken.")
  ok("chat: a sentence saying so counts", !refused(state, "all_taken", "yes"))
  hedged <- c("Yes, most of them.", "Yes, a sample of schools in each district", "yes, about 80 percent",
              "Was everyone in each district taken?")
  before <- state$chat_log
  purrr::walk(hedged, function(reply) {
    state$chat_log <- NULL
    field_clear(state, APP_FIELDS, "all_taken", "test")
    say(state, reply, taken)
    ok(paste("chat: not a yes:", reply), refused(state, "all_taken", "yes"))
  })
  state$chat_log <- before
  field_clear(state, APP_FIELDS, "all_taken", "test")
  session$flushReact()
  set(state, "cluster", c("dnum", "snum"))
  session$flushReact()
  ok("chat: what was said of other clusters no longer counts", refused(state, "all_taken", "yes"))
  say(state, "yes", taken)
  ok("chat: a new answer does", !refused(state, "all_taken", "yes"))

  none <- list(counts = "not stated")
  ok("chat: 'counts not stated' is refused unasked", refused(state, "counts", none))
  say(state, "The documents do not state any counts.")
  ok("chat: and set once the analyst says it", !refused(state, "counts", none))
})

shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  approve_design(state, session)
  propose(state, list(figures_choice = "I have published figures"))
  say(state, "It is 644.17 with standard error 23.542, survey package vignette, page 2.")
  plain <- list(estimate = "644.17", se = "23.542", unit = "value", source = "survey package vignette", page = "2")
  with_ <- function(...) utils::modifyList(plain, list(...))
  ok("chat: an unsaid variance method is refused", refused(state, "figure_1", with_(variance_method = "jackknife")))
  ok("chat: an unsaid fpc use is refused", refused(state, "figure_1", with_(fpc_used = "yes")))
  ok("chat: an unsaid weight is refused", refused(state, "figure_1", with_(weight = "pw")))
  ok("chat: an unsaid group is refused", refused(state, "figure_1", with_(group = "stype == E")))
  ok("chat: an unasked withdrawal is refused",
     refused(state, "figure_1", with_(withdrawn = "yes", reason = "survey package vignette")))
  ok("chat: a typed SE may not be left out", refused(state, "figure_1", plain[names(plain) != "se"]))
  ok("chat: the plain figure is accepted", !refused(state, "figure_1", plain))
  say(state, "They used the jackknife with a finite population correction and weight pw, for stype E.")
  ok("chat: and the rest once the analyst says it",
     !refused(state, "figure_1", with_(variance_method = "jackknife", fpc_used = "yes", weight = "pw",
                                       group = "stype == E")))
  say(state, "Please withdraw it, I cannot explain it.")
  ok("chat: and a withdrawal the analyst asks for",
     !refused(state, "figure_1", with_(withdrawn = "yes", reason = "I cannot explain it")))
})

# --- other designs, checked against the survey package ----------------------------
api <- new.env()
utils::data("api", package = "survey", envir = api)
drive <- function(session, state, data, request, design, name, figures = list(figures_choice = "none exists")) {
  state$files <- c(state$files, stats::setNames(list(data), name))
  propose(state, c(list(data = name, report = "no technical report",
                        description = "A sample of California schools."), request))
  press(session)
  propose(state, design)
  press(session)
  propose(state, figures)
  press(session)
}
mean_request <- list(variable = "api00", stat = "mean")
same_as <- function(row, direct, scale = 1) {
  isTRUE(all.equal(row$estimate, unname(stats::coef(direct))[1])) &&
    isTRUE(all.equal(row$se, unname(as.numeric(survey::SE(direct)))[1]))
}

shiny::testServer(app, {
  session$flushReact()
  # The population size is named before the strata, as a user may.
  drive(session, state, api$apistrat, mean_request,
        list(weight = "pw", fpc = "fpc", strata = "stype", cluster = "none",
             counts = list(n_cases = "200", n_strata = "3"), sample_type = "probability"), "apistrat")
  direct <- survey::svymean(~api00, survey::svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc,
                                                      data = api$apistrat))
  ok("apistrat equals survey::svymean()", same_as(state$run$estimates, direct))
})

shiny::testServer(app, {
  session$flushReact()
  propose(state, list(report = "no technical report"))
  state$files <- c(state$files, list(apiclus2 = api$apiclus2))
  propose(state, c(list(data = "apiclus2", description = "A sample of California schools."), mean_request))
  press(session)
  propose(state, list(weight = "pw", strata = "none", cluster = "dnum", nest = "no", fpc = "fpc1",
                      counts = list(n_cases = "126", n_clusters = "40"), sample_type = "probability"))
  advice <- paste(set(state, "all_taken", "no"), collapse = " ")
  ok("answering 'no' says how to add the stage", grepl("cluster field", advice))
  ok("two population sizes before two stages are refused with the order to follow",
     grepl("add its column to the cluster field first", paste(set(state, "fpc", c("fpc1", "fpc2")), collapse = " ")))
  ok("the second stage can be added", length(set(state, "cluster", c("dnum", "snum"))) == 0)
  session$flushReact()
  ok("the population size is then asked again and the design cannot be approved",
     identical(field_slot(state, "fpc")$status, "empty") && !approval_ready(APP_FIELDS, state, "design"))
  propose(state, list(fpc = c("fpc1", "fpc2")))
  press(session)
  ok("two stages are approved", holds(state, "design"))
  propose(state, list(figures_choice = "none exists"))
  press(session)
  direct <- survey::svymean(~api00, survey::svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1 + fpc2,
                                                      data = api$apiclus2))
  ok("apiclus2 equals survey::svymean()", same_as(state$run$estimates, direct))
  ok("with a standard error of 30.099", round(state$run$estimates$se, 3) == 30.099)
})

apiclus1_design <- design_values
apiclus1_design$all_taken <- "yes"
apiclus1 <- survey::svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = api$apiclus1)

shiny::testServer(app, {
  session$flushReact()
  drive(session, state, api$apiclus1,
        list(variable = "sch.wide", stat = "proportion", event = "== Yes",
             domain = list(condition_one = "stype == E")), apiclus1_design, "clus1")
  direct <- survey::svymean(~I(as.numeric(sch.wide == "Yes")), subset(apiclus1, stype == "E"))
  ok("a proportion in a domain equals survey::svymean()", same_as(state$run$estimates, direct))
})

shiny::testServer(app, {
  session$flushReact()
  drive(session, state, api$apiclus1, c(mean_request, list(domain = list(condition_one = "stype == H"))),
        apiclus1_design, "clus1")
  session$setInputs(`tool-show_review` = TRUE)
  page <- html(output, "tool-result")
  direct <- survey::svymean(~api00, subset(apiclus1, stype == "H"))
  ok("a held row shows no number, box ticked or not",
     state$run$estimates$status == "held" && grepl("Held back", page) && !grepl("+/-", page, fixed = TRUE) &&
       !grepl(formatC(unname(stats::coef(direct)), format = "f", digits = 0), page, fixed = TRUE))
})

shiny::testServer(app, {
  session$flushReact()
  drive(session, state, api$apiclus1, list(variable = "api00", stat = "proportion", event = ">= 5000"),
        apiclus1_design, "clus1")
  session$setInputs(`tool-show_review` = FALSE)
  page <- html(output, "tool-result")
  ok("a review row shows no number before the box is ticked",
     state$run$estimates$status == "review" && !grepl("+/-", page, fixed = TRUE))
  session$setInputs(`tool-show_review` = TRUE)
  ok("and shows them after", grepl("+/-", html(output, "tool-result"), fixed = TRUE))
})

# --- several columns, and the statistic from each column's type --------------------
items <- api$apiclus1
answers <- c("Very" = 1, "Somewhat" = 2, "A little" = 3, "Not at all" = 4)
purrr::iwalk(c(item_a = 1L, item_b = 2L, item_c = 3L, item_d = 5L), function(step, name) {
  codes <- as.numeric((seq_len(nrow(items)) * step) %/% 3L %% 4L + 1L)
  items[[name]] <<- haven::labelled(codes, answers)
})
items$bin <- as.integer(items$awards == "Yes")
items_design <- survey::svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = items)
share <- function(column, code) {
  survey::svymean(stats::as.formula(paste0("~I(as.numeric(", column, " == ", code, "))")), items_design)
}
estimate_items <- function(session, state, variables, event = "every answer") {
  drive(session, state, items, list(variable = variables, stat = "by column type", event = event),
        apiclus1_design, "items")
  state$run$estimates
}

shiny::testServer(app, {
  session$flushReact()
  got <- estimate_items(session, state, c("item_a", "item_b", "item_c", "item_d"))
  requests <- fld_requests(state)
  ok("four columns of four answers give sixteen requests, numbered",
     length(requests) == 16L && identical(purrr::map_chr(requests, "id"), paste0("r", 1:16)) &&
       identical(requests[[1]]$event, list(op = "==", value = "Very")))
  ok("each share equals survey::svymean()", all(purrr::map_lgl(seq_along(requests), function(i) {
    r <- requests[[i]]
    same_as(got[got$request_id == r$id, ], share(r$variable, answers[[r$event$value]]))
  })))
  ok("the shares of one column sum to one",
     all(purrr::map_lgl(split(got$estimate, got$variable), function(x) isTRUE(all.equal(sum(x), 1)))))
  page <- html(output, "tool-result")
  ok("the result names every column and each row its answer",
     grepl("Estimates of item_a, item_b, item_c, item_d", page, fixed = TRUE) &&
       grepl("Share with item_d equal to Not at all", page, fixed = TRUE))
  set(state, "figures_choice", "I have published figures")
  session$flushReact()
  ok("a figure without its column is refused when there are several",
     grepl("which column", paste(set(state, "figure_1", vignette), collapse = " ")))
  ok("and without its answer under every answer",
     grepl("which answer", paste(set(state, "figure_1", list(estimate = "25.0", unit = "percent", source = "a test",
                                                             page = "1", variable = "item_b")), collapse = " ")))
})

shiny::testServer(app, {
  session$flushReact()
  got <- estimate_items(session, state, c("api00", "item_a"))
  ok("a mixed set gives a mean and a share of every answer",
     identical(got$stat, c("mean", rep("proportion", 4))) &&
       same_as(got[1, ], survey::svymean(~api00, items_design)) &&
       isTRUE(all.equal(sum(got$estimate[-1]), 1)))
})

shiny::testServer(app, {
  session$flushReact()
  got <- estimate_items(session, state, "bin")
  ok("every answer on a 0/1 column gives both shares",
     identical(got$label, c("Share with bin equal to 0", "Share with bin equal to 1")) &&
       same_as(got[1, ], share("bin", 0)) && same_as(got[2, ], share("bin", 1)))
})

shiny::testServer(app, {
  session$flushReact()
  propose(state, list(data = "api example (apiclus1)", variable = "sch.wide", stat = "proportion",
                      event = "== Yes"))
  press(session)
  ok("one column with an ordinary event gives the request it gave before",
     identical(fld_requests(state), list(list(id = "r1", variable = "sch.wide", stat = "proportion",
                                              event = list(op = "==", value = "Yes"), domain = list(),
                                              by = character(), label = "Share with sch.wide equal to Yes"))))
  set(state, "stat", "by column type")
  press(session)
  ok("and so does the statistic left to the column's type",
     identical(fld_requests(state)[[1]], fld_request(state)) && identical(fld_request(state)$stat, "proportion"))
  state$files <- c(state$files, list(named = data.frame(who = paste0("person", 1:20), x = 1:20)))
  set(state, "data", "named")
  session$flushReact()
  ok("a text identifier cannot be estimated",
     grepl("identifies records", paste(set(state, "variable", "who"), collapse = " ")))
  ok("a column of numbers is a mean by its type", identical(fld_column_stat(fld_data(state)$x), "mean"))
  set(state, "stat", "proportion")
  set(state, "variable", "x")
  ok("every answer is refused for a column with many answers",
     grepl("at most 12", paste(set(state, "event", "every answer"), collapse = " ")))
})

# --- the event of a proportion: honoured or refused, in both entry orders ----------
yes_no <- api$apiclus1
# awards, not sch.wide: there the effective n is below the actual n, so the cap of kg_interval() does not
# bind and svyciprop(method = "beta") is the same interval.
yes_no$bin <- as.integer(yes_no$awards == "Yes")
yes_no$flag <- yes_no$awards == "Yes"
yes_no_design <- survey::svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = yes_no)

start_yes_no <- function(session, state) {
  session$flushReact()
  state$files <- c(state$files, list(yesno = yes_no))
  propose(state, list(data = "yesno", report = "no technical report",
                      description = "A sample of California schools."))
}
finish <- function(session, state) {
  press(session)
  propose(state, apiclus1_design)
  press(session)
  propose(state, list(figures_choice = "none exists"))
  press(session)
}
orders <- list(
  "event before variable" = function(variable, event) list(stat = "proportion", event = event, variable = variable),
  "variable before event" = function(variable, event) list(variable = variable, stat = "proportion", event = event))
cases <- list(list(variable = "bin", event = "== 0", value = 0), list(variable = "bin", event = "== 1", value = 1),
              list(variable = "flag", event = "== FALSE", value = FALSE),
              list(variable = "flag", event = "== TRUE", value = TRUE))

purrr::iwalk(orders, function(order, order_name) {
  purrr::walk(cases, function(case) {
    shiny::testServer(app, {
      start_yes_no(session, state)
      propose(state, order(case$variable, case$event))
      summary_rows <- approval_rows(APP_FIELDS, state, "request", est_summary)
      finish(session, state)
      what <- paste(case$variable, "equal to", sub("== ", "", case$event))
      hit <- stats::as.formula(paste0("~I(as.numeric(", case$variable, " == ", case$value, "))"))
      direct <- survey::svymean(hit, yes_no_design)
      interval <- survey::svyciprop(hit, yes_no_design, method = "beta")
      got <- state$run$estimates
      name <- paste0(order_name, ", ", case$variable, " ", case$event, ": ")
      ok(paste0(name, "estimate and SE equal survey::svymean()"), same_as(got, direct))
      ok(paste0(name, "estimate and interval equal survey::svyciprop()"),
         isTRUE(all.equal(got$estimate, as.numeric(interval)[1])) &&
           isTRUE(all.equal(c(got$ci_low, got$ci_high), as.numeric(attr(interval, "ci")))))
      ok(paste0(name, "Approve, the result row and the page name the event"),
         identical(summary_rows$value[summary_rows$id %in% "event"], paste("waiting for your Approve:", case$event)) &&
           identical(got$label, paste("Share with", what)) &&
           grepl(paste("Share with", what), html(output, "tool-result"), fixed = TRUE))
      request <- fld_request(state)
      sentence <- estrep_request(new.env(), request, got, fld_data(state))
      ok(paste0(name, "the report's sentence names it"),
         identical(paste(sentence, collapse = ""), paste0("Share of cases with ", what, ".")))
    })
  })
})

shiny::testServer(app, {
  start_yes_no(session, state)
  propose(state, list(variable = "bin", stat = "proportion"))
  press(session)
  ok("a proportion of a 0/1 column is not approved without its event",
     !holds(state, "request") && !approval_ready(APP_FIELDS, state, "request"))
  ok("variable first: an event that does not fit a 0/1 column is refused in words",
     length(set(state, "event", "== Yes")) > 0 && grepl("0 or 1", paste(set(state, "event", "== 2"), collapse = " ")))
})

purrr::walk(c("== Yes", "== 2"), function(event) {
  shiny::testServer(app, {
    start_yes_no(session, state)
    propose(state, list(stat = "proportion", event = event, variable = "bin"))
    press(session)
    ok(paste("event first: Approve refuses the event", event, "for a 0/1 column"),
       !holds(state, "request") && is.null(state$run))
  })
})

shiny::testServer(app, {
  start_yes_no(session, state)
  propose(state, list(variable = "sch.wide", stat = "proportion", event = "== No"))
  finish(session, state)
  propose(state, list(variable = "bin"))
  press(session)
  ok("an event left over from another column gives no estimate, and R says why",
     is.null(state$run$estimates) && grepl("A condition does not fit its column", state$run$problem, fixed = TRUE))
})

# A request with no event, as code outside the app may make one, still names what it counted.
local({
  request <- list(id = "r1", variable = "bin", stat = "proportion", event = NULL, domain = list(), by = character())
  decl <- decl_new(sampling = "probability", weight = "pw", strata = character(), cluster = "dnum",
                   nest = FALSE, fpc = "fpc", variance_method = "taylor_fpc", documented = list(),
                   answers = list(all_taken = "yes"), evidence = list(all_taken = "user"))
  row <- estimate_request(yes_no, decl, request)
  ok("with no event and no label, the row and the report say 'equal to 1'",
     identical(row$label, "Share with bin equal to 1") &&
       identical(paste(estrep_request(new.env(), request, row, yes_no), collapse = ""),
                 "Share of cases with bin equal to 1."))
})

# A failed comparison names the event too.
shiny::testServer(app, {
  start_yes_no(session, state)
  propose(state, list(variable = "bin", stat = "proportion", event = "== 0"))
  press(session)
  propose(state, apiclus1_design)
  press(session)
  propose(state, list(figures_choice = "I have published figures",
                      figure_1 = list(estimate = "99.0", unit = "percent", source = "a test", page = "1")))
  press(session)
  ok("a failed comparison shows no estimate and names the event",
     attr(state$run$match, "status") == "failed" && is.null(state$run$estimates) &&
       grepl("Share with bin equal to 0", html(output, "tool-result"), fixed = TRUE) &&
       identical(attr(state$run$match, "figures")$request[[1]]$label, "Share with bin equal to 0"))
})

shiny::testServer(app, {
  start_yes_no(session, state)
  propose(state, list(stat = "proportion", event = "== 0", variable = "api00"))
  set(state, "stat", "mean")
  session$flushReact()
  ok("event then mean: the event is removed, not kept unused",
     identical(field_slot(state, "event")$status, "empty"))
  ok("mean then event: refused", length(set(state, "event", "== 0")) > 0)
})

# A figure with a standard error and no estimate is refused, not dropped.
shiny::testServer(app, {
  session$flushReact()
  approve_request(state, session)
  approve_design(state, session)
  propose(state, list(figures_choice = "I have published figures"))
  do.call(session$setInputs, stats::setNames(as.list(c("", "23.542", "no")),
                                             paste0("tool-figure_1_", c("estimate", "se", "withdrawn"))))
  session$setInputs(`tool-set_figure_1` = 1)
  press(session)
  ok("a standard error with no estimate sets no figure and approves nothing",
     identical(field_slot(state, "figure_1")$status, "empty") && !holds(state, "figures"))
})

nhanes <- Sys.getenv("EST_NHANES",
  "D:/repos/UMD_JPSM_coursework/complex_sample_data_SURV701/final/nhanes_2015_2016.sas7bdat")
if (file.exists(nhanes)) {
  shiny::testServer(app, {
    session$flushReact()
    drive(session, state, survey_read(nhanes),
          list(variable = "LBXTC", stat = "proportion", event = ">= 240",
               domain = list(condition_one = "RIDAGEYR >= 20", condition_two = "RIDAGEYR <= 39")),
          list(weight = "WTMEC2YR", strata = "SDMVSTRA", cluster = "SDMVPSU", nest = "yes", fpc = "none",
               counts = list(n_cases = "9544", n_strata = "15", n_clusters = "30"),
               sample_type = "probability"), "nhanes",
          list(figures_choice = "I have published figures",
               figure_1 = list(estimate = "7.9", se = "0.77", unit = "percent", source = "NCHS Data Brief 290",
                               page = "1")))
    ok("NHANES 7.9 (0.77) is matched through the app",
       attr(state$run$match, "status") == "matched" && grepl("7.886", html(output, "tool-result"), fixed = TRUE))
  })
} else {
  cat("SKIPPED: no NHANES file\n")
}

# --- the gate on what is typed in the side chat ------------------------------------
# The app's own chat, with the model's call replaced by a script, so app.R's gate = is what runs.
shiny::testServer(app, {
  session$flushReact()
  prompts <- character(0)
  live <- llm_json
  assign("llm_json", function(prompt, ...) {
    prompts <<- c(prompts, prompt)
    list(type = "explain", text = "Noted.")
  }, envir = globalenv())
  state$key_ok <- TRUE
  typed <- function(text) {
    session$setInputs(`chat-chat_user_input` = text)
    mine <- purrr::keep(state$chat_log, function(m) identical(m$who, "you"))
    list(entry = utils::tail(mine, 1L)[[1]], prompt = utils::tail(prompts, 1L))
  }
  x <- typed("Pilot, case 1234567.")
  ok("with no data file, a run of seven digits is removed and a word is kept",
     identical(x$entry$text, "Pilot, case [removed].") && !grepl("1234567", x$prompt, fixed = TRUE))
  propose(state, request_values)
  session$flushReact()
  data <- fld_example_data()
  school <- data$sname[[1]]
  district <- data$dname[[1]]
  x <- typed(paste0("The county is ", data$cname[[1]], " for ", school, " in ", district, ", case 1234567."))
  ok("with a data file, values of text and identifier columns and a long number reach the model as [removed]",
     identical(x$entry$text, "The county is [removed] for [removed] in [removed], case [removed].") &&
       grepl(x$entry$text, x$prompt, fixed = TRUE) &&
       !any(purrr::map_lgl(c(data$cname[[1]], school, district, "1234567"), grepl, x = x$prompt, fixed = TRUE)))
  ok("R says so, on the analyst's own entry", identical(x$entry$note, CHAT_GATED_NOTE) &&
       identical(x$entry$shown, md_text(CHAT_GATED_NOTE)))
  x <- typed(paste("Keep cname", data$cname[[1]], "and sname", school))
  ok("a line naming two columns keeps the category of one and not the names in the other, which identify",
     grepl(paste("Keep cname", data$cname[[1]], "and sname"), x$entry$text, fixed = TRUE) &&
       !grepl(school, x$entry$text, fixed = TRUE) && !grepl(school, x$prompt, fixed = TRUE))
  x <- typed("Is api00 the right column, or cname?")
  ok("column names are kept, with no note",
     identical(x$entry$text, "Is api00 the right column, or cname?") && is.null(x$entry$note))
  weight <- sprintf("%.7g", data$pw[[1]])
  before <- typed(paste("One row holds", weight))$entry$text
  set(state, "weight", "pw")
  after <- typed(paste("One row holds", weight))$entry$text
  ok("a value of the named weight column is removed once it is named",
     identical(before, paste("One row holds", weight)) && identical(after, "One row holds [removed]"))
  set(state, "by", "cname")
  x <- typed(paste("Only", data$cname[[1]]))
  ok("the category labels of a column asked about are kept",
     identical(x$entry$text, paste("Only", data$cname[[1]])))
  set(state, "description", paste0("Pilot; the case of ", school, " number 1234567, was dropped."))
  x <- typed("What next?")
  ok("a school name and a long number typed on a card are not in the prompt",
     grepl("Pilot; the case of [removed] number [removed], was dropped.", x$prompt, fixed = TRUE) &&
       !grepl(school, x$prompt, fixed = TRUE) && !grepl("1234567", x$prompt, fixed = TRUE))
  assign("llm_json", live, envir = globalenv())
})

# Ordinary answers must get through, on the built-in example and on a file with a row number and
# text columns whose values are words people answer with.
shiny::testServer(app, {
  session$flushReact()
  live <- llm_json
  reply <- list(type = "explain", text = "Noted.")
  assign("llm_json", function(prompt, ...) reply, envir = globalenv())
  state$key_ok <- TRUE
  typed <- function(text) {
    session$setInputs(`chat-chat_user_input` = text)
    mine <- purrr::keep(state$chat_log, function(m) identical(m$who, "you"))
    utils::tail(mine, 1L)[[1]]
  }
  kept <- function(texts) all(purrr::map_lgl(texts, function(text) {
    entry <- typed(text)
    identical(entry$text, text) && is.null(entry$note)
  }))
  answers <- c("none", "mean", "not stated", "yes", "no", "The survey was done in 2016.", "It has 6000 cases.")
  propose(state, request_values)
  session$flushReact()
  ok("on the built-in example, ordinary answers, a year and a case count get through", kept(answers))
  reply <- list(type = "set", text = "Proposed.", field = "counts", value = list(n_cases = "1023"))
  entry <- typed("The documents say 1023 cases.")
  ok("a documented count that is also a value of an identifier column gets through, and is accepted",
     identical(entry$text, "The documents say 1023 cases.") && 1023 %in% fld_data(state)$snum &&
       identical(field_slot(state, "counts")$status, "proposed") && identical(field_slot(state, "counts")$value$n_cases, "1023"))
  reply <- list(type = "explain", text = "Noted.")
  state$files$rows <- data.frame(id = 1:6000,
                                 region = rep(c("North", "South", "None"), 2000),
                                 sex = rep(c("Male", "Female"), 3000),
                                 answer = rep(c("Yes", "No", "Not stated", "Mean"), 1500))
  set(state, "data", "rows")
  session$flushReact()
  ok("and on a file with a row number and text categories",
     kept(c(answers, "The published mean is 4512 with standard error 23.5.")))
  entry <- typed("Only region == North, case 1234567.")
  ok("a category is kept on a line that names its column; a run of seven digits is still removed",
     identical(entry$text, "Only region == North, case [removed]."))
  entry <- typed("Only the North ones.\nWhat is in region and sex?")
  ok("a category on a line that does not name its column is removed",
     identical(entry$text, "Only the [removed] ones.\nWhat is in region and sex?"))
  set(state, "cluster", "region")
  ok("and so is a category of a column named as the cluster",
     identical(typed("Only region == North")$text, "Only region == [removed]"))
  labelled <- state$files$rows
  attr(labelled$sex, "label") <- "What is your sex?"
  state$files$rows <- labelled
  ok("the interviewer is told a column's label, the question asked, and no category of it",
     grepl("- sex (label: What is your sex?): ", tool_facts(state), fixed = TRUE) &&
       !grepl("Female", tool_facts(state), fixed = TRUE))
  ok("the gate gives one string for each it was given, an empty one too",
     identical(role_chat_gate(c("", "sex Male\nFemale", "Male"), state), c("", "sex Male\n[removed]", "[removed]")))
  assign("llm_json", live, envir = globalenv())
})

cat("All checks passed.\n")

# test_write.R: Write questions end to end with a scripted team. No model and no network.
# Run from inside QuestionR/: Rscript --no-init-file tests/test_write.R
source("tests/load.R")
source("tests/scripted_chat.R")
source("tests/write_fixtures.R")

form <- list(task = "attitudinal", research_question = "Trust in local services", construct = "Trust in the town council",
             population = "Adults in [town]", country = "[country]", modes = c("web", "telephone"), n_items = 3L)
f <- clean_form(form)

# The team's answers in turn, by role.
team_of <- function(postdoc = list(), faculty = list(), format = "anthropic") {
  left <- new.env()
  left$postdoc <- postdoc
  left$faculty <- faculty
  scripted_team(function(role, text) {
    out <- left[[role]][[1]]
    left[[role]] <- if (length(left[[role]]) > 1L) left[[role]][-1] else left[[role]]
    out
  }, format = format)
}
run <- function(t, ..., message = NULL) {
  llm_clear_counters(llm_session_id())
  steps <- character(0)
  w <- t$run(run_write(form, t$make_chat, message = message, progress = function(s) steps <<- c(steps, s)))
  c(w, list(steps = steps))
}
revised <- local({ d <- draft_reply(3); d$items[[2]]$stem <- "How much do you trust [council] on 2, revised?"; d })
status <- function(w) purrr::map_chr(w$calls, "status")
labels <- function(w) purrr::map_chr(w$calls, "label")

purrr::walk(c("anthropic", "openai"), function(format) {
  label <- function(x) paste0(format, ": ", x)

  t <- team_of(list(draft_reply(3)), list(approve_reply(3)), format)
  w <- run(t)
  ok(label("approve: the postdoc drafts, the faculty reviewer edits, four requests"),
     identical(w$verdict$outcome, "agreed") && identical(labels(w), c("postdoc draft", "faculty check")) &&
       t$used == 4L && sum(purrr::map_dbl(w$calls, "requests")) == 4 && identical(t$roles, c("postdoc", "faculty")) &&
       identical(final_reply(w)$items[[2]]$changes, "Named both sides of trust.") && length(w$refine$checks) > 10L)
  ok(label("each chat has its own ceiling and only the skill tool, and loaded the skills of its job"),
     identical(t$ceilings, unname(LLM_MAX_TOKENS[c("draft", "refine")])) && identical(t$tools(1), "btw_tool_skill") &&
       setequal(w$calls[[1]]$skills, unlist(skills_for(f, "postdoc"))) &&
       setequal(w$calls[[2]]$skills, unlist(skills_for(f, "faculty"))))
  ok(label("the page is told each step"),
     identical(w$steps, c("The postdoc is drafting the items", "The faculty reviewer is checking the draft")))
  ok(label("the postdoc's message opens with the analyst's, then names its skills, then the draft's tail"),
     startsWith(t$asked[[1]]$text, paste0(assemble_message(f), "\n\nSKILLS\n")) &&
       grepl("REPLY FORMAT\nReturn one JSON object", t$asked[[1]]$text, fixed = TRUE))
  ok(label("the faculty reviewer gets the brief, the draft and the CHECKLIST, not the analyst's text when it is unedited"),
     grepl("Brief:\nResearch question: Trust in local services", t$asked[[2]]$text, fixed = TRUE) &&
       grepl("\nDRAFT\n{", t$asked[[2]]$text, fixed = TRUE) && grepl("\nCHECKLIST\n", t$asked[[2]]$text, fixed = TRUE) &&
       !grepl("THE ANALYST'S TEXT", t$asked[[2]]$text, fixed = TRUE))

  t <- team_of(list(draft_reply(3), revised), list(revise_reply(2L), approve_reply(3)), format)
  w <- run(t)
  ok(label("revise then approve: one revision, six requests"),
     identical(w$verdict$outcome, "revised") && t$used == 6L &&
       identical(labels(w), c("postdoc draft", "faculty check", "postdoc revision", "faculty second check")) &&
       all(status(w) == "ok") && identical(final_reply(w)$items[[2]]$changes, "Named both sides of trust.") &&
       length(w$verdict$issues) == 0L && length(w$steps) == 4L)
  ok(label("the objection goes back to the same postdoc chat, the revision to the same faculty chat"),
     identical(t$roles, c("postdoc", "faculty")) &&
       grepl("- item 2: It measures satisfaction, not trust.", t$asked[[3]]$text, fixed = TRUE) &&
       grepl("on 2, revised?", t$asked[[4]]$text, fixed = TRUE) &&
       grepl("Edit the draft below", t$text(6L), fixed = TRUE) && grepl("The postdoc revised the draft", t$text(6L), fixed = TRUE) &&
       grepl("Task: Write exactly 3", t$text(5L), fixed = TRUE) && grepl("does not accept the draft", t$text(5L), fixed = TRUE))

  t <- team_of(list(draft_reply(3), revised), list(revise_reply(2L), revise_reply(3L, "Still not about trust.")), format)
  w <- run(t)
  ok(label("revise twice: it stops there, the last draft is shown as not edited, with the objection by its item"),
     identical(w$verdict$outcome, "disagreed") && t$used == 6L && is.null(w$refine) &&
       identical(final_reply(w)$items[[2]]$stem, "How much do you trust [council] on 2, revised?") &&
       identical(objections_of(w$verdict), list(`3` = "The faculty reviewer does not agree: Still not about trust.")))

  t <- team_of(list(draft_reply(3)), list(say("No."), say("No."), say("No.")), format)
  w <- run(t)
  ok(label("a reply that is never a verdict: no verdict, the draft is shown, and it is not an approval"),
     identical(w$verdict$outcome, "none") && is.null(w$refine) && identical(final_reply(w), w$draft$reply) &&
       grepl("gave no verdict. This is not an approval.", verdict_line(w$verdict), fixed = TRUE) &&
       w$calls[[2]]$attempts == 3L)

  t <- team_of(list(say_status(401)), list(approve_reply(3)), format)
  w <- run(t)
  ok(label("the draft fails: the error, and the faculty reviewer is not called"),
     identical(w$draft$status, "failed") && grepl("HTTP 401", w$draft$error, fixed = TRUE) && is.null(w$verdict) &&
       identical(t$roles, "postdoc") && t$used == 2L)

  t <- team_of(list(draft_reply(3)), list(say_status(401)), format)
  w <- run(t)
  ok(label("the faculty call fails: no verdict, with why, and the postdoc's draft is shown"),
     identical(w$verdict$outcome, "none") && grepl("HTTP 401", verdict_line(w$verdict), fixed = TRUE) &&
       identical(w$draft$status, "ok"))

  t <- team_of(list(draft_reply(3), say_status(401)), list(revise_reply(2L)), format)
  w <- run(t)
  ok(label("the revision fails: the first draft stays, with the objection"),
     identical(w$verdict$outcome, "disagreed") && identical(w$draft$reply$items[[2]]$stem, "How much do you trust [council] on 2?") &&
       names(objections_of(w$verdict)) == "2" && grepl("revision did not come back", w$verdict$why, fixed = TRUE) &&
       length(w$calls) == 3L)

  t <- team_of(list(draft_reply(3), revised), list(revise_reply(2L), say_status(401)), format)
  w <- run(t)
  ok(label("the second check fails: the revised draft is shown, with no verdict"),
     identical(w$verdict$outcome, "none") && grepl("revised", w$draft$reply$items[[2]]$stem) && is.null(w$refine))
  ok(label("and the first check's objections are shown with the no verdict line, as about the first draft"),
     grepl("gave no verdict. This is not an approval.", verdict_line(w$verdict), fixed = TRUE) &&
       grepl("objected to in the first draft", verdict_line(w$verdict), fixed = TRUE) &&
       names(objections_of(w$verdict)) == "2" &&
       startsWith(objections_of(w$verdict)[["2"]], "The faculty reviewer objected to the first draft: "))
})

t <- team_of(list(draft_reply(3)), list(approve_reply(3)))
w <- run(t, message = paste(assemble_message(f), "Be extra careful."))
ok("an edited text reaches the postdoc as it is, and the faculty reviewer is shown it",
   startsWith(t$asked[[1]]$text, paste0(assemble_message(f), " Be extra careful.")) &&
     grepl("THE ANALYST'S TEXT, as the drafter was told\n", t$asked[[2]]$text, fixed = TRUE) &&
     grepl("Be extra careful.", t$asked[[2]]$text, fixed = TRUE))
w <- run_write(form, make_chat_live(role_models(APP_LLM), key = ""))
ok("with no key the draft fails, saying so, and nothing is sent",
   identical(w$draft$status, "failed") && grepl("no key", w$draft$error) && is.null(w$verdict))
ok("a form that cannot make a prompt is a failed draft",
   grepl("number of items", run_write(utils::modifyList(form, list(n_items = 0)), NULL)$draft$error))

# ---- the faculty reviewer's reply --------------------------------------------------------
v <- function(o) tryCatch({ faculty_write_validator(3L)(o); "ok" }, error = conditionMessage)
ok("approve needs no issue and an edited set of the right number; revise needs issues and no edited set",
   v(approve_reply(3)) == "ok" && v(revise_reply()) == "ok" &&
     grepl("empty list of issues", v(replace(approve_reply(3), "issues", list(revise_reply()$issues)))) &&
     grepl("edited set in 'edited'", v(list(decision = "approve", issues = list(), edited = NULL))) &&
     grepl("asked for", v(approve_reply(2))) && grepl("at least one issue", v(list(decision = "revise", issues = list(), edited = NULL))) &&
     grepl("'edited' null", v(replace(revise_reply(), "edited", list(refine_reply())))) &&
     grepl("approve or revise", v(list(decision = "maybe", issues = list()))) &&
     grepl("from 1 to 3", v(revise_reply(4L))) && grepl("from 1 to 3", v(revise_reply(0L))) &&
     grepl("more than 30 words", v(revise_reply(1L, paste(rep("w", 31), collapse = " ")))))
ok("no verdict line calls a question fine or the tool a pretest",
   !any(grepl("\\bfine\\b|tested", c(VERDICT_LINES, WRITE_NOTICE, WRITE_NOTICE_UNEDITED))) &&
     all(grepl("Not a pretest.", c(WRITE_NOTICE, WRITE_NOTICE_UNEDITED), fixed = TRUE)))

done()

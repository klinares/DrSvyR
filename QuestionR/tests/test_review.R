# test_review.R: a review end to end with a scripted team. No model and no network.
# Run from inside QuestionR/: Rscript --no-init-file tests/test_review.R
source("tests/load.R")
source("tests/scripted_chat.R")
source("tests/review_fixtures.R")

long_q <- paste(readLines("tests/review_long_questionnaire.txt", warn = FALSE), collapse = "\n")
form <- function(questionnaire = long_q) list(task = "evaluate", research_question = "Energy use", population = "Adults",
                                              modes = "web", questionnaire = questionnaire)
two_q <- "Q1. Do you work and study?\nYes / No\n\nQ1. Do you own a car?\nYes / No"

run <- function(t, fm = form(), message = NULL) {
  llm_clear_counters(llm_session_id())
  steps <- character(0)
  rv <- t$run(run_review(fm, t$make_chat, message = message, progress = function(s) steps <<- c(steps, s)))
  c(rv, list(steps = steps))
}
issue <- function(question, kind = "false_flag", check = "one_thing", quote = "", problem = "The flag does not hold.")
  list(question = question, kind = kind, check = check, quote = quote, problem = problem)
# A faculty reviewer that answers its turns in order with the decisions given: a list of issues (an
#   empty one approves), or a reply made by say() and the rest.
reviewer <- function(...) {
  left <- new.env()
  left$turns <- list(...)
  function(text) {
    now <- left$turns[[1]]
    if (length(left$turns) > 1L) left$turns <- left$turns[-1]
    if (inherits(now, "scripted_reply")) return(now)
    list(decision = if (length(now)) "revise" else "approve", checked = checked_of(text), issues = now)
  }
}
# The postdoc on a revision: the questions under [n] in the message, each with a new summary.
revising <- function(text) {
  if (grepl("does not accept part of your review", text, fixed = TRUE)) {
    if (grepl("Reply with the \"instrument\" object only", text, fixed = TRUE)) return(list(instrument = list()))
    at <- as.integer(gsub("[^0-9]", "", regmatches(text, gregexpr("(?m)^\\[[0-9]+\\]", text, perl = TRUE))[[1]]))
    return(list(items = purrr::map(at, function(p) list(id = paste0("Q", p), flags = list(), summary = paste("Revised", p), rewrite = NULL))))
  }
  review_answer(text)
}
summaries <- function(rv) purrr::map_chr(shape_review(rv)$questions, "summary")
labels <- function(rv) purrr::map_chr(rv$calls, "label")
requests <- function(rv) sum(purrr::map_dbl(rv$calls, "requests"))

purrr::walk(c("anthropic", "openai"), function(format) {
  label <- function(x) paste0(format, ": ", x)

  t <- review_team(format = format)
  rv <- run(t)
  ok(label("approve: thirty questions take twelve requests and the verdict is agreed"),
     identical(rv$verdict$outcome, "agreed") && t$used == 12L && requests(rv) == 12 && identical(rv$status, "ok") &&
       identical(rv$steps, c("The postdoc is reviewing parts 1 to 4 of 4", "The postdoc is reviewing the questionnaire as a whole",
                             "The faculty reviewer is checking the review")))
  faculty_text <- t$asked[[6]]$text
  ok(label("the faculty reviewer sees every question, the flags with whether the quote was found, the points and the CHECKLIST"),
     identical(unlist(checked_of(faculty_text)), 1:30) && grepl("\"quote_found\": false", faculty_text, fixed = TRUE) &&
       grepl("THE REVIEW OF THE QUESTIONNAIRE AS A WHOLE", faculty_text, fixed = TRUE) &&
       grepl("\ncontext_and_order: ", faculty_text, fixed = TRUE) && grepl("\none_thing: ", faculty_text, fixed = TRUE) &&
       setequal(rv$calls[[6]]$skills, unlist(rv$calls[[1]]$skills)))

  # Each kind of objection, on questions of two parts and on the whole.
  objections <- list(issue(11, "false_flag"), issue(13, "missed_fault", quote = "Please answer even if you rent"),
                     issue(12, "wrong_level"), issue(20, "bad_rewrite"), issue(0, "missed_fault", "context_and_order"))
  t <- review_team(revising, reviewer(objections, list()), format = format)
  rv <- run(t)
  asked <- purrr::map_chr(t$asked, "text")
  ok(label("revise then approve: only the parts objected to go back, in their own chats, and the reviewer looks once more"),
     identical(rv$verdict$outcome, "revised") && length(t$chats) == 6L &&
       identical(labels(rv)[7:10], c("part 2 of 4, revision", "part 3 of 4, revision", "whole questionnaire, revision", "faculty second check")) &&
       requests(rv) == 16 && t$used == 16L)
  ok(label("only the questions named change, by position, and the whole-questionnaire points are replaced"),
     identical(summaries(rv)[c(11, 12, 13, 20)], paste("Revised", c(11, 12, 13, 20))) &&
       identical(summaries(rv)[14], "Summary of Q14") && !length(shape_review(rv)$instrument) &&
       length(shape_review(rv)$questions[[14]]$flags) == 1L)
  ok(label("each objection reaches the postdoc with its question, and the second check is of what changed only"),
     grepl("- missed_fault, check one_thing, \"Please answer even if you rent\": The flag does not hold.", asked[[7]], fixed = TRUE) &&
       grepl("[11] Q11.", asked[[7]], fixed = TRUE) && !grepl("[14]", asked[[7]], fixed = TRUE) && !grepl("SKILLS", asked[[7]], fixed = TRUE) &&
       identical(unlist(checked_of(asked[[10]])), c(11L, 12L, 13L, 20L)))

  everywhere <- list(issue(1), issue(9), issue(17), issue(25), issue(0))
  t <- review_team(revising, reviewer(everywhere, list()), format = format)
  rv <- run(t)
  ok(label("a revision of every part takes eighteen requests"), t$used == 18L && requests(rv) == 18 && rv$verdict$outcome == "revised")

  t <- review_team(revising, reviewer(list(issue(1)), list(issue(1, problem = "Still wrong."))), format = format)
  rv <- run(t)
  ok(label("still revise at the end: the result stays with each objection beside its question"),
     identical(rv$verdict$outcome, "disagreed") && summaries(rv)[[1]] == "Revised 1" &&
       identical(objections_of(rv$verdict), list(`1` = "The faculty reviewer does not agree: Still wrong.")) &&
       grepl("does not agree with all of this review", verdict_line(rv$verdict), fixed = TRUE))

  # Repeated labels: two questions both called Q1 are told apart by position.
  t <- review_team(function(text) if (grepl("does not accept", text, fixed = TRUE)) revising(text) else
    if (grepl("Reply with the \"instrument\" object only", text, fixed = TRUE)) list(instrument = list()) else
      list(items = list(fake_item("Q1"), fake_item("Q1"))), reviewer(list(issue(2)), list()), format = format)
  rv <- run(t, form(two_q))
  ok(label("repeated labels: the objection goes to the question at its position"),
     identical(purrr::map_chr(shape_review(rv)$questions, "id"), c("Q1", "Q1")) && identical(summaries(rv), c("", "Revised 2")))

  # The failure table.
  part_fails <- function(text) if (grepl("part 1 of 4", text, fixed = TRUE)) say_status(401) else review_answer(text)
  t <- review_team(part_fails, format = format)
  rv <- run(t)
  ok(label("a part fails: its questions are not reviewed and the faculty reviewer checks the rest"),
     identical(rv$status, "partial") && !shape_review(rv)$questions[[1]]$reviewed && identical(rv$verdict$outcome, "agreed") &&
       identical(unlist(checked_of(t$asked[[length(t$asked)]]$text)), 9:30))
  t <- review_team(function(text) say_status(401), format = format)
  rv <- run(t)
  ok(label("all parts fail: the error, and the faculty reviewer is not called"),
     identical(rv$status, "failed") && grepl("HTTP 401", rv$error, fixed = TRUE) && is.null(rv$verdict) && !"faculty" %in% t$roles)
  t <- review_team(faculty = reviewer(say_status(401)), format = format)
  rv <- run(t)
  ok(label("the faculty call fails: no verdict, not an approval, and the postdoc's work is shown"),
     identical(rv$verdict$outcome, "none") && grepl("gave no verdict. This is not an approval.", verdict_line(rv$verdict), fixed = TRUE) &&
       grepl("HTTP 401", rv$verdict$why, fixed = TRUE) && identical(rv$status, "ok") && summaries(rv)[[11]] == "Summary of Q11")
  t <- review_team(faculty = reviewer(say("Looks good.")), format = format)
  rv <- run(t)
  ok(label("a faculty reply that is refused three times: no verdict"),
     identical(rv$verdict$outcome, "none") && rv$calls[[6]]$attempts == 3L)
  t <- review_team(function(text) if (grepl("does not accept", text, fixed = TRUE)) say_status(401) else review_answer(text),
                   reviewer(list(issue(11))), format = format)
  rv <- run(t)
  ok(label("the revision fails: the earlier version stays, with the objection, and no second check"),
     identical(rv$verdict$outcome, "disagreed") && summaries(rv)[[11]] == "Summary of Q11" &&
       grepl("revision did not come back", rv$verdict$why, fixed = TRUE) && names(objections_of(rv$verdict)) == "11" &&
       !"faculty second check" %in% labels(rv))
  t <- review_team(function(text) if (grepl("does not accept", text, fixed = TRUE) && grepl("[11] ", text, fixed = TRUE)) say_status(401)
                   else revising(text), reviewer(list(issue(11), issue(1)), list()), format = format)
  rv <- run(t)
  ok(label("one of two revisions fails: the other is merged and checked, and the failed one keeps its objection"),
     identical(rv$verdict$outcome, "disagreed") && summaries(rv)[[1]] == "Revised 1" && summaries(rv)[[11]] == "Summary of Q11" &&
       names(objections_of(rv$verdict)) == "11" && "faculty second check" %in% labels(rv))
  t <- review_team(revising, reviewer(list(issue(11)), say_status(401)), format = format)
  rv <- run(t)
  ok(label("the second check fails: the revised review is shown with no verdict and the first objections"),
     identical(rv$verdict$outcome, "none") && summaries(rv)[[11]] == "Revised 11" &&
       startsWith(objections_of(rv$verdict)[["11"]], "The faculty reviewer objected to the first review: ") &&
       grepl("beside each question", verdict_line(rv$verdict), fixed = TRUE))

  # Running a part again, then a new faculty look.
  base <- run(review_team(part_fails, format = format))
  t <- review_team(format = format)
  llm_clear_counters(llm_session_id())
  again <- t$run(rerun_review_part(form(), t$make_chat, base, 1L))
  ok(label("a part run again takes four requests, and the faculty reviewer looks at all of it again"),
     t$used == 4L && again$status == "ok" && again$verdict$outcome == "agreed" &&
       identical(unlist(checked_of(t$asked[[2]]$text)), 1:30) && length(again$calls) == length(base$calls) + 2L)
  t <- review_team(revising, reviewer(list(issue(1)), list()), format = format)
  llm_clear_counters(llm_session_id())
  again <- t$run(rerun_review_part(form(), t$make_chat, base, 1L))
  ok(label("and six with a revision of that part, in the same chat"),
     t$used == 6L && again$verdict$outcome == "revised" && length(t$chats) == 2L)
  t <- review_team(revising, reviewer(list(issue(20)), list()), format = format)
  llm_clear_counters(llm_session_id())
  again <- t$run(rerun_review_part(form(), t$make_chat, base, 1L))
  ok(label("a revision of a part that was not run again is asked in a new chat that loads its skills"),
     t$used == 7L && again$verdict$outcome == "revised" && summaries(again)[[20]] == "Revised 20" && length(t$chats) == 3L &&
       grepl("SKILLS", t$asked[[3]]$text, fixed = TRUE))
})

# ---- the faculty reviewer's reply --------------------------------------------------------
texts <- c(`1` = "Q1. Do you work and study?", `2` = "Q2. Do you own a car?")
v <- function(o, positions = 1:2, whole = TRUE)
  tryCatch({ faculty_review_validator(positions, c("one_thing", "context_and_order"), texts, whole)(o); "ok" }, error = conditionMessage)
rev <- function(...) list(decision = "revise", checked = list(1, 2), issues = list(issue(...)))
yes <- list(decision = "approve", checked = list(2, 1), issues = list())
ok("approve with no issue, and revise with issues of each kind, pass",
   v(yes) == "ok" && all(purrr::map_chr(ISSUE_KINDS, function(k) v(rev(1, k, quote = "work and study"))) == "ok") &&
     v(rev(0, "missed_fault", "context_and_order")) == "ok" &&
     v(list(decision = "approve", checked = list(), issues = list()), integer(0)) == "ok")
ok("the reply must list each position sent once",
   grepl("'checked'", v(replace(yes, "checked", list(list(1))))) && grepl("'checked'", v(replace(yes, "checked", list(list(1, 1, 2))))) &&
     grepl("'checked'", v(replace(yes, "checked", list(list(1, 2, 3))))) && grepl("'checked'", v(yes["decision"])))
ok("approve goes with no issue, revise with at least one, and the decision is one of the two",
   grepl("empty list", v(replace(yes, "issues", list(list(issue(1)))))) &&
     grepl("at least one", v(list(decision = "revise", checked = list(1, 2), issues = list()))) &&
     grepl("approve or revise", v(replace(yes, "decision", "maybe"))))
ok("an issue names a question sent, a kind, a check on the CHECKLIST and a problem of at most 30 words",
   grepl("by its position", v(rev(3))) && grepl("by its position", v(rev(0), whole = FALSE)) && grepl("kind", v(rev(1, "other"))) &&
     grepl("CHECKLIST", v(rev(1, check = "made_up"))) && grepl("no problem", v(rev(1, problem = ""))) &&
     grepl("more than 30 words", v(rev(1, problem = paste(rep("w", 31), collapse = " ")))))
ok("a missed_fault quotes words that are in the question",
   grepl("not in the question", v(rev(2, "missed_fault", quote = "work and study"))) && grepl("not in the question", v(rev(1, "missed_fault"))))
ok("no verdict line calls a question fine or the tool a pretest",
   !any(grepl("\\bfine\\b|tested|pretest", REVIEW_VERDICT_LINES)))

done()

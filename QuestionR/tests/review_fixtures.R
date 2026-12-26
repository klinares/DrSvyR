# review_fixtures.R: the scripted reviewer of the Evaluate tests, and what the reference holds for a
# review's form. Sourced by smoke.R, test_review.R and make_reference.R. Definitions only.

# For each question of a part: a fix flag on Q11's leading words and on Q12's two questions, a
#   consider flag on Q13, and a flag whose quote is not in the text on Q14.
fake_item <- function(id) {
  fl = function(check, stage, level, quote, why) list(check = check, stage = stage, level = level, quote = quote, why = why)
  flags = switch(id,
    Q11 = list(fl("neutral_wording", "comprehension", "fix", "greedy energy companies", "The premise is stated as fact, so disagreeing means rejecting the question.")),
    Q12 = list(fl("one_thing", "comprehension", "fix", "and did these changes lower your bills", "Two questions at once; a yes to one and no to the other has no answer."),
               fl("retrieval_and_judgment", "retrieval", "consider", "lower your bills", "Bills change for many reasons, so lower bills are hard to attribute.")),
    Q13 = list(fl("no_presupposition", "comprehension", "consider", "Please answer even if you rent", "Renters may not be able to install panels.")),
    Q14 = list(fl("specific_concrete", "comprehension", "fix", "a typical week", "A normal week is not defined for shift workers.")),
    list())
  fix = any(purrr::map_chr(flags, "level") == "fix")
  list(id = id, flags = flags, summary = if (length(flags)) paste("Summary of", id) else "",
       rewrite = if (fix) list(intro = "", stem = paste("Rewrite of", id), options = list("Yes", "No"), rows = list(),
                               open_format = "", programming = "ASK ALL"))
}

# The postdoc's reply to a part's message: the questions labelled Q1., Q2. in its QUESTIONNAIRE, or
#   two points about the whole.
review_answer <- function(text) {
  if (grepl("Reply with the \"instrument\" object only", text, fixed = TRUE))
    return(list(instrument = list(list(check = "scale_consistency", stage = "reporting", level = "consider",
                                       questions = list("Q5", "Q17"), why = "Q5 runs satisfied to dissatisfied and Q17 the other way."))))
  part = strsplit(strsplit(text, "QUESTIONNAIRE\n", fixed = TRUE)[[1]][2], "\n\nCHECKLIST", fixed = TRUE)[[1]][1]
  q = regmatches(part, gregexpr("(?m)^Q[0-9]+(?=\\.)", part, perl = TRUE))[[1]]
  list(items = purrr::map(q, fake_item))
}

# The positions of the questions under THE REVIEW in the faculty reviewer's message.
checked_of <- function(text)
  as.list(as.integer(sub("^.*: ", "", regmatches(text, gregexpr("\"question\": [0-9]+", text))[[1]])))

approve_review <- function(text) list(decision = "approve", checked = checked_of(text), issues = list())

# A team whose postdoc answers with answer(text) and whose faculty reviewer with faculty(text).
review_team <- function(answer = review_answer, faculty = approve_review, format = "anthropic")
  scripted_team(function(role, text) if (role == "faculty") faculty(text) else answer(text), format = format)

# What a review's form sends: each role's system prompt, each part's message, the faculty
#   reviewer's and the postdoc's revision messages (with a fixed review in them), and the skills.
ref_review <- function(fm) {
  f = clean_form(fm)
  plan = review_plan(f$questionnaire)
  roles = purrr::set_names(QR_ROLES)
  skills = purrr::map(roles, function(role) skills_for(f, role))
  entry = list(pos = 1L, text = plan[[1]]$questions[[1]], item = fake_item("Q11"),
               issues = list(list(question = 1L, kind = "false_flag", check = "one_thing", quote = "", problem = "It is one thing.")))
  list(systems = purrr::map(roles, function(role) role_system(role, unlist(skills[[role]], use.names = FALSE))),
       tasks = purrr::set_names(purrr::map(plan, function(part) build_role_task(f, "review", part = part)),
                                purrr::map_chr(plan, function(part) paste0(part$kind, "_", part$k))),
       faculty = list(check = build_role_task(f, "check", entries = list(entry), points = list(instrument = list())),
                      revise = revision_task(f, "items", named = list(entry)),
                      again = build_role_task(f, "check_again", entries = list(entry))),
       skills = skills)
}

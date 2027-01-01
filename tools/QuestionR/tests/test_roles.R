# test_roles.R: the postdoc's and faculty reviewer's chats with scripted replies. No model and no
# network. Run from inside QuestionR/: Rscript --no-init-file tests/test_roles.R
source("tests/load.R")
source("tests/scripted_chat.R")

form <- clean_form(list(task = "attitudinal", research_question = "Trust", construct = "Trust in the council",
                        modes = "web", n_items = 2L))
skills <- skills_for(form, "postdoc")
offered <- unlist(skills, use.names = FALSE)
clear <- function() llm_clear_counters(llm_session_id())
need_a <- function(o) if (is.null(o$a)) stop("The reply has no field a.", call. = FALSE)

job_of <- function(s, say = paste("Do the task.", skills_line(skills), sep = "\n\n"), role = "postdoc",
                   names = offered, needs = skills$required) {
  chat <- role_chat(role, names, s$make_chat, 1000L)
  list(chat = chat, role = role, say = say, validate = need_a, needs = needs, step = "draft")
}
one <- function(replies, format, ..., turns = list()) {
  clear()
  s <- scripted_chat(replies, format = format)
  job <- job_of(s, ...)
  record <- s$run(do.call(role_turns, c(list(list(job)), turns)))[[1]]
  list(s = s, record = record, job = job)
}
good <- say_reply(list(a = "yes"))
loads <- load_skills(skills$required)
tool_results <- function(s, i) paste(unlist(s$bodies[[i]]$messages), collapse = "\n")

# ---- the role files --------------------------------------------------------------------
role_files <- file.path(QR_ROLE_DIR, paste0(QR_ROLES, ".md"))
role_text <- paste(unlist(purrr::map(role_files, readLines, warn = FALSE)), collapse = "\n")
ok("both role files exist, each about 40 lines at most",
   all(file.exists(role_files)) && all(purrr::map_int(role_files, function(f) length(readLines(f, warn = FALSE))) <= 45L))
ok("no role file names coursework, a university or a course code, or calls the tool a pretest",
   !grepl("SURV ?[0-9]{3}|IASS|UMD|JPSM|Michigan|[Cc]oursework|[Uu]niversit|pretest", role_text))

# ---- the system prompt and the skills line ---------------------------------------------
system_text <- role_system("postdoc", offered)
ok("the system prompt is the role file and then each skill offered with its description",
   startsWith(system_text, "# Role: postdoc") &&
     all(purrr::map_lgl(offered, function(n) grepl(paste0("- ", n, ": ", SKILLS[[n]]$description), system_text, fixed = TRUE))) &&
     !grepl("- edit-items: ", system_text, fixed = TRUE))
ok("the skills line names the required skills, and the optional ones apart",
   identical(skills_line(list(required = c("a", "b"), optional = character(0))),
             "SKILLS\nLoad these with btw_tool_skill, all in one go, before you answer: a, b.") &&
     grepl("only where the questions call for them: c, d.", skills_line(list(required = "a", optional = c("c", "d"))), fixed = TRUE))

# ---- each format -----------------------------------------------------------------------
purrr::walk(c("openai", "anthropic"), function(format) {
  label <- function(x) paste0(format, ": ", x)

  r <- one(list(loads, good), format)
  ok(label("the role loads its skills together and answers: two requests, one attempt"),
     r$record$status == "ok" && r$record$requests == 2L && r$record$attempts == 1L && r$s$left() == 0 &&
       identical(r$record$reply$a, "yes") && setequal(r$record$skills, skills$required))
  ok(label("the only tool offered is btw_tool_skill, and the ceiling is the job's"),
     identical(r$s$tools(1), "btw_tool_skill") && identical(r$s$ceilings, 1000L) &&
       identical(names(r$job$chat$get_tools()), "btw_tool_skill"))
  ok(label("the skills' text reached the model from www/skills"),
     grepl("Rules every survey question must meet|REFLEXES: Core", r$s$text(2)) &&
       grepl("REFLEXES: Attitudinal scale", r$s$text(2), fixed = TRUE))
  ok(label("the record holds the role, model, hash, message, tokens and seconds"),
     r$record$role == "postdoc" && nzchar(r$record$model) && nchar(r$record$hash) == 64L &&
       grepl("Do the task.", r$record$user, fixed = TRUE) && r$record$tokens$input == 2 && r$record$seconds >= 0)

  r <- one(list(good, loads, good), format)
  ok(label("a reply without the required skills is sent back once, naming them, and then accepted"),
     r$record$status == "ok" && r$record$attempts == 2L && length(r$record$refused) == 1L &&
       grepl("You have not loaded these skills", r$record$refused[[1]], fixed = TRUE) &&
       grepl("Your reply was refused: You have not loaded", r$s$text(2), fixed = TRUE) && r$s$left() == 0)

  r <- one(list(load_skills(c("edit-items", skills$required)), good), format)
  ok(label("another role's skill is refused and not loaded; the rest are"),
     r$record$status == "ok" && grepl("That skill is not one of yours", tool_results(r$s, 2), fixed = TRUE) &&
       !grepl("REFLEXES: Refine drafts", r$s$text(2), fixed = TRUE) && !"edit-items" %in% r$record$skills)

  r <- one(list(load_skills(rep(skills$required, 3L)), good), format)
  results <- tool_results(r$s, 2)
  ok(label("loads past the eighth are refused"),
     length(skills$required) == 5L && lengths(regmatches(results, gregexpr(ROLE_TOO_MANY, results, fixed = TRUE))) == 7L)

  r <- one(list(loads, say("Here you are."), good), format)
  ok(label("a reply that is not JSON is sent back with the reason in the same chat, and corrected"),
     r$record$status == "ok" && r$record$attempts == 2L && grepl("No JSON found", r$record$refused[[1]], fixed = TRUE) &&
       grepl("Your reply was refused: No JSON found", r$s$text(3), fixed = TRUE) && grepl("Do the task.", r$s$text(3), fixed = TRUE))

  r <- one(list(loads, say_reply(list(b = "no")), good), format)
  ok(label("a reply the validator refuses is sent back with the validator's words"),
     r$record$status == "ok" && grepl("no field a", r$record$refused[[1]], fixed = TRUE) && r$s$left() == 0)

  r <- one(list(loads, say("x"), say("y"), say("z"), good), format)
  ok(label("after three refused replies the job fails with the last reason and the raw reply"),
     r$record$status == "failed" && r$record$attempts == 3L && grepl("No JSON found", r$record$error, fixed = TRUE) &&
       r$record$raw == "z" && r$s$left() == 1L)

  r <- one(list(loads, say("{\"a\":", cut = TRUE), good), format)
  ok(label("a reply cut off at the ceiling is not repeated, and says what to do"),
     r$record$status == "failed" && grepl("token limit", r$record$error, fixed = TRUE) &&
       grepl("Ask for fewer items", r$record$error, fixed = TRUE) && r$record$attempts == 1L && r$s$left() == 1L)

  r <- one(list(say_status(401), good), format)
  ok(label("a 401 is not repeated, and the record says which status"),
     r$record$status == "failed" && grepl("HTTP 401", r$record$error, fixed = TRUE) && r$s$used == 1L)

  old <- options(ellmer_max_tries = 1)
  r <- one(list(say_status(429), good), format)
  options(old)
  ok(label("a 429 that ellmer has given up on is not repeated by the team"),
     r$record$status == "failed" && grepl("HTTP 429", r$record$error, fixed = TRUE) && r$record$attempts == 1L && r$s$used == 1L)

  # Four chats side by side: every chat's first request is out before any chat's second.
  clear()
  t <- scripted_team(function(role, text) list(a = "yes"), format = format)
  jobs <- purrr::map(1:5, function(i) job_of(t, say = paste(paste("Task", i), skills_line(skills), sep = "\n\n")))
  records <- t$run(role_turns(jobs))
  firsts <- purrr::map_lgl(t$bodies, function(b) identical(b$messages[[length(b$messages)]]$role, "user") &&
                             grepl("Task [0-9]", message_text(b$messages[[length(b$messages)]])))
  ok(label("five jobs go as four side by side and then one, each with its own reply"),
     all(purrr::map_chr(records, "status") == "ok") && length(t$bodies) == 10L && all(firsts[1:4]) && !any(firsts[5:8]) &&
       all(purrr::map_lgl(1:5, function(i) grepl(paste("Task", i), records[[i]]$user, fixed = TRUE))))
})

# ---- the cap on one chat's requests ------------------------------------------------------
purrr::walk(c("openai", "anthropic"), function(format) {
  label <- function(x) paste0(format, ": ", x)
  asking <- rep(list(load_skills(skills$required[[1]])), 30L)
  r <- one(asking, format)
  ok(label("a model that goes on asking for skills is stopped at the request cap and not asked again"),
     r$record$status == "failed" && grepl("kept asking for skills and did not answer", r$record$error, fixed = TRUE) &&
       r$s$used == ROLE_MAX_REQUESTS && r$record$requests == ROLE_MAX_REQUESTS && r$record$attempts == 1L)
  r <- one(c(list(say("x")), asking), format)
  ok(label("the cap counts each message by itself, a correction included"),
     r$record$status == "failed" && r$record$attempts == 2L && r$s$used == 1L + ROLE_MAX_REQUESTS)
  r <- one(c(asking[seq_len(ROLE_MAX_REQUESTS - 1L)], list(good)), format, needs = skills$required[[1]])
  ok(label("an answer in the last request allowed is taken"),
     r$record$status == "ok" && r$record$requests == ROLE_MAX_REQUESTS)
})

# ---- the session's cap on repeats -------------------------------------------------------
clear()
s <- scripted_chat(list(loads, say("x"), say("y"), good))
r <- s$run(role_turns(list(job_of(s)), session_cap = 1L))[[1]]
ok("repeats stop at the session's cap, with the last reason",
   r$status == "failed" && grepl("retry cap of 1", r$error, fixed = TRUE) && grepl("No JSON found", r$error, fixed = TRUE) &&
     s$used == 3L && llm_retries_used() == 1L)
s <- scripted_chat(list(good))
r <- s$run(role_turns(list(job_of(s)), session_cap = 1L))[[1]]
ok("once the cap is used up the next job sends nothing", r$status == "failed" && s$used == 0L && r$requests == 0L)
clear()

# ---- the models -----------------------------------------------------------------------
llm <- list(format = "anthropic", base_url = "https://api.anthropic.com/v1", key_var = "ANTHROPIC_API_KEY",
            model = "claude-sonnet-5-5", max_tokens = 4000, timeout = 120, cache = "5m")
ids <- function(m) purrr::map_chr(m, "id")
ok("a role with no model of its own has APP_LLM's",
   identical(ids(role_models(llm, list(interviewer = NULL, postdoc = NULL, faculty = NULL))),
             c(interviewer = "claude-sonnet-5-5", postdoc = "claude-sonnet-5-5", faculty = "claude-sonnet-5-5")))
ok("a role may have its own, and the home override sets all three",
   identical(ids(role_models(llm, list(faculty = "claude-opus-x")))[["faculty"]], "claude-opus-x") &&
     all(ids(role_models(llm, list(faculty = "claude-opus-x"), "claude-haiku-5-5")) == "claude-haiku-5-5"))
ok_error("a Claude model on an OpenRouter address stops the app",
         role_models(utils::modifyList(llm, list(format = "openai", base_url = "https://openrouter.ai/api/v1"))), "OpenRouter")
ok("app.R gives the roles and the chat their models",
   setequal(names(APP_ROLE_MODELS), c("interviewer", QR_ROLES)))
asked <- character(0)
fine_check <- function(key, cfg) { asked <<- c(asked, cfg$model); list(ok = cfg$model != "gone", message = cfg$model) }
ok("the key check asks for each model and reports them together",
   identical(check_models("k", c("m1", "m2"), llm, fine_check),
             list(ok = TRUE, message = "Connected. m1 and m2 are available.")) && identical(asked, c("m1", "m2")))
ok("and passes on the first that is not there",
   identical(check_models("k", c("m1", "gone"), llm, fine_check), list(ok = FALSE, message = "gone")))
live <- make_chat_live(role_models(llm), key = "k-test")("faculty", "SYS", 1234L)
ok("a live chat is made on the role's model with the ceiling asked for",
   identical(live$get_model(), "claude-sonnet-5-5") && identical(suppressWarnings(live$get_provider()@params)$max_tokens, 1234L))
ok_error("with no key no chat is made", make_chat_live(role_models(llm), key = "")("postdoc", "SYS", 10L), "no key")

done()

# Smoke test for QuestionR. No API calls. Not deployed (tests/ is in .rscignore).
# Run from inside QuestionR/, without the user profile so it is closer to Connect:
#   Rscript --no-init-file tests/smoke.R
# Each check prints "ok" or stops the script with "FAIL" and the check's name.

stopifnot("Run from inside QuestionR/" = file.exists("app.R") && dir.exists("www/reflexes"))

ok <- function(what, cond) {
  if (!isTRUE(cond)) stop("FAIL: ", what, call. = FALSE)
  cat("ok  ", what, "\n", sep = "")
}
n_in <- function(pattern, txt) lengths(regmatches(txt, gregexpr(pattern, txt, fixed = TRUE)))
html_of <- function(x) if (is.list(x) && !is.null(x$html)) as.character(x$html) else paste(as.character(x), collapse = "")
# The words on a page: tags gone, a text box shown by its value, buttons and scripts left out.
see_text <- function(h) {
  h = gsub("(?s)<script.*?</script>", " ", paste(h, collapse = " "), perl = TRUE)
  h = gsub("(?s)<button.*?</button>", " ", h, perl = TRUE)
  h = gsub("<input[^>]*value=\"([^\"]*)\"[^>]*>", " \\1 ", h)
  h = gsub("<[^>]+>", " ", h)
  h = gsub("&amp;", "&", gsub("&lt;", "<", gsub("&gt;", ">", gsub("&#39;", "'", gsub("&quot;", "\"", h)))))
  gsub("\\s+", " ", trimws(h))
}
words_of <- function(x) tolower(unlist(regmatches(x, gregexpr("[[:alnum:]]+", x))))
fails_with <- function(expr, class = "llm_error") {
  e = tryCatch({ expr; NULL }, error = function(e) e)
  if (inherits(e, class)) e else NULL
}


# ---- the app loads ---------------------------------------------------------------

# Loaded the way Connect loads it. source("app.R") would hide an object that R/ cannot see.
app <- shiny::shinyAppDir(".")
ok("app.R loads as a Shiny app directory", inherits(app, "shiny.appobj") && is.function(app$serverFuncSource()))
# new_state() is app.R's, in the environment runApp() gives it; the tests take it from there.
new_state <- eval(purrr::detect(as.list(parse("app.R", keep.source = FALSE)), function(e)
  is.call(e) && identical(as.character(e[[1]]), "<-") && identical(as.character(e[[2]]), "new_state"))[[3]])
ok("the settings R/ reads are in the global environment",
   all(c("APP_MODEL", "APP_MAX_PASTE_CHARS") %in% ls(globalenv())))
ok("the Cairo bitmap type is set", identical(getOption("bitmapType"), "cairo"))
ok("one model, APP_LLM's: Claude Sonnet 5.5 at its endpoint in its format; no profiles and no drafter",
   identical(APP_MODEL, list(api = APP_LLM$format, base_url = APP_LLM$base_url, id = "claude-sonnet-5-5")) &&
     !exists("APP_PROFILES") && !exists("APP_PROFILE") && !exists("app_models") &&
     identical(names(formals(run_write)), c("form", "make_chat", "message", "progress")) &&
     identical(questionr_model(APP_LLM, list(reasoning_effort = "low", max_tokens_name = NULL))$reasoning_effort, "low"))
ok("no file the app runs reads the environment except the shared key box's fallback to the server's key and app.R's home model",
   local({
     code = unlist(purrr::map(c("app.R", list.files("R", full.names = TRUE)), readLines, warn = FALSE))
     calls = grep("Sys.getenv(", code, fixed = TRUE, value = TRUE)
     length(calls) == 2L && any(grepl("Sys.getenv(", deparse(body(key_in_force)), fixed = TRUE)) &&
       any(grepl("Sys.getenv(\"QUESTIONR_MODEL\")", calls, fixed = TRUE))
   }))
ok("no two files in R/ define the same name",
   local({
     defs = unlist(purrr::map(list.files("R", "[.]R$", full.names = TRUE), function(f)
       purrr::map_chr(purrr::keep(as.list(parse(f, keep.source = FALSE)), function(e)
         is.call(e) && as.character(e[[1]]) %in% c("<-", "=") && is.symbol(e[[2]])), function(e) as.character(e[[2]]))))
     !anyDuplicated(defs)
   }))

page <- local({
  req = list(REQUEST_METHOD = "GET", PATH_INFO = "/", QUERY_STRING = "", SCRIPT_NAME = "",
             SERVER_NAME = "localhost", SERVER_PORT = "80", HTTP_HOST = "localhost",
             HTTP_ACCEPT_ENCODING = "", rook.url_scheme = "http")
  resp = app$httpHandler(req)
  list(status = resp$status,
       html = if (is.character(resp$content)) resp$content
              else paste(readLines(resp$content$file, warn = FALSE), collapse = "\n"))
})
ok("the page is served, with no classification banner", isTRUE(page$status == 200) && !grepl("app-banner", page$html, fixed = TRUE) && !grepl("UNCLASSIFIED", page$html, fixed = TRUE))


# ---- the reflex files, and prompts R assembles -------------------------------------------

rfiles <- check_reflex_files()
ok("every reflex file parses, core.md has the persona, the files R reads a reply for have an Output format",
   identical(names(rfiles), REFLEX_FILES) && !is.na(rfiles[["core.md"]]$persona) &&
     all(purrr::map_lgl(rfiles[REFLEX_FILES_WITH_OUTPUT], function(s) !is.na(s$output_format))))

try_reflex_file <- function(body, name = "fixture.md") {
  p = file.path(tempdir(), name)
  writeLines(c("# Fixture", "", "Version: 0.1", "", body), p)
  tryCatch(parse_reflex_file(p), error = function(e) conditionMessage(e))
}
good <- try_reflex_file(c("<!-- a note -->", "## Reflexes", "", "### fine_one", "- **When:** Always.",
                          "- **Say:** Do it.", "- **Check:** Was it done?", "- **Source:** A book.", "",
                          "## Prohibitions", "", "- Never lie.", "", "## Output format", "", "Return JSON."))
ok("a well-formed fixture parses, keeping Check and Source",
   is.list(good) && identical(good$reflexes$fine_one$check, "Was it done?") &&
     identical(good$reflexes$fine_one$source, "A book.") && identical(good$output_format, "Return JSON."))
refl <- function(...) c("## Reflexes", "", "### oops", ...)
says <- function(msg, ...) grepl(msg, try_reflex_file(...), fixed = TRUE)
ok("the parser refuses, naming the file and the reflex: no Say, a misspelt field, a wrapped line, a repeated or empty field",
   says("Reflex 'oops' in fixture.md needs a When and a Say line.", refl("- **When:** Always.")) &&
     says("Reflex 'oops' in fixture.md has a line that is not a field", refl("- **When:** A.", "- **Sey:** B.")) &&
     says("has a line that is not a field", refl("- **When:** A.", "- **Say:** B", "  and more.")) &&
     says("has the field Say twice", refl("- **When:** A.", "- **Say:** B.", "- **Say:** C.")) &&
     says("has a field with nothing in it", refl("- **When:** A.", "- **Say:**")))
ok("the parser refuses a bad id, a repeated id, text before the first reflex, an unknown section, an open comment",
   says("needs an id in lower case", c("## Reflexes", "", "### Not-Ok", "- **When:** A.", "- **Say:** B.")) &&
     says("two reflexes called 'oops'", c(refl("- **When:** A.", "- **Say:** B."), "### oops", "- **When:** A.", "- **Say:** B.")) &&
     says("before the first '### id'", c("## Reflexes", "stray", "### oops", "- **When:** A.", "- **Say:** B.")) &&
     says("not part of the format: '## Reflex'", c("## Reflex", "### oops", "- **When:** A.", "- **Say:** B.")) &&
     says("never closed", c("<!-- open", refl("- **When:** A.", "- **Say:** B."))))

ok("a Label of more than six words, and an Applies line outside attitudinal, behavioral, sensitive and any, are refused",
   says("Label of more than 6 words", refl("- **When:** A.", "- **Say:** B.", "- **Label:** one two three four five six seven")) &&
     says("Applies line that is not", refl("- **When:** A.", "- **Say:** B.", "- **Applies:** factual")) &&
     identical(try_reflex_file(refl("- **When:** A.", "- **Say:** B.", "- **Applies:** behavioral, any"))$reflexes$oops$applies, c("behavioral", "any")))
ok("every reflex with a Check line has a Label",
   all(purrr::map_lgl(unlist(purrr::map(rfiles, function(s) unname(s$reflexes)), recursive = FALSE), function(r) is.na(r$check) || !is.na(r$label))))

# The reflex files are edited only in the Claude project; a change here must be deliberate. When one
#   is, the new sums go here (tests/smoke.R prints them when they differ).
REFLEX_SHA <- c(
  `core.md` = "5341dacfd7ac50eaa56f5b1111cf0bfec03f1103b744e7aca0df7a5670b1e91d",
  `generate.md` = "0585d3bf2ccbfb35f1489899ded0dbca07f89f87735cd8b9c62a3fac4be016a2",
  `attitudinal.md` = "26a537aa15dfd3ee858c8da11d2e8999a7c6feff96e22c58ea75dfb147a5eb03",
  `behavioral.md` = "2225e8f6ea521938ddc3a3529dbd6475814396205d22120fdb0d44761ce71830",
  `sensitive.md` = "f079dca7fce7782f9616944d55487eb8784c10f8e715759e8d8a760a0d47eac2",
  `evaluate.md` = "34ea0a1458ea01ec5f29ad0bc1dce443cee6cb350f3dcbeeff1e46bc24b65d8e",
  `scales.md` = "d30423678a6f6b8712400ad2918481b56e599bc6f56d964d45964800fd21af8b",
  `mode.md` = "5a8271c5b6116040085f23d325d05446a9e66a0a9106cc327feb76c52c001026",
  `refine.md` = "3be1dfbf24707621c5f55dd5bc28e3899dc6905152eaf79287d276e2698d6223")
sha_now <- purrr::map_chr(rfiles, "sha")
if (!identical(sha_now, REFLEX_SHA)) print(sha_now)
ok("the reflex files are the ones checksummed here", identical(sha_now, REFLEX_SHA))

forms <- list(
  attitudinal = list(task = "attitudinal", research_question = "Trust in local services",
                     construct = "Trust in the town council", population = "Adults in [town]",
                     country = "[country]", modes = c("web", "telephone"), n_items = 3L),
  behavioral = list(task = "behavioral", research_question = "Use of buses", construct = "Bus use",
                    population = "Adults", modes = "web", n_items = 2L, reference_period = "the past 7 days"),
  sensitive = list(task = "sensitive", research_question = "Gambling", construct = "Gambling frequency",
                   population = "Adults", modes = "face_to_face", n_items = 2L),
  evaluate = list(task = "evaluate", research_question = "Satisfaction with services", population = "Adults",
                  modes = "web", questionnaire = "Q1. How satisfied are you with the bus and the train?\n1 Very\n2 Not\n\nQ2. Do you own a car?\n1 Yes\n2 No"))
# What a form sends a role: its system prompt and its first message.
prompt_of <- function(fm) {
  f = clean_form(fm)
  step = if (fm$task == "evaluate") "review" else "draft"
  part = if (step == "review") review_plan(f$questionnaire)[[1]]
  list(system = role_system("postdoc", unlist(skills_for(f, "postdoc"), use.names = FALSE)),
       user = build_role_task(f, step, part = part))
}
files_of <- function(fm) names(reflexes_in_force(clean_form(fm), if (fm$task == "evaluate") "items" else "draft"))
modes_of <- function(fm) names(reflexes_in_force(clean_form(fm), "draft")[["mode.md"]]$reflexes)
built <- purrr::map(forms, prompt_of)
skills_sent <- paste(purrr::map_chr(names(SKILLS), function(n) paste(readLines(skill_path(n, role_skills_dir()), encoding = "UTF-8"), collapse = "\n")),
                     collapse = "\n")
persona <- persona_split(rfiles[["core.md"]]$persona)
raw_text <- purrr::map_chr(skill_path(purrr::map_chr(REFLEX_FILES, skill_of)), function(p) paste(readLines(p, encoding = "UTF-8", warn = FALSE), collapse = "\n"))
sources <- unlist(purrr::map(rfiles, function(s) purrr::map_chr(unname(s$reflexes), "source")))
sources <- sources[!is.na(sources)]
comments <- trimws(substr(gsub("\\s+", " ", sub("^<!--", "", unlist(regmatches(raw_text, gregexpr("(?s)<!--.*?-->", raw_text, perl = TRUE))))), 1, 50))
everything_sent <- paste(c(purrr::map_chr(built, function(p) paste(p$system, p$user)), skills_sent), collapse = "\n")
ok("the same form gives the same prompt, character for character, and a changed word changes the hash",
   identical(prompt_of(forms$attitudinal), built$attitudinal) && identical(prompt_of(forms$evaluate), built$evaluate) &&
     !identical(prompt_hash(built$attitudinal$system, prompt_of(utils::modifyList(forms$attitudinal, list(construct = "Trust in the police")))$user),
                prompt_hash(built$attitudinal$system, built$attitudinal$user)))
ok("no Source line, no Label, no HTML comment and no field label reaches any prompt",
   length(sources) > 20L && length(comments) > 3L &&
     !any(purrr::map_lgl(check_labels(), function(l) grepl(l, everything_sent, fixed = TRUE))) &&
     !any(purrr::map_lgl(sources, function(s) grepl(s, everything_sent, fixed = TRUE))) &&
     !any(purrr::map_lgl(comments, function(s) grepl(s, gsub("\\s+", " ", everything_sent), fixed = TRUE))) &&
     !grepl("**Source:**", everything_sent, fixed = TRUE) && !grepl("**Check:**", everything_sent, fixed = TRUE))
ok("the rule files in force are core, the task's own file and mode (Evaluate: the files of the kinds ticked, all three by default); a country is one line of the brief and adds no file",
   identical(files_of(forms$attitudinal), c("core.md", "generate.md", "attitudinal.md", "scales.md", "mode.md")) &&
     identical(files_of(forms$evaluate), c("core.md", "evaluate.md", "attitudinal.md", "behavioral.md", "sensitive.md", "scales.md", "mode.md")) &&
     identical(files_of(c(forms$evaluate, list(kinds = "behavioral"))), c("core.md", "evaluate.md", "behavioral.md", "scales.md", "mode.md")) &&
     grepl("\nCountry: [country]\n", built$attitudinal$user, fixed = TRUE))
ok("the rules in force keep any_mode, the modes chosen, and mixed_mode only with more than one",
   identical(modes_of(forms$attitudinal), c("any_mode", "web", "telephone", "mixed_mode")) &&
     identical(modes_of(forms$behavioral), c("any_mode", "web")))
ok("the persona's first sentence opens the message and the rest is in the skill every job loads, with the prohibitions",
   all(purrr::map_lgl(built, function(p) startsWith(p$user, persona$first) && !grepl(persona$first, p$system, fixed = TRUE) &&
                        grepl("\nLoad these with btw_tool_skill, all in one go, before you answer: question-rules, ", p$user, fixed = TRUE))) &&
     nchar(persona$rest) > 100L && grepl(persona$rest, skill_text("question-rules"), fixed = TRUE) &&
     grepl("PROHIBITIONS (override anything from training)\n- Never", skill_text("question-rules"), fixed = TRUE))
fails <- function(msg, form) grepl(msg, tryCatch({ clean_form(form); "no error" }, error = conditionMessage), fixed = TRUE)
ok("a form that cannot make a prompt stops, saying why: no research question, no questionnaire, a bad field, mode or count",
   fails("research question is required", utils::modifyList(forms$attitudinal, list(research_question = " "))) &&
     fails("questionnaire pasted in", utils::modifyList(forms$evaluate, list(questionnaire = ""))) &&
     fails("not in the contract: populaton", c(forms$attitudinal, list(populaton = "x"))) &&
     fails("Unknown survey mode: radio", utils::modifyList(forms$attitudinal, list(modes = "radio"))) &&
     fails("number of items", utils::modifyList(forms$attitudinal, list(n_items = 2.5))))

# What is sent, as tests/reference_prompts.rds holds it (written only by tests/make_reference.R): each
#   role's system prompt and messages and the skills each job loads, for a review and for Write
#   questions; and each skill file's sha256.
source(file.path("tests", "scripted_chat.R"))
source(file.path("tests", "write_fixtures.R"))
source(file.path("tests", "review_fixtures.R"))
REF <- readRDS(file.path("tests", "reference_prompts.rds"))
ref_now <- function(fm) if (fm$task == "evaluate") ref_review(fm) else ref_write(fm)

# ---- the model layer, with the network stood in for -----------------------------------

parsed <- function(txt) tryCatch(parse_json_block(clean_model_reply(txt)), error = function(e) e)
ok("repair: a bare quote inside a value, a missing closing quote, a reply cut off inside a value, a fence, template tokens",
   identical(parsed('{"stem": "Do you "often" read?", "o": ["Y"]}')$stem, 'Do you "often" read?') &&
     identical(parsed('{"id": "A1", "stem": "How often?}')$stem, "How often?") &&
     identical(parsed('{"items": [{"id": "A1", "stem": "How often do')$items[[1]]$stem, "How often do") &&
     identical(parsed('Here:\n```json\n{"a": 1}\n```')$a, 1L) &&
     identical(parsed('<|start_header_id|>assistant<|end_header_id|>\n{"a": "b"}<|eot_id|>')$a, "b"))
ok("no JSON, or JSON past repair, fails and says so; the echoed template is no answer",
   grepl("No JSON found", conditionMessage(parsed("I cannot help.")), fixed = TRUE) &&
     grepl("could not be repaired", conditionMessage(parsed('{"a": ')), fixed = TRUE) &&
     is_placeholder_reply(list(stem = "...")) && !is_placeholder_reply(list(stem = "Real?")))

m_fake <- list(api = "openai", base_url = "http://mock.invalid/v1", id = "mock/model")
ok("no key is a client error before any chat is made, and says to paste one",
   grepl("Paste a key", conditionMessage(fails_with(qr_chat(m_fake, "S", 100L, key = ""), "llm_client_error")), fixed = TRUE))

Sys.setenv(ANTHROPIC_API_KEY = "env-key-of-the-server")
ok("a key in the environment is not used by a copy with a key box: only a pasted key",
   identical(key_in_force("no-such-session"), ""))
Sys.unsetenv("ANTHROPIC_API_KEY")
key_state <- shiny::reactiveValues(key_ok = FALSE)
shiny::testServer(mod_key_server, args = list(state = key_state, check = function(key) list(ok = TRUE, message = "Fine.")), {
  session$setInputs(key = "pasted-by-analyst", save = 1)
  ok("the pasted key is the key, for this session, and the calls use it", identical(qr_key(), "pasted-by-analyst") &&
       identical(known_keys(), "pasted-by-analyst") && isTRUE(state$key_ok))
})
shiny::testServer(mod_key_server, args = list(state = key_state, check = function(key) list(ok = FALSE, message = "No.")), {
  ok("a key pasted in one session is not visible to another", is.null(qr_key()))
})

pa <- qr_chat(APP_MODEL, "SYS", 1500L, "k")$get_provider()
po <- qr_chat(m_fake, "SYS", 1500L, "k")$get_provider()
ok("anthropic: the Anthropic provider with the model, ceiling and APP_LLM's five-minute cache; openai: the OpenAI-style provider",
   inherits(pa, "ellmer::ProviderAnthropic") && identical(S7::prop(pa, "model"), "claude-sonnet-5-5") &&
     identical(S7::prop(pa, "params")$max_tokens, 1500L) && identical(S7::prop(pa, "cache"), "5m") &&
     inherits(po, "ellmer::ProviderOpenAICompatible") && identical(S7::prop(po, "base_url"), "http://mock.invalid/v1"))
ok("max_tokens_name 'max_tokens' sends the older name for an openai endpoint, as an api argument",
   local({
     po2 = qr_chat(c(m_fake, list(max_tokens_name = "max_tokens")), "SYS", 1500L, "k")$get_provider()
     identical(S7::prop(po2, "extra_args")$max_tokens, 1500L) && is.null(S7::prop(po2, "params")$max_tokens)
   }))

# ---- a pasted questionnaire, split and packed ---------------------------------------------

long_q <- paste(readLines(file.path("tests", "review_long_questionnaire.txt"), warn = FALSE), collapse = "\n")
plan30 <- review_plan(long_q)
ok("the 30-question file is four parts (8, 8, 8, 6) and one call on the whole, ids taken from the labels",
   length(plan30) == 5L && identical(purrr::map_chr(plan30, "kind"), c(rep("items", 4), "instrument")) &&
     identical(purrr::map_int(plan30[1:4], function(p) length(p$questions)), c(8L, 8L, 8L, 6L)) &&
     identical(plan30[[1]]$ids[1:2], c("Q1", "Q2")) && identical(plan30[[2]]$first, 9L) &&
     identical(paste(purrr::map_chr(plan30[1:4], "text"), collapse = "\n\n"), trimws(gsub("\r\n?", "\n", long_q))))
no_blank <- "Q1. Do you drive?\n1 Yes\n2 No\nQ2. Do you cycle?\n1 Yes\n2 No\nQ3) Do you walk?"
ok("with no blank lines, questions are split on the lines that start with a label; one question is one part and no instrument call",
   identical(split_questions(no_blank), c("Q1. Do you drive?\n1 Yes\n2 No", "Q2. Do you cycle?\n1 Yes\n2 No", "Q3) Do you walk?")) &&
     identical(split_questions("1. A?\nYes / No\n2. B?\nYes / No"), c("1. A?\nYes / No", "2. B?\nYes / No")) &&
     length(review_plan("How old are you?")) == 1L && identical(review_plan("How old are you?")[[1]]$ids, "1"))
ok("parts hold at most 8 questions and 8,000 characters; a question over 8,000 characters stops, quoting its start",
   local({
     many = paste(sprintf("Q%d. Question number %d?\nYes / No", 1:40, 1:40), collapse = "\n\n")
     big = paste(rep(paste(rep("word", 300), collapse = " "), 9), collapse = "\n\n")
     p = review_plan(many)
     identical(purrr::map_int(purrr::keep(p, function(x) x$kind == "items"), function(x) length(x$questions)), c(rep(8L, 5))) &&
       all(purrr::map_int(review_plan(big), function(x) nchar(x$text)) <= 8000L | purrr::map_chr(review_plan(big), "kind") == "instrument") &&
       grepl("never cut", tryCatch(review_plan(strrep("x", 8001)), error = conditionMessage), fixed = TRUE)
   }))


# ---- a review, on a scripted team ------------------------------------------------------------

# Runs a review with a scripted team; answer(text) is the postdoc's reply to a part's message.
#   tests/test_review.R holds the flow's every case.
reviewed <- function(fm, answer = review_answer) {
  t = review_team(answer)
  llm_clear_counters(llm_session_id())
  c(t$run(run_review(fm, t$make_chat)), list(team = t))
}

long_form <- utils::modifyList(forms$evaluate, list(questionnaire = long_q))
rv <- reviewed(long_form)
sh <- shape_review(rv)
calls_users <- purrr::map_chr(rv$team$asked, "text")
ok("a 30-question review is five chats of the postdoc's and one of the faculty reviewer's, twelve requests; each of the postdoc's is sent the same message and its own questions, checks and ceiling",
   identical(rv$status, "ok") && length(rv$team$asked) == 6L && rv$team$used == 12L && identical(rv$verdict$outcome, "agreed") &&
     identical(purrr::map_chr(rv$calls, "label"), c(paste("part", 1:4, "of 4"), "whole questionnaire", "faculty check")) &&
     all(startsWith(calls_users[1:5], assemble_message(clean_form(long_form)))) &&
     grepl("Q8.", calls_users[1], fixed = TRUE) && !grepl("Q9.", calls_users[1], fixed = TRUE) &&
     identical(rv$team$ceilings, unname(LLM_MAX_TOKENS[c(rep("items", 4), "instrument", "check")])) &&
     length(unique(purrr::map_chr(rv$team$chats[1:5], function(x) x$get_system_prompt()))) == 1L)
ok("an item call carries the question checks and not the instrument checks; the instrument call only those",
   grepl("\none_thing: ", calls_users[1], fixed = TRUE) && !grepl("\ncontext_and_order: ", calls_users[1], fixed = TRUE) &&
     grepl("\ncontext_and_order: ", calls_users[5], fixed = TRUE) && !grepl("\none_thing: ", calls_users[5], fixed = TRUE))
ok("the shaped review has 30 questions in order, with their text as pasted and their flags",
   length(sh$questions) == 30L && identical(sh$questions[[11]]$id, "Q11") && startsWith(sh$questions[[11]]$text, "Q11. Obviously") &&
     length(sh$questions[[12]]$flags) == 2L && length(sh$instrument) == 1L)
ok("the quote check: a quote in the question is found; one that is not is kept and marked, not dropped",
   isTRUE(sh$questions[[11]]$flags[[1]]$found) && identical(sh$questions[[14]]$flags[[1]]$found, FALSE) &&
     quote_found("“greedy  energy”", "Obviously, high energy bills are caused by \"greedy energy companies\"") &&
     !quote_found("", "anything"))
ok("the bottom line is two lines built from the flags: how many need a fix and how many more have points to consider, the three most common faults, then the whole by position",
   identical(bottom_line(sh), c(
     paste0("3 of 30 questions need a fix; 1 more has a point to consider. Most common: ",
            count_phrase(unname(check_label(c("neutral_wording", "one_thing", "specific_concrete")))), "."),
     paste0("Questions 5 and 17: ", lc1(check_label("scale_consistency")), "."))) &&
     local({
       q = function(id, level) list(id = id, text = id, reviewed = TRUE, flags = list(list(label = "Asks two things at once", level = level)))
       one = list(questions = list(q("Q1", "fix"), q("Q2", "consider"), q("Q3", "consider")),
                  instrument = list(list(label = "Scales inconsistent", questions = c("Q3", "Q1")), list(label = "A", questions = "Q2"),
                                    list(label = "B", questions = "Q2"), list(label = "C", questions = "Q2")))
       identical(bottom_line(one), c("1 of 3 questions needs a fix; 2 more have points to consider. Most common: asks two things at once (1).",
                                     "Questions 1 and 3: scales inconsistent. Question 2: a. Question 2: b.")) &&
         identical(bottom_line(list(questions = list(q("Q1", "consider")), instrument = list()))[[1]],
                   "None of 1 question needs a fix; 1 has a point to consider.")
     }))
ok("the bottom line names at most the three most common faults, ties in pasted order",
   identical(count_phrase(c("A", "B", "C", "D", "B", "E")), "b (2), a (1), c (1)") &&
     identical(count_phrase(c("A", "B", "A")), "a (2), b (1)") && identical(and_list(c(1, 2, 3)), "1, 2 and 3"))
ok("one card for both tabs: a filter above, the intro, the stem in bold, the options one per line, the rows under Items, an open format in words, then the parts; no programming",
   local({
     q = full_item(list(intro = "Think of last year.", stem = "How much do you trust each?", options = list("A lot", "Not at all"),
                        rows = list("The police", "The courts"), programming = "ROTATE ROWS",
                        parts = list(list(when = "Before the item", stem = "Heard of them?", options = list("Yes", "No")),
                                     list(when = "if a lot", stem = "Why?", open_format = "a few words"))))
     b = question_blocks(q)
     h = html_of(doc_html(b))
     t = doc_text(b)
     open = doc_text(question_blocks(full_item(list(stem = "How many?", open_format = "a number of days"))))
     regexpr("Heard of them?", t, fixed = TRUE) < regexpr("Think of last year.", t, fixed = TRUE) &&
       grepl("<strong>How much do you trust each?</strong>", h, fixed = TRUE) &&
       grepl("- A lot\n- Not at all\n\nItems\n\n- The police\n- The courts", t) &&
       regexpr("The courts", t, fixed = TRUE) < regexpr("If a lot: Why?", t, fixed = TRUE) && !grepl("ROTATE", t, fixed = TRUE) &&
       grepl("Answer: a number of days", open, fixed = TRUE)
   }))
ok("a suggested wording tags only what is not in the question as pasted; of the programming, only the new instructions are shown, each tagged, and the full text stays under Details",
   local({
     text = "Q9. How satisfied are you with each? [ROTATE ROWS] [SHOW CARD A] [ASK ALL]\nThe bus / The train / The tram\nVery satisfied / Not satisfied"
     rw = full_item(list(stem = "How satisfied are you with each?", options = list("Very satisfied", "Not satisfied"),
                         rows = list("The bus", "The overground train", "The tram"), programming = "[ROTATE ROWS]"))
     q = list(id = "Q9", pos = 9L, text = text, reviewed = TRUE, summary = "One row named.", rewrite = rw,
              flags = list(list(label = "L", level = "fix", quote = "The train", why = "w", found = TRUE)))
     t = doc_text(fix_blocks(q))
     q2 = q
     q2$rewrite$programming = "[ROTATE ROWS] [show card a]  [RANDOMISE OPTIONS] [ASK ALL] ASK IF USES PUBLIC TRANSPORT"
     same = full_item(list(intro = "How satisfied are you with each?", stem = "How satisfied are you with each?", options = list("Yes", "No")))
     n_in("(changed)", t) == 1L && grepl("- The overground train (changed)", t, fixed = TRUE) && grepl("- The bus\n", t, fixed = TRUE) &&
       !grepl("ROTATE", t, fixed = TRUE) && !grepl("Programming:", t, fixed = TRUE) &&
       grepl("Programming: [ROTATE ROWS]", doc_text(details_blocks(q)), fixed = TRUE) &&
       identical(regmatches(doc_text(fix_blocks(q2)), gregexpr("Programming: [^\n]*", doc_text(fix_blocks(q2))))[[1]],
                 c("Programming: [RANDOMISE OPTIONS] (changed)", "Programming: ASK IF USES PUBLIC TRANSPORT (changed)")) &&
       grepl(paste("Programming:", q2$rewrite$programming), doc_text(details_blocks(q2)), fixed = TRUE) &&
       grepl("<small class=\"text-muted ms-1\">(changed)</small>", html_of(doc_html(fix_blocks(q))), fixed = TRUE) &&
       n_in("How satisfied", doc_text(question_blocks(same))) == 1L
   }))
v_items <- function(obj, checks = c("one_thing", "plain_words"), n = 1L) tryCatch({ reply_validator("items", checks = checks, n_questions = n)(obj); "ok" }, error = conditionMessage)
flag1 <- list(check = "one_thing", stage = "comprehension", level = "fix", quote = "and", why = "Two things.")
rw1 <- list(intro = "", stem = "Q?", options = list("Yes", "No"), rows = list(), open_format = "", programming = "")
q1 <- function(...) { x = list(id = "Q1", flags = list(flag1), summary = "Two things; split.", rewrite = rw1); a = list(...); x[names(a)] = a; list(x) }
qf <- function(...) q1(flags = list(utils::modifyList(flag1, list(...))))
ok("the validator passes a good reply and refuses: more than 8 flags, a why over 30 words, a check not sent, no quote, a bad stage or level, a question missing",
   identical(v_items(list(items = q1())), "ok") &&
     grepl("9 flags; the limit is 8", v_items(list(items = q1(flags = rep(list(flag1), 9))))) &&
     grepl("why of 31 words", v_items(list(items = qf(why = paste(rep("w", 31), collapse = " "))))) &&
     grepl("not in the CHECKLIST", v_items(list(items = qf(check = "made_up")))) &&
     grepl("has no quote", v_items(list(items = qf(quote = "")))) &&
     grepl("stage", v_items(list(items = qf(stage = "memory")))) &&
     grepl("fix or consider", v_items(list(items = qf(level = "minor")))) &&
     grepl("this part has 2", v_items(list(items = q1()), n = 2L)))
ok("the validator takes a summary up to 45 words and refuses one over, holds a rewrite to a question; a fix flag with no rewrite is a failed attempt; no flag needs no rewrite",
   identical(v_items(list(items = q1(summary = paste(rep("w", 45), collapse = " ")))), "ok") &&
     grepl("summary of 46 words", v_items(list(items = q1(summary = paste(rep("w", 46), collapse = " "))))) &&
     grepl("has a fix flag and no rewrite", v_items(list(items = list(list(id = "Q1", flags = list(flag1), summary = "s", rewrite = NULL))))) &&
     grepl("neither options nor an open_format", v_items(list(items = q1(rewrite = replace(rw1, "options", list(list())))))) &&
     grepl("rewrite: 'stem' must be a non-empty string", v_items(list(items = q1(rewrite = replace(rw1, "stem", "")))), fixed = TRUE) &&
     grepl("'rewrite' must be an object or null", v_items(list(items = q1(rewrite = "Q? Yes / No"))), fixed = TRUE) &&
     grepl("'summary' is missing", v_items(list(items = list(list(id = "Q1", flags = list(), rewrite = NULL)))), fixed = TRUE) &&
     identical(v_items(list(items = list(list(id = "Q1", flags = list(), summary = "", rewrite = NULL)))), "ok") &&
     identical(v_items(list(items = q1(flags = list(replace(flag1, "level", "consider")), rewrite = NULL))), "ok"))
ok("the instrument validator refuses more than three points and a point with no question",
   local({
     p = list(check = "scale_consistency", stage = "reporting", level = "fix", questions = list("Q1"), why = "x")
     v = function(o) tryCatch({ reply_validator("instrument", checks = "scale_consistency")(o); "ok" }, error = conditionMessage)
     identical(v(list(instrument = list(p))), "ok") && grepl("limit is 3", v(list(instrument = rep(list(p), 4)))) &&
       grepl("names no question", v(list(instrument = list(replace(p, "questions", list(list()))))))
   }))

rv2 <- reviewed(long_form, function(text) if (grepl("part 1 of 4", text, fixed = TRUE)) say_status(401) else review_answer(text))
ok("a part that fails leaves its questions not reviewed, never clear; the rest is kept; it can be run again",
   identical(rv2$status, "partial") && sh$questions[[1]]$reviewed &&
     !shape_review(rv2)$questions[[1]]$reviewed && shape_review(rv2)$questions[[16]]$reviewed &&
     local({
       t = review_team()
       llm_clear_counters(llm_session_id())
       again = t$run(rerun_review_part(long_form, t$make_chat, rv2, 1L))
       identical(again$status, "ok") && t$used == 4L && length(again$calls) == 8L &&
         identical(purrr::map_chr(again$calls[7:8], "label"), c("part 1 of 4, run again", "faculty check, run again")) &&
         shape_review(again)$questions[[1]]$reviewed
     }))

# ---- Write questions, on a scripted team ----------------------------------------------------

# Runs Write questions with a team whose answers come from answer(role, text); tests/test_write.R
#   holds the flow's every case.
written <- function(answer, fm = forms$attitudinal) {
  t = scripted_team(answer, format = "anthropic")
  llm_clear_counters(llm_session_id())
  c(t$run(run_write(fm, t$make_chat)), list(team = t))
}
wr <- written(write_answer)
ok("Write questions is a postdoc's draft and a faculty reviewer's edit of it, each in two requests",
   identical(purrr::map_chr(wr$calls, "label"), c("postdoc draft", "faculty check")) && wr$team$used == 4L &&
     identical(wr$verdict$outcome, "agreed") && identical(wr$draft$status, "ok") && identical(wr$refine$status, "ok") &&
     identical(wr$draft$hash, prompt_hash(REF$attitudinal$systems$postdoc, REF$attitudinal$tasks$draft)))
ok("a draft with the wrong number of items is refused each time, and is a failure with the reason",
   local({
     w = written(function(role, text) draft_reply(2))
     identical(w$draft$status, "failed") && grepl("2 items; 3 were asked for", w$draft$error, fixed = TRUE) &&
       w$draft$attempts == 3L && is.null(w$verdict)
   }))
ok("the draft validator refuses more than three requests of the analyst and a why over 30 words",
   local({
     v = function(o) tryCatch({ reply_validator("draft", n_items = 3L)(o); "ok" }, error = conditionMessage)
     d = draft_reply(3)
     identical(v(d), "ok") && grepl("limit is 3", v(replace(d, "needs_from_analyst", list(as.list(letters[1:4]))))) &&
       grepl("why of 31 words", v(local({ d$items[[1]]$why = paste(rep("w", 31), collapse = " "); d })))
   }))
ok("the refine validator: the number asked for, a stem and options or an open format, every part with a stem, changes at most 20 words",
   local({
     v = function(o) tryCatch({ reply_validator("refine", n_items = 3L)(o); "ok" }, error = conditionMessage)
     r = refine_reply()
     identical(v(r), "ok") && grepl("asked for", v(replace(r, "items", list(r$items[1:2])))) &&
       grepl("part 1 has no stem", v(local({ r$items[[1]]$parts[[1]]$stem = ""; r }))) &&
       grepl("changes of 21 words", v(local({ r$items[[2]]$changes = paste(rep("w", 21), collapse = " "); r }))) &&
       grepl("neither options nor an open_format", v(local({ r$items[[3]]$options = list(); r })))
   }))
rf_user <- wr$team$asked[[2]]$text
ok("the faculty reviewer's CHECKLIST is the Check lines of core, generate, the kind's file, the scales and the modes, and it loads edit-items, not write-items",
   local({
     sent = sub(":.*$", "", grep("^[a-z_]+: ", strsplit(strsplit(rf_user, "CHECKLIST\n", fixed = TRUE)[[1]][2], "\n\n", fixed = TRUE)[[1]][1] |>
                                   strsplit("\n", fixed = TRUE) |> unlist(), value = TRUE))
     checks_of = function(file) names(purrr::keep(rfiles[[file]]$reflexes, function(r) !is.na(r$check)))
     setequal(sent, c(checks_of("core.md"), checks_of("generate.md"), checks_of("attitudinal.md"), checks_of("scales.md"), "any_mode", "web", "telephone", "mixed_mode")) &&
       identical(wr$refine$checks, sent) && "edit-items" %in% wr$calls[[2]]$skills && !"write-items" %in% wr$calls[[2]]$skills
   }))
ok("the task sentence for one item has no 'each'; the item limit is 10",
   grepl("Task: Write exactly 1 survey item for the brief, measuring a behaviour or an experience.",
         assemble_message(clean_form(utils::modifyList(forms$behavioral, list(n_items = 1L)))), fixed = TRUE) &&
     identical(clean_form(utils::modifyList(forms$attitudinal, list(n_items = 10L)))$n_items, 10L) &&
     grepl("1 to 10", tryCatch(clean_form(utils::modifyList(forms$attitudinal, list(n_items = 11L))), error = conditionMessage), fixed = TRUE))
wf <- written(function(role, text) if (role == "postdoc") draft_reply(3) else say_status(500))
ok("when the faculty reviewer's call fails outright, the page shows the draft, with no verdict",
   identical(wf$verdict$outcome, "none") && is.null(wf$refine) && identical(final_reply(wf), wf$draft$reply))

ok("every reference prompt is reproduced character for character, and the skill files are the ones it was written with",
   identical(names(REF), c(names(forms), "rules_before", "skills_sha", "_meta")) &&
     identical(purrr::map(forms, ref_now), REF[names(forms)]) && identical(skill_shas(), REF$skills_sha))
# The same forms, entered as fields on a state, give the same form and so the same prompts.
form_from_fields <- function(fm) {
  s = shiny::reactiveValues(fields = fields_init(APP_FIELDS), log = list(), chat_log = list(), results_shown = FALSE)
  shiny::isolate({
    job = if (fm$task == "evaluate") "evaluate" else "write"
    vals = c(list(job = job), if (job == "write") list(kind = fm$task), fm[setdiff(names(fm), "task")])
    probs = unlist(purrr::imap(vals, function(v, id) field_set(s, APP_FIELDS, id, v, by = "analyst")))
    if (length(probs)) stop(paste(probs, collapse = " "))
    fields_form(s)
  })
}
ok("the forms entered as fields give the same cleaned form, and so the reference prompts",
   all(purrr::map_lgl(forms, function(fm) identical(form_from_fields(fm), clean_form(fm)))) &&
     identical(purrr::map(purrr::map(forms, form_from_fields), ref_now), REF[names(forms)]))

# ---- the screens -------------------------------------------------------------------------

ok("three pages: Start here, Questions (both jobs), Methodology",
   all(purrr::map_lgl(c("Start here", "Questions", "Methodology"), function(t) grepl(paste0("data-value=\"", t, "\""), page$html, fixed = TRUE))) &&
     !grepl("data-value=\"Evaluate questions\"", page$html, fixed = TRUE) && grepl("app-tool-questionr", page$html, fixed = TRUE))

source(file.path("tests", "contract.R"), local = TRUE)
contract <- contract_check(".")
if (!all(contract$ok)) print(contract[!contract$ok, c("rule", "detail")])
ok("the contract test passes, all seventeen rules", nrow(contract) == 17L && all(contract$ok))

# The short box: a standard form of each task gives at most 150 words, and the box never holds the
#   system prompt, the checklist, the reply format or the pasted questions.
box_words <- purrr::map_int(c(forms, list(long = utils::modifyList(forms$evaluate, list(questionnaire = long_q)))), function(fm)
  n_words(assemble_message(clean_form(fm))))
ok("the box a standard form gives is at most 150 words for every task (the brief's target is 120)",
   all(box_words <= 150L) && all(box_words > 60L))
long_box <- assemble_message(clean_form(utils::modifyList(forms$evaluate, list(questionnaire = long_q))))
ok("the box holds the persona's first sentence, the task, the brief, the guidelines and one line for the questions, and nothing else",
   startsWith(long_box, persona$first) && grepl("[your 30 questions go here]", long_box, fixed = TRUE) &&
     !grepl("Obviously, high energy bills", long_box, fixed = TRUE) && !grepl("CHECKLIST", long_box, fixed = TRUE) &&
     !grepl("REPLY FORMAT", long_box, fixed = TRUE) && !grepl("REFLEXES", long_box, fixed = TRUE) &&
     !grepl(persona$rest, long_box, fixed = TRUE) &&
     all(purrr::map_lgl(rfiles[["core.md"]]$guidelines$bullets, function(b) grepl(b, long_box, fixed = TRUE))))

ok("the fields: one gated field, message, which the chat cannot set; nor the questionnaire; job alone applies to both jobs",
   identical(purrr::map_chr(purrr::keep(APP_FIELDS, function(f) isTRUE(f$gated)), "id"), "message") &&
     local({
       s = new_state()
       shiny::isolate({
         field_set(s, APP_FIELDS, "job", "evaluate")
         field_set(s, APP_FIELDS, "research_question", "Energy use")
         q0 = field_set(s, APP_FIELDS, "questionnaire", "Q1. Are you well?\nYes / No", by = "chat")
         s$chat_log <- list(list(who = "you", text = "Q1. Are you well?\nYes / No"))
         q = field_set(s, APP_FIELDS, "questionnaire", "Q1. Are you well?\nYes / No", by = "chat")
         field_set(s, APP_FIELDS, "questionnaire", "Q1. Are you well?\nYes / No")
         m = field_set(s, APP_FIELDS, "message", "Review these.", by = "chat")
         w = field_set(s, APP_FIELDS, "construct", "Trust")
         field_clear(s, APP_FIELDS, "questionnaire", "test")
         identical(q0, VERBATIM_REASON) && identical(q, QUESTIONNAIRE_CHAT) && identical(m, MESSAGE_CHAT) &&
           is.null(field_value(s, "questionnaire")) && identical(field_slot(s, "message")$status, "empty") &&
           grepl("does not apply now", w) && identical(field_next(APP_FIELDS, s)$id, "questionnaire")
       })
     }))
ok("a field's check is clean_form()'s: an empty research question, an over-long questionnaire, eleven items",
   local({
     s = new_state()
     shiny::isolate({
       field_set(s, APP_FIELDS, "job", "write")
       grepl("research question is required", field_by_id(APP_FIELDS, "research_question")$check(" ", s)) &&
         grepl("1 to 10", field_set(s, APP_FIELDS, "n_items", 11)) && !length(field_set(s, APP_FIELDS, "n_items", 10)) &&
         local({ field_set(s, APP_FIELDS, "job", "evaluate"); grepl("the limit is 60,000", field_set(s, APP_FIELDS, "questionnaire", strrep("x", 60001))) })
     })
   }))

key_planted <- "sk-planted-0123456789abcdef"
# The analyst's Approve as the strip presses it (chat.R): R's summary recorded as shown, then
#   field_approve(), which confirms what the model is told. The tests of the tab alone use it; the
#   interview tests below press the strip itself.
approve_now <- function(state) shiny::isolate({
  approval_shown(state, "all", approval_rows(APP_FIELDS, state, "all", questionr_summary))
  p = field_approve(state, APP_FIELDS, "all", questionr_summary)
  if (length(p)) stop("Approve was refused: ", paste(p, collapse = " "))
})
app_state <- new_state()
local({
  team = review_team(function(text) {
    out = review_answer(text)
    if (!is.null(out$items)) out$items[[1]]$flags = list(list(check = "plain_words", stage = "comprehension", level = "consider",
                                                              quote = "Are you", why = paste("Leaky", key_planted)))
    out
  })
  team$run(shiny::testServer(mod_questions_server, args = list(state = app_state, make_team = function() team$make_chat), {
    assign(session$token, key_planted, envir = .app_keys)
    set = function(...) purrr::iwalk(list(...), function(v, id) {
      p = field_set(state, APP_FIELDS, id, v, by = "analyst")
      if (length(p)) stop(id, ": ", paste(p, collapse = " "))
    })
    set(job = "evaluate", research_question = "Energy use", population = "Adults", country = NOT_KNOWN, modes = "web", questionnaire = long_q)
    session$flushReact()
    cards = html_of(output$cards)
    msg = field_slot(state, "message")
    ok("once the brief is whole, R assembles what the model is told and proposes it, with why; Run waits for the Approve",
       identical(msg$value, assemble_message(fields_form(state))) && identical(msg$status, "proposed") && identical(msg$by, "R") &&
         identical(msg$why, MESSAGE_WHY) && grepl("Found 30 questions.", cards, fixed = TRUE) &&
         !grepl("confirm_", cards, fixed = TRUE) && !grepl("data-field=\"message\"", cards, fixed = TRUE) &&
         grepl("disabled", html_of(output$run_ui), fixed = TRUE) && grepl("Waits for your Approve", html_of(output$run_ui), fixed = TRUE) &&
         is.null(state$ev))
    set(message = paste(msg$value, "Be extra careful with Q11."))
    approve_now(state)
    session$flushReact()
    ok("the analyst's edit, approved, enables Run", !grepl("disabled", html_of(output$run_ui), fixed = TRUE) &&
         identical(field_slot(state, "message")$status, "confirmed"))
    session$setInputs(run = 1)
    st = state
    h = html_of(output$results)
    b = html_of(output$bottom)
    rows = regmatches(h, gregexpr("(?s)<(details|div) class=\"border-bottom py-1\".*?(?=<(details|div) class=\"border-bottom py-1\"|$)", h, perl = TRUE))[[1]]
    ok("the review page is the bottom line, one row per question in pasted order with its header and chip, and a closed panel on how it was produced",
       regexpr("Bottom line", h, fixed = TRUE) < regexpr("Question 1 (Q1)", h, fixed = TRUE) &&
         !grepl("What to fix first|All questions", h) && length(rows) == 30L &&
         all(purrr::imap_lgl(rows, function(r, i) grepl(paste0("Question ", i, " (Q", i, ")"), r, fixed = TRUE))) &&
         n_in(">Fix</span>", h) == 3L && n_in(">None found</span>", h) == 22L && n_in(">Consider</span>", h) == 5L &&
         grepl("How this was produced", b, fixed = TRUE) && grepl("Calls: 12", b, fixed = TRUE) && !grepl("[0-9a-f]{64}", paste(h, b)) &&
         grepl("The review", html_of(output$ev_card), fixed = TRUE))
    ok("a question with a fix flag is open on its summary and suggested wording; its original and flags are in a closed Details, and a programming text not in the original is shown, tagged",
       local({
         q11 = rows[[11]]
         open = sub("(?s)<details class=\"mb-2\">.*$", "", q11, perl = TRUE)
         startsWith(q11, "<details class=\"border-bottom py-1\" open>") && grepl("Summary of Q11", open, fixed = TRUE) &&
           grepl("<em>Suggested wording</em>", open, fixed = TRUE) && grepl("<strong>Rewrite of Q11</strong>", open, fixed = TRUE) &&
           !grepl("Obviously|greedy|premise", open) && grepl("Programming: ASK ALL", open, fixed = TRUE) && grepl("(changed)", open, fixed = TRUE) &&
           grepl("<summary class=\"small\">Details</summary>", q11, fixed = TRUE) && grepl("<mark>greedy energy companies</mark>", q11, fixed = TRUE) &&
           grepl("Pushes toward one answer: \"greedy energy companies\". The premise is stated as fact", q11, fixed = TRUE)
       }) &&
         startsWith(rows[[1]], "<details class=\"border-bottom py-1\">") && grepl("Leaky", rows[[1]]) &&
         startsWith(rows[[2]], "<div class=\"border-bottom py-1\">") && !grepl("<details", rows[[2]], fixed = TRUE))
    word_of = function(x) see_text(sub("(?s)^.*?<div id=\"[^\"]*word_[a-z]+\"[^>]*>(.*?)</div>\\s*<p class=\"mt-4\".*$", "\\1", x, perl = TRUE))
    word = word_of(b)
    ok("Copy for Word holds the bottom line and, for each question with a fix flag, its header, summary and suggested wording; Include details adds the flags",
       identical(words_of(word), words_of(doc_text(review_blocks(shape_review(st$ev$review), verdict = st$ev$review$verdict)))) &&
         grepl(REVIEW_VERDICT_LINES[["agreed"]], word, fixed = TRUE) &&
         grepl("Question 11 (Q11)", word, fixed = TRUE) && grepl("Summary of Q11", word, fixed = TRUE) &&
         grepl("Rewrite of Q11", word, fixed = TRUE) && !grepl("The premise is stated", word, fixed = TRUE) &&
         !grepl("Question 13", word, fixed = TRUE) && grepl("Include details", b, fixed = TRUE) &&
         local({
           session$setInputs(details = TRUE)
           w2 = word_of(html_of(output$bottom))
           grepl("fix Pushes toward one answer: \"greedy energy companies\". The premise is stated as fact", w2, fixed = TRUE)
         }))
    report = paste(readLines(output$report, encoding = "UTF-8", warn = FALSE), collapse = "\n")
    ok("a key in the session, echoed in a model's reply, is in neither the page, the Word copy nor the report",
       !grepl(key_planted, paste(h, b), fixed = TRUE) && !grepl(key_planted, report, fixed = TRUE) &&
         grepl("[key removed]", report, fixed = TRUE))
    ok("the report, the one download: no classification band, the brief, the message as sent (edited, and said so), the review with its flags, every call with its prompt hash and tokens, the decision log, the limits; an edit is not on the page",
       !grepl("UNCLASSIFIED", report, fixed = TRUE) && !grepl("#b40404", report, fixed = TRUE) && grepl("Evaluate questions: what it was run from", report, fixed = TRUE) &&
         grepl("Research question: Energy use", report, fixed = TRUE) && grepl("Be extra careful with Q11.", report, fixed = TRUE) &&
         grepl("edited by the analyst", report, fixed = TRUE) && grepl("Rewrite of Q11", report, fixed = TRUE) &&
         grepl("The premise is stated as fact", report, fixed = TRUE) &&
         grepl("Question 13 (Q13): Consider", report, fixed = TRUE) && grepl("Question 2 (Q2): None found", report, fixed = TRUE) &&
         grepl("The questionnaire as a whole", report, fixed = TRUE) &&
         all(purrr::map_lgl(st$ev$review$batches, function(x) grepl(x$hash, report, fixed = TRUE))) &&
         length(st$ev$review$batches) == 5L && grepl("Tokens in", report, fixed = TRUE) &&
         grepl("Decision log", report, fixed = TRUE) && grepl("It is not a pretest", report, fixed = TRUE) &&
         !grepl("Stale:", report, fixed = TRUE) && !grepl("get_log", b, fixed = TRUE) &&
         all(purrr::map_lgl(team$asked, function(x) grepl("Be extra careful with Q11.", x$text, fixed = TRUE))) &&
         !grepl("edited", see_text(paste(h, b)), ignore.case = TRUE))
    state$chat_log <- list(list(who = "you", text = "Why is Q11 flagged?"))
    facts = questionr_facts(state)
    ok("the chat's FACTS: the questions R found, the bottom line, each question's chip and flags, the text of the question asked about; never the key; within the stated size",
       grepl("Found 30 questions in the questionnaire: Q1, Q2", facts, fixed = TRUE) &&
         grepl(paste("Bottom line:", bottom_line(shape_review(st$ev$review))[1]), facts, fixed = TRUE) &&
         grepl("Question 11 (Q11): Fix. Flags: Pushes toward one answer (fix): The premise", facts, fixed = TRUE) &&
         grepl("Text of Question 11 (Q11), as pasted: Q11. Obviously", facts, fixed = TRUE) &&
         !grepl("Text of Question 12", facts, fixed = TRUE) && !grepl(key_planted, facts, fixed = TRUE) &&
         nchar(facts) <= FACTS_MAX_CHARS + 60L && !grepl("STALE|stale", facts))
    set(population = "Adults in the town")
    session$flushReact()
    ok("a change to a field the review was run from marks it stale and does not remove it; R re-assembles what the model is told",
       run_stale(state, "evaluate") && grepl("app-card mb-3 stale", html_of(output$ev_card), fixed = TRUE) &&
         grepl("Bottom line", html_of(output$results), fixed = TRUE) && identical(field_slot(state, "message")$status, "proposed") &&
         grepl("(stale:", questionr_facts(state), fixed = TRUE))
    sent_before = team$used
    session$setInputs(run = 2)
    ok("between a brief field changing and the new Approve, the message has no value and Run sends nothing; the report says the review is stale",
       is.null(field_value(state, "message")) && team$used == sent_before &&
         !approval_holds(state, APP_FIELDS, "all") && grepl(RUN_WAITS, html_of(output$run_ui), fixed = TRUE) &&
         identical(state$ev$review, st$ev$review) &&
         grepl("Stale:", paste(readLines(output$report, encoding = "UTF-8", warn = FALSE), collapse = "\n"), fixed = TRUE))
    set(population = "Adults")
    session$flushReact()
    ok("put back, the brief is the one run: R puts back the text that run sent, the analyst's edit included",
       identical(field_slot(state, "message")$value, st$ev$prompt$sent) && identical(field_slot(state, "message")$why, MESSAGE_WHY_RUN))
    approve_now(state)
    set(job = "write", kind = "attitudinal", construct = "Trust in the town council", n_items = 2)
    session$flushReact()
    ok("changing the job alone makes no result stale; the review stays on the page",
       !run_stale(state, "evaluate") && grepl("Bottom line", html_of(output$results), fixed = TRUE) &&
         identical(field_slot(state, "message")$value, assemble_message(fields_form(state))))
  }))
})

local({
  team = scripted_team(write_answer, format = "anthropic")
  st0 = new_state()
  team$run(shiny::testServer(mod_questions_server, args = list(state = st0, make_team = function() team$make_chat), {
    fm = forms$attitudinal
    purrr::iwalk(list(job = "write", kind = "attitudinal", research_question = fm$research_question, construct = fm$construct,
                      population = fm$population, country = fm$country, modes = fm$modes, n_items = 3),
                 function(v, id) field_set(state, APP_FIELDS, id, v, by = "analyst"))
    session$flushReact()
    ok("Write: R assembles the message from the fields, and the postdoc's reference message opens with it",
       identical(field_slot(state, "message")$value, assemble_message(clean_form(fm))) &&
         startsWith(REF$attitudinal$tasks$draft, field_slot(state, "message")$value))
    approve_now(state)
    session$setInputs(run = 1)
    st = state
    h = html_of(output$items_ui)
    r = html_of(output$results_wr)
    before = gsub("(?s)<details.*?</details>", "", h, perl = TRUE)
    ok("the page says how the faculty reviewer's look ended",
       grepl(VERDICT_LINES[["agreed"]], see_text(r), fixed = TRUE) && !grepl("qr-warn", r, fixed = TRUE))
    ok("Write questions: the one sentence, the final items as cards with their part and nothing else visible, a closed Details per item (programming, changes, criteria), Before you field these, and a closed How these were written",
       grepl(WRITE_NOTICE, r, fixed = TRUE) && n_in("card mb-2", h) == 3L && n_in("Remove", h) == 3L &&
         grepl("Why do you trust it?", h, fixed = TRUE) && grepl("Answer: a few words", h, fixed = TRUE) &&
         regexpr("Have you heard of [council]?", h, fixed = TRUE) < regexpr("How much do you trust [council] on 1?", h, fixed = TRUE) &&
         regexpr("How much do you trust [council] on 1?", h, fixed = TRUE) < regexpr("Why do you trust it?", h, fixed = TRUE) &&
         grepl("<em>domain 1</em>", h, fixed = TRUE) && grepl("font-weight: 600;", h, fixed = TRUE) &&
         grepl("The councillors", before, fixed = TRUE) && !grepl("ROTATE ROWS", before, fixed = TRUE) && grepl("ROTATE ROWS", h, fixed = TRUE) &&
         grepl("<h5>Before you field these</h5>", h, fixed = TRUE) && grepl("The council", before, fixed = TRUE) &&
         !grepl("Named both sides|trust in officers|Why 1|Revised|Open question|check", before, ignore.case = TRUE) &&
         grepl("<summary>How these were written</summary>", h, fixed = TRUE) && !grepl("<details[^>]*open", h) &&
         grepl("What the faculty reviewer changed: Named both sides of trust.", h, fixed = TRUE) && grepl("Not covered: trust in officers", h, fixed = TRUE) &&
         grepl("Drafted by claude-test as the postdoc; edited by claude-test as the faculty reviewer.", h, fixed = TRUE) && n_in("Criteria applied:", h) == 3L && n_in("<summary class=\"small\">Details</summary>", h) == 3L &&
         grepl("Programming: ROTATE ROWS", h, fixed = TRUE))
    word = see_text(sub("(?s)^.*?<div id=\"[^\"]*word_wr\"[^>]*>(.*?)</div>\\s*<p class=\"mt-4\".*$", "\\1", html_of(output$bottom_wr), perl = TRUE))
    ok("the Word copy is the one sentence, the verdict, the items as laid out on the page, and Before you field these",
       identical(words_of(word), words_of(see_text(paste(r, before)))) &&
         identical(words_of(word), words_of(doc_text(draft_blocks(final_items(st$wr_items, st$wr_edits), list("The council's name"),
                                                                  verdict = VERDICT_LINES[["agreed"]])))) &&
         grepl("Distrust a lot", word, fixed = TRUE) && grepl("The councillors", word, fixed = TRUE) && !grepl("ROTATE", word, fixed = TRUE))
    facts = questionr_facts(state)
    ok("after a write run, FACTS hold the final items and what the editor changed",
       grepl("THE WRITTEN ITEMS:", facts, fixed = TRUE) && grepl("Distrust a lot", facts, fixed = TRUE) &&
         grepl("What the faculty reviewer changed: Named both sides of trust.", facts, fixed = TRUE) &&
         grepl(VERDICT_LINES[["agreed"]], facts, fixed = TRUE))
    session$setInputs(ed_1_p2_stem = "Have you ever heard of [council]?", ed_1_p1_o1 = "unused", ed_1_p2_o2 = "Not sure", ed_3_r2 = "")
    session$flushReact()
    wb = html_of(output$bottom_wr)
    ok("a filter part is drawn above the stem in Copy for Word too, and a part's stem and options are edited like the item's",
       regexpr("Have you ever heard of [council]?", wb, fixed = TRUE) > 0L &&
         regexpr("Have you ever heard of [council]?", wb, fixed = TRUE) < regexpr("How much do you trust [council] on 1?", wb, fixed = TRUE) &&
         grepl("Not sure", wb, fixed = TRUE) && !grepl("unused", wb, fixed = TRUE) &&
         grepl("If a great deal: Why do you trust it?", wb, fixed = TRUE) &&
         identical(final_items(st$wr_items, st$wr_edits)[[1]]$parts[[2]]$options, list("Yes", "Not sure")) &&
         identical(final_items(st$wr_items, st$wr_edits)[[3]]$rows, list("The mayor")) && !grepl("The councillors", wb, fixed = TRUE))
    session$setInputs(remove = "2")
    session$flushReact()
    ok("Remove takes an item out, and out of the Word copy", n_in("card mb-2", html_of(output$items_ui)) == 2L &&
         !grepl("on 2?", html_of(output$bottom_wr), fixed = TRUE) && grepl("on 3?", html_of(output$bottom_wr), fixed = TRUE))
    report = paste(readLines(output$report, encoding = "UTF-8", warn = FALSE), collapse = "\n")
    ok("the report holds the written items as edited, the message, the verdict, both turns with their hashes, and no review",
       grepl("Write questions: the result", report, fixed = TRUE) && grepl("Not sure", report, fixed = TRUE) &&
         !grepl("The councillors", report, fixed = TRUE) && grepl(WRITE_NOTICE, report, fixed = TRUE) &&
         grepl(st$wr$draft$hash, report, fixed = TRUE) && grepl(st$wr$refine$hash, report, fixed = TRUE) &&
         grepl("postdoc draft", report, fixed = TRUE) && grepl("faculty check", report, fixed = TRUE) &&
         grepl("Calls: 4", report, fixed = TRUE) && grepl(VERDICT_LINES[["agreed"]], see_text(report), fixed = TRUE) &&
         grepl("As sent: the text the tool assembled", report, fixed = TRUE) && !grepl("Evaluate questions:", report, fixed = TRUE))
  }))
})

# A faculty reviewer who does not agree, after one revision.
local({
  team = scripted_team(function(role, text) if (role == "postdoc") draft_reply(3) else revise_reply(2L), format = "anthropic")
  st0 = new_state()
  team$run(shiny::testServer(mod_questions_server, args = list(state = st0, make_team = function() team$make_chat), {
    purrr::iwalk(list(job = "write", kind = "attitudinal", research_question = "Trust", construct = "Trust in the council",
                      n_items = 3, population = "Adults", country = NOT_KNOWN, modes = NOT_DECIDED), function(v, id) field_set(state, APP_FIELDS, id, v, by = "analyst"))
    session$flushReact()
    llm_clear_counters(session$token)
    approve_now(state)
    session$setInputs(run = 1)
    st = state
    r = html_of(output$results_wr)
    h = html_of(output$items_ui)
    cards = strsplit(h, "card mb-2", fixed = TRUE)[[1]][-1]
    objection = "The faculty reviewer does not agree: It measures satisfaction, not trust."
    ok("when the faculty reviewer does not agree, the page says the items are not edited, with the objection beside its item",
       team$used == 6L && grepl("qr-warn", r, fixed = TRUE) && grepl("not edited", see_text(r), fixed = TRUE) &&
         length(cards) == 3L && grepl(objection, cards[[2]], fixed = TRUE) && !grepl("does not agree", paste(cards[-2], collapse = ""), fixed = TRUE) &&
         !grepl("Criteria applied:", h, fixed = TRUE) && !grepl("edited by claude", h, fixed = TRUE))
    report = paste(readLines(output$report, encoding = "UTF-8", warn = FALSE), collapse = "\n")
    word = html_of(output$bottom_wr)
    ok("the report and the Word copy carry the verdict and the objection, and never call the items edited",
       grepl(objection, see_text(report), fixed = TRUE) && grepl(objection, see_text(word), fixed = TRUE) &&
         grepl("postdoc revision", report, fixed = TRUE) && grepl("faculty second check", report, fixed = TRUE) &&
         grepl(WRITE_NOTICE_UNEDITED, see_text(report), fixed = TRUE) && !grepl(WRITE_NOTICE, report, fixed = TRUE) &&
         grepl("Calls: 6", report, fixed = TRUE))
    ok("and so do the chat's FACTS", grepl(objection, questionr_facts(state), fixed = TRUE) &&
         grepl(VERDICT_LINES[["disagreed"]], questionr_facts(state), fixed = TRUE))
  }))
})
ok("no key is anywhere on the page", !grepl(key_planted, page$html, fixed = TRUE))


# ---- the interview: R's summary, Approve, Run, start over (phase T8) ----------------------------

# app.R's server gives the chat QuestionR's step after Approve and its summary words.
ok("app.R's chat has questionr_approved() and questionr_summary()",
   local({
     srv = purrr::detect(as.list(parse("app.R", keep.source = FALSE)), function(e)
       is.call(e) && identical(as.character(e[[1]]), "<-") && identical(as.character(e[[2]]), "server"))
     cl = purrr::detect(as.list(srv[[3]][[3]])[-1], function(e) is.call(e) && identical(as.character(e[[1]]), "mod_chat_server"))
     !is.null(cl) && identical(cl$approved, as.name("questionr_approved")) &&
       identical(cl$summary_extra, as.name("questionr_summary")) && identical(cl$go_to, as.name("questionr_go_to"))
   }))

# The modules as app.R's server runs them, with a stub interviewer (counted) and a fake model for
#   Run: nothing reaches a network.
#   state is made inside the server, as in app.R, so the tests below can read it.
interview_server <- function(new, ask, make_team) function(input, output, session) {
  state <- new
  mod_fields_server("fields", state, APP_FIELDS)
  mod_chat_server("chat", state, APP_FIELDS, questionr_facts, ask = ask,
                  approved = questionr_approved, summary_extra = questionr_summary, go_to = questionr_go_to)
  mod_questions_server("questions", state, make_team = function() make_team)
}
# A field filled by hand, through its card (fields module), and a field filled by its ticks.
hand_set <- function(session, id, value)
  do.call(session$setInputs, rlang::set_names(list(value, stats::runif(1)), c(paste0("fields-in_", id), paste0("fields-use_", id))))
tick_set <- function(session, id, value)
  do.call(session$setInputs, rlang::set_names(list(value, stats::runif(1)), c(paste0("questions-tick_", id), paste0("questions-use_ticks_", id))))
summaries_of <- function(state) purrr::keep(shiny::isolate(state$chat_log), function(m) identical(m$who, "tool") && startsWith(m$text %||% "", SUMMARY_HEAD))
fields_drawn <- function(h) unique(sub("^data-field=\"([^\"]+)\"$", "\\1", regmatches(h, gregexpr("data-field=\"[^\"]+\"", h))[[1]]))
row_cols <- c("id", "label", "value", "waiting")
# The evaluate brief every interview test below fills: every field of the job.
eval_brief <- list(job = "evaluate", research_question = "Energy use at home", population = "Adults", country = "[country]")
hand_rows <- NULL

local({
  team = review_team()
  asked = 0L
  stub = function(prompt, system_prompt) { asked <<- asked + 1L; list(type = "ask", text = "Which one?", field = "job") }
  team$run(shiny::testServer(interview_server(new_state(), stub, team$make_chat), {
    session$flushReact()
    llm_clear_counters(session$token)
    tab = function() html_of(output[["questions-cards"]])
    run_ui = function() html_of(output[["questions-run_ui"]])
    nokey = tab()
    ok("with no key the tab says so before its Fill in by hand link, and draws no field",
       grepl(HAND_NO_KEY, nokey, fixed = TRUE) &&
         regexpr(HAND_NO_KEY, nokey, fixed = TRUE) < regexpr("app-hand-link", nokey, fixed = TRUE) && !length(fields_drawn(nokey)))
    # The hand route, with no key: every field of the evaluate job by hand.
    session$setInputs(`fields-hand_open` = 1)
    opened = tab()
    purrr::iwalk(eval_brief, function(v, id) hand_set(session, id, v))
    tick_set(session, "modes", "web")
    tick_set(session, "kinds", c("attitudinal", "behavioral"))
    session$setInputs(`fields-hand_close` = 1)
    state$key_ok <- TRUE
    session$flushReact()
    closed = tab()
    ok("Fill in by hand opens the job and brief cards; closed, with a key, the questionnaire box is on the tab and no brief card is",
       all(c("job", "research_question") %in% fields_drawn(opened)) && identical(fields_drawn(closed), "questionnaire") &&
         grepl("app-hand-link", closed, fixed = TRUE) && !grepl(HAND_NO_KEY, closed, fixed = TRUE) &&
         grepl("The questionnaire", closed, fixed = TRUE) && !grepl("The brief", closed, fixed = TRUE))
    hand_set(session, "questionnaire", long_q)
    session$flushReact()
    msg = field_slot(state, "message")
    sm = summaries_of(state)
    txt = if (length(sm)) sm[[1]]$text else ""
    hand_rows <<- shiny::isolate(state$summaries$all$rows)
    ok("the brief whole, R assembles the full request and posts one summary, with no model call: each brief field, the questionnaire as N questions and the first, and last where the full request is, with none of its text",
       identical(msg$status, "proposed") && identical(msg$by, "R") && length(sm) == 1L && asked == 0L &&
         grepl("Research question: Energy use at home", txt, fixed = TRUE) &&
         grepl("Country: [country]", txt, fixed = TRUE) &&
         grepl("Kinds of question in the questionnaire: attitudinal, behavioral", txt, fixed = TRUE) &&
         grepl("Questions with their response options: 30 questions; the first: Q1. ", txt, fixed = TRUE) &&
         !grepl(substr(split_questions(long_q)[[2]], 1L, 30L), txt, fixed = TRUE) &&
         endsWith(txt, MESSAGE_ON_TAB) && !grepl("Task:", txt, fixed = TRUE) && !grepl("waiting for your Approve", txt, fixed = TRUE) &&
         !grepl(substr(read_reflex_file("core.md")$guidelines[[1]], 1L, 30L), txt, fixed = TRUE) &&
         identical(utils::tail(hand_rows$id, 1L), "message"))
    session$setInputs(`questions-run` = 1)
    ok("Run is disabled until Approve, and pressed anyway it sends nothing",
       grepl("disabled", run_ui(), fixed = TRUE) && team$used == 0L && is.null(state$ev) && grepl(RUN_WAITS, run_ui(), fixed = TRUE))
    session$setInputs(`chat-approve` = 1)
    approved = field_slot(state, "message")$value
    last = utils::tail(shiny::isolate(state$chat_log), 1L)[[1]]
    ok("Approve on the strip confirms what the model is told, says Run is ready, and enables Run",
       identical(field_slot(state, "message")$status, "confirmed") && approval_holds(state, APP_FIELDS, "all") &&
         any(purrr::map_lgl(state$log, function(x) identical(x$field, "message") && identical(x$event, "confirmed by Approve"))) &&
         identical(last$text, paste(APPROVED_LINE, RUN_STATUS$evaluate[["approved"]])) && !grepl("disabled", run_ui(), fixed = TRUE))
    session$setInputs(`questions-run` = 2)
    ok("Run sends exactly the approved text: every call of the postdoc's carries it",
       !is.null(state$ev) && identical(state$ev$prompt$sent, approved) && length(team$asked) == 6L &&
         all(purrr::map_lgl(team$asked[1:5], function(x) grepl(approved, x$text, fixed = TRUE))))
    # An edit of what the model is told after the approval ends it.
    session$setInputs(`fields-hand_open` = 2)
    hand_set(session, "message", paste(approved, "Be brief."))
    session$flushReact()
    sm2 = summaries_of(state)
    n_calls = length(team$asked)
    session$setInputs(`questions-run` = 3)
    ok("a message edit after the approval disables Run, and R posts a new summary saying what changed",
       !approval_holds(state, APP_FIELDS, "all") && grepl("disabled", run_ui(), fixed = TRUE) && length(team$asked) == n_calls &&
         length(sm2) == 2L && grepl("Since your last Approve: Changed: the full request.", sm2[[2]]$text, fixed = TRUE) &&
         grepl(MESSAGE_EDITED, sm2[[2]]$text, fixed = TRUE) && !grepl("Be brief.", sm2[[2]]$text, fixed = TRUE))
    session$setInputs(`chat-approve` = 2)
    session$setInputs(`questions-run` = 4)
    ok("approved again, Run sends the edited text",
       identical(state$ev$prompt$sent, paste(approved, "Be brief.")) &&
         all(purrr::map_lgl(team$asked[-seq_len(n_calls)], function(x) grepl("Be brief.", x$text, fixed = TRUE))))
    # Start over: the result stays, stale, and stays in the report; the same brief is assembled again.
    ev = state$ev
    session$setInputs(`chat-restart` = 1)
    session$setInputs(`chat-restart_yes` = 1)
    report = paste(readLines(output[["questions-report"]], encoding = "UTF-8", warn = FALSE), collapse = "\n")
    ok("after a start over every field is empty, and the review stays on the page, stale, and in the report",
       all(purrr::map_lgl(state$fields, function(s) identical(s$status, "empty"))) && identical(state$ev, ev) &&
         is.null(state$message_key) && run_stale(state, "evaluate") &&
         grepl("app-card mb-3 stale", html_of(output[["questions-ev_card"]]), fixed = TRUE) &&
         grepl("Stale:", report, fixed = TRUE) && grepl("Evaluate questions: the result", report, fixed = TRUE) &&
         grepl("disabled", run_ui(), fixed = TRUE))
    n_sm = length(summaries_of(state))
    purrr::iwalk(eval_brief, function(v, id) hand_set(session, id, v))
    tick_set(session, "modes", "web")
    tick_set(session, "kinds", c("attitudinal", "behavioral"))
    hand_set(session, "questionnaire", long_q)
    session$flushReact()
    ok("the same brief typed again after the start over is assembled again, and R posts its summary again",
       identical(field_slot(state, "message")$status, "proposed") && identical(field_slot(state, "message")$by, "R") &&
         identical(field_slot(state, "message")$value, ev$prompt$sent) && length(summaries_of(state)) == n_sm + 1L)
  }))
})

# Not known and not decided are nothing in the prompts: the reference prompts are the same, character
#   for character, with them filled in.
local({
  unknown = list(population = NOT_KNOWN, country = NOT_KNOWN, modes = NOT_DECIDED)
  made = purrr::map(forms, function(fm) isolate({
    s = new_state()
    job = if (identical(fm$task, "evaluate")) "evaluate" else "write"
    values = c(list(job = job), if (job == "write") list(kind = fm$task), fm[setdiff(names(fm), "task")])
    values = c(values, unknown[setdiff(names(unknown), names(values))])
    purrr::iwalk(values, function(v, id) field_set(s, APP_FIELDS, id, v, by = "analyst"))
    prompt_of(fields_form(s))
  }))
  ok("not known and not decided, filled in, give the reference prompts character for character",
     identical(made, purrr::map(forms, prompt_of)))
})

# The chat asks for who, where and how: one answer fills the population and the country.
local({
  replies = list(list(type = "set", text = "Good, a group that knows the subject.", field = "population", value = "Pit masters",
                      also = list(list(field = "country", value = "Argentina"))))
  stub = function(prompt, system_prompt) replies[[1]]
  shiny::testServer(interview_server(new_state(), stub, NULL), {
    state$key_ok <- TRUE
    session$flushReact()
    purrr::iwalk(list(job = "write", research_question = "What makes for great smoked brisket", kind = "attitudinal",
                      construct = "Smoked brisket flavors", n_items = 5), function(v, id) hand_set(session, id, v))
    before = field_ask(field_next(APP_FIELDS, state), state)
    session$setInputs(`chat-chat_user_input` = "Pit masters in Argentina")
    last = utils::tail(state$chat_log, 1L)[[1]]
    ok("one answer fills the population and the country, and the next question is the mode",
       identical(before, ASK_POPULATION_COUNTRY) && identical(field_value(state, "population"), "Pit masters") &&
         identical(field_value(state, "country"), "Argentina") && is.null(last$note) &&
         identical(last$text, paste(replies[[1]]$text, field_by_id(APP_FIELDS, "modes")$ask)))
  })
})

# A change to the brief after the Approve: one new summary, naming what changed, without the old request.
local({
  team = review_team()
  stub = function(prompt, system_prompt) list(type = "ask", text = "Which one?", field = "job")
  team$run(shiny::testServer(interview_server(new_state(), stub, team$make_chat), {
    session$flushReact()
    purrr::iwalk(eval_brief, function(v, id) hand_set(session, id, v))
    tick_set(session, "modes", "web")
    hand_set(session, "questionnaire", long_q)
    session$flushReact()
    session$setInputs(`chat-approve` = 1)
    old = field_slot(state, "message")$value
    hand_set(session, "population", "Retirees")
    session$flushReact()
    sm = summaries_of(state)
    new = if (length(sm) == 2L) sm[[2]]$text else ""
    ok("a population change after the Approve brings exactly one new summary, 'Changed: target population.', without the old request",
       length(sm) == 2L && grepl("Since your last Approve: Changed: target population.", new, fixed = TRUE) &&
         grepl("Target population: Retirees", new, fixed = TRUE) && !grepl("Adults", new, fixed = TRUE) &&
         !grepl("Task:", new, fixed = TRUE) && !identical(field_slot(state, "message")$value, old))
  }))
})

# The same brief through the interview: the chat sets each field from what the analyst typed, and
#   the analyst pastes the questions in their box. It reaches the same summary as the hand route.
local({
  replies = list(list(field = "job", value = "evaluate"), list(field = "research_question", value = "Energy use at home"),
                 list(field = "population", value = "Adults"), list(field = "country", value = "[country]"),
                 list(field = "modes", value = list("web")), list(field = "kinds", value = list("attitudinal", "behavioral")))
  k = 0L
  stub = function(prompt, system_prompt) { k <<- k + 1L; c(list(type = "set", text = "Noted."), replies[[k]]) }
  shiny::testServer(interview_server(new_state(), stub, NULL), {
    state$key_ok <- TRUE
    session$flushReact()
    purrr::walk(c("Evaluate the questions I have.", "Energy use at home", "Adults", "[country]", "Web only.", "Attitudinal and behavioral."),
                function(m) session$setInputs(`chat-chat_user_input` = m))
    hand_set(session, "questionnaire", long_q)
    session$flushReact()
    rows = shiny::isolate(state$summaries$all$rows)
    ok("the interview fills the brief (set by the chat) and reaches the same summary as the hand route",
       k == 6L && identical(field_slot(state, "research_question")$by, "chat") && identical(field_slot(state, "kinds")$by, "chat") &&
         !is.null(rows) && !is.null(hand_rows) && identical(rows[, row_cols], hand_rows[, row_cols]) &&
         identical(rows$by[rows$id == "research_question"], "the chat"))
  })
})

# The whole write interview, from recorded replies: they prove the plumbing, not the judgement. The
#   replies are what a live model is asked to give; the questions are the tool's own.
BRISKET_MISMATCH <- paste("One thing to settle: behavioral items ask what people do, while flavors sound like something they",
                          "perceive. Do you want what they do, or what they think of the flavors?")
brisket_set <- function(text, field, value, ...) list(type = "set", text = text, field = field, value = value, ...)
brisket_replies <- list(
  "Write" = brisket_set("Happy to help.", "job", "write"),
  "What makes for great smoked brisket" = brisket_set("Great topic.", "research_question", "What makes for great smoked brisket"),
  "Behaviros" = brisket_set("Behavioral, good.", "kind", "behavioral"),
  "Smoked brisket Flavors" = brisket_set(BRISKET_MISMATCH, "construct", "Smoked brisket Flavors"),
  "What they think of them" = brisket_set("Attitudinal, then.", "kind", "attitudinal"),
  "5" = brisket_set("Five items, good.", "n_items", 5),
  "Pit masters in Argentina" = brisket_set("Good, a group that knows the subject.", "population", "Pit masters",
                                           also = list(list(field = "country", value = "Argentina"))),
  "Face-to-face" = brisket_set("Face-to-face, good.", "modes", list("face_to_face")))
brisket_stub <- function(prompt, system_prompt) {
  said = sub("(?s)^.*\nMESSAGE\n<<<\n(.*)\n>>>$", "\\1", prompt, perl = TRUE)
  brisket_replies[[said]] %||% list(type = "cannot", text = "No recorded reply.")
}
chat_said <- function(state) utils::tail(purrr::keep(shiny::isolate(state$chat_log), function(m) m$who %in% c("chat", "tool")), 1L)[[1]]
talk <- function(session, text) session$setInputs(`chat-chat_user_input` = text)
transcript <- function(state) purrr::walk(shiny::isolate(state$chat_log), function(m)
  cat("    ", if (m$who %in% c("you", "suggestion")) "You: " else "Chat: ", m$text,
      if (!is.null(m$note)) paste0("\n      [note] ", m$note), "\n", sep = ""))

brisket_replies[["Where are the new items?"]] <- list(type = "explain",
  text = "They have not been written yet. Press Run on the Questions tab and the tool writes them.")
brisket_replies[["And now, where are they?"]] <- list(type = "explain", text = "They are on the Questions tab, under The items.")
brisket_prompt <- ""
local({
  asks = function(id, state) field_ask(field_by_id(APP_FIELDS, id), state)
  team = scripted_team(function(role, text) if (role == "postdoc") draft_reply(5) else approve_reply(5), format = "anthropic")
  stub = function(prompt, system_prompt) { brisket_prompt <<- prompt; brisket_stub(prompt, system_prompt) }
  team$run(shiny::testServer(interview_server(new_state(), stub, team$make_chat), {
    state$key_ok <- TRUE
    session$flushReact()
    talk(session, "Write")
    talk(session, "What makes for great smoked brisket")
    talk(session, "Behaviros")
    talk(session, "Smoked brisket Flavors")
    ok("a kind and a construct that do not fit: the construct is set and the reply's own question is the only one",
       identical(field_value(state, "construct"), "Smoked brisket Flavors") && identical(chat_said(state)$text, BRISKET_MISMATCH) &&
         is.null(chat_said(state)$note))
    talk(session, "What they think of them")
    ok("the answer changes the kind, and the next question asks for the number of items",
       identical(field_value(state, "kind"), "attitudinal") &&
         identical(chat_said(state)$text, paste("Attitudinal, then.", asks("n_items", state))))
    talk(session, "5")
    talk(session, "Pit masters in Argentina")
    talk(session, "Face-to-face")
    session$flushReact()
    log = shiny::isolate(state$chat_log)
    n = length(log)
    ok("every field filled: the closing line, then one summary with no text of the full request",
       identical(log[[n - 1L]]$text, paste("Face-to-face, good.", asks("message", state))) &&
         length(summaries_of(state)) == 1L && identical(log[[n]]$text, summaries_of(state)[[1]]$text) &&
         !grepl("Task:", log[[n]]$text, fixed = TRUE))
    llm_clear_counters(session$token)
    calls = state$chat_calls
    strip = function() html_of(output[["chat-strip"]])
    ok("no button to Run before the Approve", !grepl("app-go-to", strip(), fixed = TRUE) && is.null(questionr_go_to(state)))
    session$setInputs(`chat-approve` = 1)
    ok("Approve says that nothing has been written yet, and makes no call: no run starts",
       identical(chat_said(state)$text, paste(APPROVED_LINE, RUN_STATUS$write[["approved"]])) && team$used == 0L &&
         is.null(state$wr) && identical(state$chat_calls, calls))
    drawn = strip()
    session$setInputs(`chat-go_to` = 1)
    ok("after the Approve the strip draws the button to Run; pressing it runs nothing",
       grepl("app-go-to", drawn, fixed = TRUE) && grepl(GO_TO_RUN, drawn, fixed = TRUE) && team$used == 0L && is.null(state$wr))
    talk(session, "Where are the new items?")
    ok("asked where the items are before a run, the model is given where things stand, and its reply is shown",
       grepl(paste("WHERE THINGS STAND:", RUN_STATUS$write[["approved"]]), brisket_prompt, fixed = TRUE) &&
         !grepl("No questionnaire applied.", brisket_prompt, fixed = TRUE) &&
         identical(chat_said(state)$text, brisket_replies[["Where are the new items?"]]$text) && team$used == 0L)
    transcript(state)
    session$setInputs(`questions-run` = 1)
    ok("once the items are written the button is gone", !grepl("app-go-to", strip(), fixed = TRUE))
    talk(session, "And now, where are they?")
    ok("after a run the prompt says the items are on the tab",
       identical(state$wr$draft$status, "ok") &&
         grepl(paste("WHERE THINGS STAND:", RUN_STATUS$write[["done"]]), brisket_prompt, fixed = TRUE) &&
         identical(chat_said(state)$text, brisket_replies[["And now, where are they?"]]$text))
  }))
})

# Where things stand, case by case, for both jobs.
local({
  cases = function(job, values, result) isolate({
    s = new_state()
    set = function(v) purrr::iwalk(v, function(x, id) field_set(s, APP_FIELDS, id, x, by = "analyst"))
    build = function() { assemble_message_field(s); approve_now(s) }
    set(c(list(job = job), values))
    assemble_message_field(s)
    new = run_status(s)
    build()
    approved = run_status(s)
    f = fields_form(s)
    run = c(list(form = f, prompt = list(assembled = assemble_message(f), sent = field_value(s, "message"))), result$ok)
    if (job == "evaluate") s$ev <- run else s$wr <- run
    done = run_status(s)
    if (job == "evaluate") s$ev <- utils::modifyList(run, result$failed) else s$wr <- utils::modifyList(run, result$failed)
    failed = run_status(s)
    if (job == "evaluate") s$ev <- run else s$wr <- run
    set(list(population = "Someone else"))
    assemble_message_field(s)
    stale = run_status(s)
    approve_now(s)
    c(new = new, approved = approved, done = done, failed = failed, stale = stale, stale_approved = run_status(s))
  })
  common = list(research_question = "Energy use", population = "Adults", country = NOT_KNOWN, modes = "web")
  got = list(
    write = cases("write", c(common, list(kind = "attitudinal", construct = "Trust", n_items = 3)),
                  list(ok = list(draft = list(status = "ok")), failed = list(draft = list(status = "failed")))),
    evaluate = cases("evaluate", c(common, list(questionnaire = long_q)),
                     list(ok = list(review = list(status = "ok")), failed = list(review = list(status = "failed")))))
  ok("where things stand: not approved, approved and not run, run, failed, and from an earlier brief, for writing and reviewing",
     all(purrr::map_lgl(c("write", "evaluate"), function(j) identical(got[[j]], RUN_STATUS[[j]][names(got[[j]])]))))
})

# Through the interview, the reference briefs still give the reference prompts, character for
#   character: the hand route, the strip's Approve, then Run.
local({
  team = review_team()
  fm = forms$evaluate
  stub = function(prompt, system_prompt) list(type = "ask", text = "Which one?", field = "job")
  team$run(shiny::testServer(interview_server(new_state(), stub, team$make_chat), {
    session$flushReact()
    llm_clear_counters(session$token)
    purrr::iwalk(list(job = "evaluate", research_question = fm$research_question, population = fm$population, country = NOT_KNOWN),
                 function(v, id) hand_set(session, id, v))
    tick_set(session, "modes", fm$modes)
    hand_set(session, "questionnaire", fm$questionnaire)
    session$flushReact()
    session$setInputs(`chat-approve` = 1)
    session$setInputs(`questions-run` = 1)
    ok("Evaluate through the interview: Approve, then Run sends the reference prompts, character for character",
       identical(purrr::map_chr(team$asked[seq_along(REF$evaluate$tasks)], "text"),
                 unname(paste0(unlist(REF$evaluate$tasks), "\n\n", QR_JSON_QUOTE_RULE))) &&
         identical(unname(purrr::map_chr(team$chats, function(x) x$get_system_prompt())),
                   unname(unlist(REF$evaluate$systems[team$roles]))))
  }))
})
local({
  team = scripted_team(write_answer, format = "anthropic")
  fm = forms$attitudinal
  team$run(shiny::testServer(interview_server(new_state(), function(prompt, system_prompt) list(type = "ask", text = "Which one?", field = "job"),
                                              team$make_chat), {
    session$flushReact()
    purrr::iwalk(list(job = "write", kind = "attitudinal", population = fm$population, country = fm$country), function(v, id) hand_set(session, id, v))
    tick_set(session, "modes", fm$modes)
    purrr::iwalk(list(research_question = fm$research_question, construct = fm$construct, n_items = fm$n_items), function(v, id) hand_set(session, id, v))
    session$flushReact()
    rows = shiny::isolate(state$summaries$all$rows)
    ok("Write by hand: every field of the job reaches R's summary, what the model is told last",
       !is.null(rows) && identical(rows$id, c("job", "research_question", "kind", "construct", "n_items", "population", "country", "modes", "message")) &&
         all(rows$value[rows$id != "message"] != "not given") && isTRUE(utils::tail(rows$waiting, 1L)))
    llm_clear_counters(session$token)
    session$setInputs(`chat-approve` = 1)
    ok("Approve alone sends nothing for Write: Run stays the analyst's", team$used == 0L && is.null(state$wr))
    session$setInputs(`questions-run` = 1)
    first = team$bodies[[1]]
    ok("Write through the interview: Approve, then Run sends the postdoc's reference prompt, character for character",
       !is.null(state$wr) && team$used == 4L &&
         identical(message_text(first$messages[[1]]), paste0(REF$attitudinal$tasks$draft, "\n\n", QR_JSON_QUOTE_RULE)) &&
         identical(body_system(first), REF$attitudinal$systems$postdoc))
  }))
})


# ---- tests/gold_test.R: flags.csv and calls.csv from reviews.json ------------------------------

# The script's own step, taken from it and run on a fixture: reviews.json written the way the
#   script writes it, with one question with two flags, one with none, and one failed call.
local({
  run = tempfile("gold_run_")
  dir.create(run)
  fl = function(check, level, quote) list(check = check, stage = "comprehension", level = level, quote = quote, why = paste("Why", check))
  rw = list(intro = "", stem = "Q?", options = list("Yes", "No"), rows = list(), open_format = "", programming = "")
  batches = list(
    list(kind = "items", user = "the prompt", status = "ok", error = NA_character_, seconds = 12.5, attempts = 2L, refused = list("too long"),
         reply = list(items = list(list(id = "Q1", summary = "s", rewrite = rw,
                                        flags = list(fl("one_thing", "fix", "and"), fl("plain_words", "consider", "not in the text")))))),
    list(kind = "items", user = "the prompt", status = "ok", error = NA_character_, seconds = 8, attempts = 1L, refused = NULL,
         reply = list(items = list(list(id = "Q1", summary = "", rewrite = NULL, flags = list())))),
    list(kind = "items", user = "the prompt", status = "failed", error = "HTTP 500", seconds = 30, attempts = NA_integer_, refused = NULL, reply = NULL))
  kept = c("reply", "status", "seconds", "attempts", "refused", "error")
  jsonlite::write_json(purrr::map(batches, function(b) b[intersect(names(b), kept)]), file.path(run, "reviews.json"), auto_unbox = TRUE, null = "null", na = "null")
  exprs = parse(file.path("tests", "gold_test.R"), keep.source = FALSE)
  step = purrr::detect(as.list(exprs), function(e) startsWith(paste(deparse(e), collapse = " "), "if (!file.exists(file.path(run, \"flags.csv\")))"))
  env = new.env(parent = globalenv())
  env$run = run
  env$say = function(msg) NULL
  env$items = data.frame(id = c("F1", "F2", "F3"), set = c("flawed", "flawed", "control"),
                         shown = c("Q1. Do you work and study?", "Q1. Are you well?", "Q1. Is it?"))
  eval(step, env)
  flags = utils::read.csv(file.path(run, "flags.csv"), colClasses = "character")
  calls = utils::read.csv(file.path(run, "calls.csv"), colClasses = "character")
  ok("gold_test.R builds flags.csv and calls.csv from reviews.json: two flags from one question, none from another, and a failed call recorded, not a crash",
     !is.null(step) && nrow(flags) == 2L && all(flags$item == "F1") &&
       identical(flags$label, unname(c(check_label("one_thing"), check_label("plain_words")))) &&
       identical(flags$quote_found, c("TRUE", "FALSE")) && identical(names(flags), c("item", "set", "check", "label", "level", "quote", "quote_found", "why")) &&
       identical(calls$item, c("F1", "F2", "F3")) && identical(calls$status, c("ok", "ok", "failed")) &&
       identical(calls$attempts, c("2", "1", NA)) && identical(calls$refused, c("too long", "", "HTTP 500")) &&
       !grepl("the prompt", paste(readLines(file.path(run, "reviews.json"), warn = FALSE), collapse = ""), fixed = TRUE))
  # The script's AT_ONCE line, run as written: it must reach the REVIEW_AT_ONCE role_turns() reads,
  #   which its matching calls go through.
  line = grep("assign(\"REVIEW_AT_ONCE\"", readLines(file.path("tests", "gold_test.R"), warn = FALSE), fixed = TRUE, value = TRUE)
  before = REVIEW_AT_ONCE
  env$AT_ONCE = 14L
  eval(parse(text = line), env)
  team = scripted_team(function(role, text) list(matches = list()), format = "anthropic")
  llm_clear_counters(llm_session_id())
  # role_send() sends one group: its sizes are the groups.
  send = role_send
  sizes = integer(0)
  assign("role_send", function(chats, says, wait) { sizes <<- c(sizes, length(chats)); send(chats, says, wait) },
         envir = environment(role_turns))
  jobs = purrr::map(1:27, function(i)
    list(chat = team$make_chat("postdoc", "Match.", 100L), role = "postdoc", say = paste("Question", i),
         validate = function(obj) invisible(obj), needs = character(0), step = "evaluate"))
  out = team$run(role_turns(jobs))
  assign("REVIEW_AT_ONCE", before, envir = environment(role_turns))
  assign("role_send", send, envir = environment(role_turns))
  ok("gold_test.R's AT_ONCE reaches what role_turns() reads: with 14, 27 calls go out in groups of 14 and 13",
     length(line) == 1L && identical(sizes, c(14L, 13L)) && length(out) == 27L && all(purrr::map_chr(out, "status") == "ok") &&
       REVIEW_AT_ONCE == 4L)
})


# ---- Start here and Methodology ---------------------------------------------------------------

start_html <- html_of(start_page(START_WHAT, START_STEPS_TEXT, mod_key_ui("key")))
ok("Start here is start_page(): what QuestionR does in at most 70 words, three one-sentence steps, the key box; no figure, no example",
   start_words(START_WHAT) <= START_WHAT_MAX_WORDS && length(START_STEPS_TEXT) == 3L &&
     grepl("It is not a pretest.", start_html, fixed = TRUE) && grepl("Your API key", start_html, fixed = TRUE) &&
     !grepl("<img|<table", start_html) && !file.exists(file.path("www", "start.md")) && !exists("start_ui"))
meth_html <- html_of(method_page())
ok("the figures are in www/ and the old ones are gone; the error figure, how it works and the example are on Methodology",
   all(file.exists(file.path("www", c("fw_tse.svg", "start_example.svg", "how_it_works.svg", "fw_construct.svg", "fw_response.svg", "fw_sensitive.svg")))) &&
     !any(file.exists(file.path("www", c("fw_testing.svg", "fw_trapd.svg", "fw_example.svg")))) &&
     all(purrr::map_lgl(c("fw_tse.svg", "how_it_works.svg", "start_example.svg"), function(f) grepl(f, meth_html, fixed = TRUE))))
heads <- regmatches(meth_html, gregexpr("<h2>[^<]+</h2>", meth_html))[[1]]
ok("Methodology is method_ui(): its three cards, then its sections in order, the limits among them; no TRAPD or testing-methods section",
   identical(gsub("</?h2>", "", heads), METHOD_MORE) && grepl("app-method", meth_html, fixed = TRUE) &&
     all(purrr::map_lgl(c("What this tool is", "The sources of error it addresses", "How it was tested"), function(x) grepl(x, meth_html, fixed = TRUE))) &&
     grepl("Measurement error", meth_html, fixed = TRUE) && grepl("table table-sm", meth_html, fixed = TRUE) &&
     !grepl("TRAPD|testing methods", paste(readLines(METHODOLOGY_FILE, warn = FALSE), collapse = "\n"), ignore.case = TRUE))
ok("with no question reviewed the bottom line says so, and never that none needs a fix",
   identical(bottom_line(list(questions = list(list(id = "Q1", reviewed = FALSE, flags = list())), instrument = list())),
             "No question was reviewed, so nothing can be said about them yet."))
ok("a note that names an item by the role's own id is shown with the number the analyst sees",
   identical(purrr::map_chr(draft_items(list(items = list(
     list(id = "TR1", stem = "A?", programming = "Show the TR1 intro before TR10 and TR2."),
     list(id = "TR2", stem = "B?", programming = "Same as TR1."),
     list(id = "TR10", stem = "C?", programming = "")))), "programming"),
     c("Show the Question 1 intro before Question 3 and Question 2.", "Same as Question 1.", "")))
ok("an objection that names a rule by its id is shown with the rule's name, and other words are left alone",
   identical(plain_ids("Plain_words fix relies on a claim; see points_and_labels. The scale is fine."),
             "\"Unfamiliar or technical words\" fix relies on a claim; see \"Points and labels\". The scale is fine.") &&
     identical(objections_of(list(outcome = "disagreed", issues = list(list(question = 1L, problem = "one_thing does not hold.")))),
               list(`1` = "The faculty reviewer does not agree: \"Asks two things at once\" does not hold.")))
ok("how a result was produced names the groups of reflexes as the Methodology page does, never a file",
   { pl = produced_lines(c("core.md", "evaluate.md", "scales.md"), list(list(seconds = 2, requests = 3)))
     any(grepl("^Groups of AI reflexes and their versions: General rules [0-9.]+; Reviewing a questionnaire [0-9.]+; Response options and scales [0-9.]+$", pl)) &&
       !any(grepl("[.]md", pl)) && "Calls: 3" %in% pl })
ok("the bottom line says a finding on the whole questionnaire once, with every question it names",
   { q = function(id) list(id = id, reviewed = TRUE, flags = list())
     fl = function(qs) list(label = "Research question not measured", questions = qs)
     bl = bottom_line(list(questions = list(q("Q1"), q("Q2")), instrument = list(fl("Q1"), fl("Q2"), fl(c("Q1", "Q2")), list(label = "Order of questions", questions = character(0)))))
     identical(bl[2], "Questions 1 and 2: research question not measured. Order of questions.") })
ok("a part with nothing to show yet stays empty, and a part that fails says so",
   inherits(tryCatch(safe_ui(shiny::req(FALSE)), error = function(e) e), "shiny.silent.error") &&
     grepl("could not be drawn\\. </strong>\\s*it broke", html_of(safe_ui(stop("it broke")))))
ok("the limits say it is not a pretest, and what not to paste",
   local({
     l = html_of(method_limits())
     grepl("It is not a pretest", l, fixed = TRUE) && grepl("Do not paste anything you may not share", l, fixed = TRUE)
   }))
ok("the Methodology page: no placeholder left, the test summary or its stand-in, every material cited with its library number, and no copy of a material kept or linked",
   local({
     src = read_sources()
     !grepl("{{", meth_html, fixed = TRUE) &&
       grepl(if (file.exists(GOLD_SUMMARY_FILE)) "In that run" else "The test has not been run on this installation yet.", meth_html, fixed = TRUE) &&
       identical(names(src), c("key", "store_doc", "citation")) && nrow(src) == 9L && !anyDuplicated(src$store_doc) &&
       all(grepl("^D[0-9]{3}$", src$store_doc)) &&
       all(purrr::map_lgl(src$store_doc, function(d) grepl(paste0("Library document ", d, "."), meth_html, fixed = TRUE))) &&
       all(purrr::map_lgl(src$citation, function(x) grepl(htmltools::htmlEscape(x), meth_html, fixed = TRUE))) &&
       !dir.exists(file.path("www", "reflex_materials")) && !grepl("reflex_materials", meth_html, fixed = TRUE) &&
       !grepl(">\\s*NA\\s*<", meth_html) &&
       !grepl(".pdf\"", meth_html, fixed = TRUE)
   }))
ok("the reflexes fold away: one closed panel, a closed panel per file under its plain name and in the page's order, general rules first with the eight general guidelines in slide order, every reflex once with its Source",
   local({
     n = sum(purrr::map_int(rfiles, function(s) length(s$reflexes)))
     fold = sub("(?s)^.*?(<details class=\"mb-3\">.*?)<h2>Sources</h2>.*$", "\\1", meth_html, perl = TRUE)
     core = sub("(?s)^.*?General rules \\([0-9]+ rules\\)</summary>(.*?)</details>.*$", "\\1", fold, perl = TRUE)
     first8 = regmatches(core, gregexpr("<strong>[^<]+</strong>", core))[[1]][1:8]
     labs = unlist(purrr::map(rfiles, function(s) purrr::map_chr(unname(s$reflexes), reflex_name)))
     groups = regmatches(fold, gregexpr("<summary>[^<]+ \\([0-9]+ rules?\\)</summary>", fold))[[1]]
     grepl("<summary>Show the AI reflexes</summary>", fold, fixed = TRUE) && !grepl("<details[^>]*open", fold) &&
       n_in("<li>", fold) == n && n_in("<details class=\"ms-3\">", fold) == length(rfiles) &&
       identical(sub("^<summary>(.*) \\(.*$", "\\1", groups), unname(REFLEX_GROUP_NAMES)) &&
       grepl("<strong>Response process</strong>", fold, fixed = TRUE) &&
       identical(gsub("</?strong>", "", first8), unname(purrr::map_chr(rfiles[["core.md"]]$reflexes[c("plain_words", "simple_syntax", "ambiguous_words",
         "specific_concrete", "options_fit", "neutral_wording", "one_thing", "no_negation")], "label"))) &&
       all(purrr::map_lgl(unique(labs), function(l) n_in(paste0("<strong>", htmltools::htmlEscape(l), "</strong>"), fold) == sum(labs == l))) &&
       grepl("Yan, IASS/WSS Session 1", fold, fixed = TRUE) && !grepl("<a href", fold, fixed = TRUE) &&
       grepl("everyone in the target population knows.", fold, fixed = TRUE) && !grepl("Replace technical terms", fold, fixed = TRUE)
   }))

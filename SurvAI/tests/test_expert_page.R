# test_expert_page.R: the combined tool's page: the three pages and the two sub-tabs, ExpeRt's chat driven
# through the app's own server with scripted replies (the gate, the answer's formula and code, the call
# count), what each upload box takes and refuses, the Start here and Methodology texts, the names scan
# and the start with no key. No model and no network: every request is answered by a mock.
# Run from inside SurvAI/:  Rscript --no-init-file tests/test_expert_page.R
# NOT covered: anything a browser draws or does (which chat is on screen, sizes, the sub-tabs' look).

Sys.unsetenv(c("SURVAI_PROFILE", "ANTHROPIC_API_KEY", "OPENROUTER_API_KEY", "SURVAI_EMBED_API_KEY", "SURVAI_WORK_API_KEY"))
source("tests/load.R")
source("tests/scripted_chat.R")
source("tests/contract.R")
# The patterns of test_voice.R, read from it and not copied.
invisible(lapply(Filter(function(e) is.call(e) && identical(e[[1]], as.name("<-")) && as.character(e[[2]])[1] %in% c("VOICE_STORE", "VOICE_OURS"),
                        as.list(parse("tests/test_voice.R"))), eval, envir = globalenv()))

app <- new.env(parent = globalenv())
sys.source("app.R", envir = app, chdir = FALSE)

hits <- function(x, pattern) unlist(regmatches(enc2utf8(as.character(x)), gregexpr(pattern, enc2utf8(as.character(x)), perl = TRUE)))
clean <- function(label, x, pattern) {
  found <- unique(hits(x, pattern))
  if (length(found)) cat("found:", paste(utils::head(found, 10), collapse = " | "), "\n")
  ok(label, length(x) > 0 && !length(found))
}
strings <- function(x) as.character(unlist(x, use.names = FALSE))
with_stub <- function(name, value, code) {
  had <- exists(name, envir = globalenv(), inherits = FALSE)
  real <- if (had) get(name, envir = globalenv())
  on.exit(if (had) assign(name, real, envir = globalenv()) else rm(list = name, envir = globalenv()))
  assign(name, value, envir = globalenv())
  code
}

# ---- 1. the page ----------------------------------------------------------------------------------

rendered <- htmltools::renderTags(app$ui)
doc <- xml2::read_html(paste0("<html><head>", rendered$head, "</head><body>", rendered$html, "</body></html>"), encoding = "UTF-8")
tabs <- function(id) xml2::xml_attr(xml2::xml_find_all(doc, paste0("//ul[@id='", id, "']//a[@data-value]")), "data-value")
ok("1. the pages are Start here, Surv_AI and Methodology", identical(tabs("stage"), c("Start here", "Surv_AI", "Methodology")))
ok("1. the sub-tabs are ExpeRt and EstimatoR", identical(tabs("survai_part"), c("ExpeRt", "EstimatoR")))
ok("1. the tab's title is Surv_AI", identical(app$APP_NAME, "Surv_AI"))
pane <- function(value) xml2::xml_find_all(doc, paste0("//div[contains(@class, 'tab-pane')][@data-value='", value, "']"))
ok("1. ExpeRt's chat is in its sub-tab, the data boxes' cards in EstimatoR's",
   length(xml2::xml_find_all(pane("ExpeRt"), ".//shiny-chat-container[@id='expert-chat']")) == 1L &&
     length(xml2::xml_find_all(pane("EstimatoR"), ".//*[@id='tool-cards']")) == 1L &&
     !length(xml2::xml_find_all(pane("EstimatoR"), ".//shiny-chat-container")))
ok("1. ExpeRt's page holds no field, one upload of PDF and Word, and says what must not go there",
   !length(xml2::xml_find_all(pane("ExpeRt"), ".//*[@data-field]")) &&
     identical(xml2::xml_attr(xml2::xml_find_all(pane("ExpeRt"), ".//input[@type='file']"), "accept"), ".pdf,.docx") &&
     grepl("do not paste or upload respondent records here", xml2::xml_text(pane("ExpeRt")), ignore.case = TRUE))
sheets <- xml2::xml_attr(xml2::xml_find_all(doc, "//link[@rel='stylesheet']"), "href")
ok("1. one stylesheet of the tool's own, after the shared one", identical(sheets[sheets %in% c("drsvyr.css", "survai.css", "estimator.css")], c("drsvyr.css", "survai.css")) &&
     identical(sort(list.files("www", "[.]css$")), c("drsvyr.css", "survai.css")))

own <- setdiff(list.files("R", "[.]R$", full.names = TRUE), c("R/chat.R", "R/tool_expert.R"))
draws <- function(f) length(find_calls(parse(f, keep.source = FALSE), CHAT_DRAWS))
ok("1. every shinychat call of ExpeRt's chat is in R/tool_expert.R, none in another of the tool's files",
   draws("R/tool_expert.R") > 0L && !any(purrr::map_lgl(c(own, "app.R"), function(f) draws(f) > 0L)) &&
     !any(grepl("shinychat::", unlist(lapply(c(own, "app.R"), readLines, warn = FALSE)), fixed = TRUE)))
paths <- unlist(Filter(function(x) is.character(x) && length(x) == 1L && grepl("^(www|data)/", x), mget(ls(globalenv()), envir = globalenv())))
ok("1. every folder or file a constant in R/ names under www/ or data/ exists, and the figures",
   length(paths) >= 3L && all(file.exists(paths)) && all(file.exists(file.path("www", START_FIGURES))))

ok("1. an upload's progress bar is hidden unless it shows an error",
   any(grepl(".progress:not(:has(.progress-bar-danger)) { display: none; }", readLines("www/survai.css"), fixed = TRUE)))

# ---- 2. Start here and the names ------------------------------------------------------------------

start <- paste(c(START_WHAT, START_STEPS_TEXT), collapse = " ")
ok("2. Start here is inside its limits and speaks of both sub-tabs",
   start_words(START_WHAT) <= START_WHAT_MAX_WORDS && length(START_STEPS_TEXT) == START_STEPS && grepl("ExpeRt", START_WHAT) &&
     grepl("EstimatoR", START_WHAT) && any(grepl("ExpeRt", START_STEPS_TEXT)) && any(grepl("EstimatoR", START_STEPS_TEXT)))
method <- pane("Methodology")
ok("2. the page has one Methodology panel", length(method) == 1L)
xml2::xml_remove(method)
clean("2. nothing on the page outside Methodology names a source", as.character(doc), VOICE_OURS)
clean("2. Start here names no source", start, VOICE_OURS)
md <- list.files(c("www", PIPELINE_DIR), "[.]md$", full.names = TRUE)
ok("2. the instructions and pages under www/ are read", all(c("www/methodology.md", "www/pipeline/plan.md") %in% md))
clean("2. www/*.md and www/pipeline/*.md name no source", unlist(lapply(md, read_md)), VOICE_OURS)
clean("2. ExpeRt's greeting, examples, notes and mode lines name no source",
      c(greeting_message(), PLACEHOLDER, EXPERT_NOTE, EXPERT_UPLOAD_REFUSAL, EXPERT_GATED_NOTE, MODE_LINE, STAGE_NOTE), VOICE_OURS)
ok("2. no page or instruction calls the library lecture notes, slides or exercises",
   !any(grepl("(?i)lecture|slides|worked exercises", c(unlist(lapply(md, read_md)), SOURCE_LABELS, start), perl = TRUE)))

# ---- 3. a question in ExpeRt, through the app's server, with scripted replies ----------------------

KEY <- "not-a-real-key"
QUESTION <- "What is the variance of the ratio estimator under simple random sampling? Respondent 0012345678 said so."
ANSWER <- paste0("The variance is approximated by linearization [S1].\n\n{{F:F1}}\n\n",
                 "In R:\n\n```r\nx <- c(1, 2, 3)\nmean(x)\n```")
seen <- new.env()
reply <- function(req) {
  seen$urls <- c(seen$urls, req$url)
  seen$bodies <- c(seen$bodies, list(req$body$data))
  system <- paste(purrr::map_chr(req$body$data$system, "text"), collapse = "\n")
  starts <- function(file) startsWith(system, substr(read_md(file.path(PIPELINE_DIR, file)), 1, 60))
  text <- if (starts("rerank.md")) "{\"best\": [\"P1\", \"P2\"]}" else
    if (starts("plan.md")) paste0("{\"mode\": \"lookup\", \"intents\": [\"formula\", \"code\"], \"tags\": {}, ",
                                  "\"parts\": [{\"question\": \"variance of the ratio estimator\", \"queries\": [\"variance ratio estimator simple random sampling\"], ",
                                  "\"formula_query\": \"variance of the ratio estimator\", \"code_query\": \"svyratio\"}], \"more_than_four\": false, \"reply\": \"\"}") else
    if (grepl("report", substr(system, 1, 4000), ignore.case = TRUE) && !starts("persona.md")) "## 1. Survey at a glance\nA stratified sample." else ANSWER
  httr2::response_json(body = scripted_body(say(text), 1, "anthropic"))
}
drive <- function(code) httr2::with_mocked_responses(reply, code)

downloaded <- new.env()
drive(shiny::testServer(app$server, {
  session$flushReact()
  session$setInputs(`expert-chat_user_input` = QUESTION)
  session$flushReact()
  ok("3. with no key nothing is asked of a model and nothing counted", !length(seen$bodies) && state$calls == 0L)
  set_session_key(KEY, session$token)
  session$setInputs(`expert-chat_user_input` = QUESTION)
  session$flushReact()
  ok("3. one question counts once", state$calls == 1L)
  ok("3. it made the plan, the re-ranking and the answer, all on the Claude API",
     length(seen$bodies) == 3L && all(startsWith(seen$urls, "https://api.anthropic.com/v1/messages")) && calls_made(session$token) == 3L)
  downloaded$html <- paste(readLines(output$`expert-download`, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  ok("3. the fields and the data boxes got nothing from ExpeRt", all(purrr::map_lgl(state$fields, function(s) identical(s$status, "empty"))) && length(state$files) == 1L)
}))
sent <- strings(seen$bodies)
ok("3. the typed question reached the model through the gate: the long number did not",
   any(grepl("variance of the ratio estimator under simple random sampling", sent, fixed = TRUE)) &&
     !any(grepl("0012345678", sent, fixed = TRUE)) && any(grepl("[removed]", sent, fixed = TRUE)))
ok("3. the conversation on paper holds the formula, the code and the limits, and neither the number nor the key",
   grepl("<math", downloaded$html) && grepl("survai-code", downloaded$html) && grepl("does not see or run your data", downloaded$html) &&
     !grepl("0012345678", downloaded$html, fixed = TRUE) && !grepl(KEY, downloaded$html, fixed = TRUE))
clean("3. no request of the question names a source", sent, VOICE_STORE)
clean("3. the downloaded conversation names no source", downloaded$html, VOICE_STORE)

# The answer as the chat shows it, from the module's own record of the turn.
shiny::testServer(mod_expert_server, args = list(state = app$new_state(), con = store_open()), {
  set_session_key(KEY, session$token)
  drive({ session$setInputs(chat_user_input = "How is the variance of a ratio estimator found?"); session$flushReact() })
  last <- utils::tail(turns(), 1L)[[1]]
  shown <- as.character(answer_view(last$result))
  ok("3. the answer is shown with its formula as MathML, its code with a Copy button and the mode line",
     identical(last$who, "answer") && grepl("<math", shown) && grepl("survai-code", shown) && grepl("survai-copy", shown) &&
       grepl("Quick answer, written from the library", shown, fixed = TRUE))
  ok("3. the question is kept as context", identical(context()$turns[[1]]$question, "How is the variance of a ratio estimator found?"))
  session$setInputs(new = 1)
  ok("3. New conversation clears it", is.null(context()) && !length(turns()))
})
ok("3. two sessions, one copy of the library", length(ls(STORE_CACHE)) == 1L)

# Two sessions at once, each with its own key, conversation and count. testServer() cannot be nested, so
# each is a mock session of its own with ExpeRt's module running in it.
asked_of <- new.env()
recording <- function(name) function(question, profile, key, ..., context, on_stage) {
  asked_of[[name]] <- c(asked_of[[name]], list(list(question = question, key = key, turns = context$turns)))
  list(reply = paste("Reply to", name), calls = 1L)
}
open_session <- function(name) {
  session <- shiny::MockShinySession$new()
  shiny::withReactiveDomain(session, mod_expert_server("expert", app$new_state(), store_open(), asker = recording(name)))
  session
}
ask_of <- function(session, text) { session$setInputs(`expert-chat_user_input` = text); session$flushReact() }
first <- open_session("first")
set_session_key("first-key", first$token)
ask_of(first, "A first question.")
second <- open_session("second")
ok("3. a second session starts with no key and a count of 0",
   !identical(second$token, first$token) && is.null(session_key(second$token)) && calls_made(second$token) == 0L)
ask_of(second, "Another question.")
ok("3. it is not answered with the first session's key", is.null(asked_of$second) && calls_made(second$token) == 0L)
set_session_key("second-key", second$token)
ask_of(second, "Another question, again.")
ok("3. with its own key it sends that key and none of the first conversation",
   identical(asked_of$second[[1]]$key, "second-key") && !length(asked_of$second[[1]]$turns))
ask_of(first, "id 12345678 again")
follow_up <- asked_of$first[[2]]
ok("3. the first session's follow-up is gated and carries its own earlier turn only",
   identical(follow_up$question, "id [removed] again") && identical(follow_up$key, "first-key") && length(follow_up$turns) == 1L &&
     identical(follow_up$turns[[1]]$question, "A first question.") && calls_made(first$token) == 2L && calls_made(second$token) == 1L)
forget_calls(first$token)
ok("3. forgetting one session's calls empties its count and no other", calls_made(first$token) == 0L && calls_made(second$token) == 1L)
purrr::walk(list(first, second), function(s) s$close())

# The key in force is taken out of an error that is shown and of the conversation on paper.
shiny::testServer(mod_expert_server, args = list(state = app$new_state(), con = store_open(),
                                                 asker = function(...) stop("refused for ", KEY)), {
  set_session_key(KEY, session$token)
  session$setInputs(chat_user_input = "A question.")
  session$flushReact()
  error <- utils::tail(turns(), 1L)[[1]]$result$error
  ok("3. an error from the call is shown with the key taken out",
     grepl("refused for [key]", error, fixed = TRUE) && !grepl(KEY, error, fixed = TRUE))
  paper <- tempfile(fileext = ".html")
  conversation_html(paper, list(list(who = "you", text = paste("My key is", KEY))), session$token)
  written <- paste(readLines(paper, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  ok("3. the conversation on paper has the key taken out of a turn's text",
     grepl("My key is [key]", written, fixed = TRUE) && !grepl(KEY, written, fixed = TRUE))
})

# ---- 4. ExpeRt's upload --------------------------------------------------------------------------

stopifnot("a zip program is needed to write the Word fixture" = nzchar(Sys.which("zip")))
word_file <- function(text) {
  d <- tempfile(); dir.create(file.path(d, "word"), recursive = TRUE)
  writeLines(paste0('<?xml version="1.0"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>',
                    paste0("<w:p><w:r><w:t>", text, "</w:t></w:r></w:p>", collapse = ""), "</w:body></w:document>"),
             file.path(d, "word", "document.xml"))
  old <- setwd(d); on.exit(setwd(old))
  utils::zip(file.path(d, "r.docx"), "word/document.xml", flags = "-q")
  file.path(d, "r.docx")
}
file_of <- function(extension, lines = "respondent,income\n1,45210") {
  f <- tempfile(fileext = paste0(".", extension)); writeLines(lines, f); f
}
up <- function(path, name) data.frame(name = name, size = file.size(path), type = "", datapath = path)

shiny::testServer(mod_expert_server, args = list(state = app$new_state(), con = store_open()), {
  set_session_key(KEY, session$token)
  asked <- length(seen$bodies)
  read <- new.env(); read$n <- 0L
  real <- report_text
  refused <- with_stub("report_text", function(path, name) { read$n <- read$n + 1L; real(path, name) }, {
    out <- purrr::map_lgl(c("sav", "dta", "csv", "xpt", "xlsx", "rds", "sas7bdat", "txt", "md"), function(e) {
      f <- file_of(e)
      session$setInputs(file = up(f, paste0("data.", e)))
      session$flushReact()
      identical(utils::tail(turns(), 1L)[[1]]$text, EXPERT_UPLOAD_REFUSAL) && !file.exists(f)
    })
    refused_reads <- read$n
    session$setInputs(file = up(word_file(""), "EMPTY.DOCX"))
    session$flushReact()
    out
  })
  ok("4. any file that is not a PDF or Word is refused with the one sentence, removed and never read",
     all(refused) && refused_reads == 0L && read$n == 1L && length(seen$bodies) == asked && state$calls == 0L)
  ok("4. the sentence says data belongs in EstimatoR", grepl("data file belongs in EstimatoR", EXPERT_UPLOAD_REFUSAL, fixed = TRUE))
  asked <- length(seen$bodies)
  f <- word_file(rep(strrep("x", 200000), 5))
  session$setInputs(file = up(f, "long.docx"))
  session$flushReact()
  ok("4. a report of more than four parts is refused: no request is made and no call is counted",
     grepl("too long to summarise", utils::tail(turns(), 1L)[[1]]$text) && length(seen$bodies) == asked &&
       state$calls == 0L && calls_made(session$token) == 0L)
  marker <- function(...) stop("secretrow123 ", KEY, call. = TRUE)
  logged <- character()
  catching <- function(code) withCallingHandlers(code, message = function(m) { logged <<- c(logged, conditionMessage(m)); invokeRestart("muffleMessage") })
  fixed_only <- function(text) identical(utils::tail(turns(), 1L)[[1]]$text, text)
  catching(with_stub("report_text", marker, { session$setInputs(file = up(word_file("A report."), "bad.docx")); session$flushReact() }))
  ok("4. an R error on an upload shows a fixed sentence", fixed_only("The report could not be read."))
  catching(with_stub("gate_text", marker, { session$setInputs(chat_user_input = "secretrow123"); session$flushReact() }))
  ok("4. an R error on a message shows a fixed sentence",
     fixed_only("Something went wrong in R, so there is no answer. Try again, or start a new conversation."))
  ok("4. neither the error's words nor the key reach the chat or the log, which names the failing function",
     identical(trimws(logged), paste("ExpeRt: simpleError in", c("report_text", "gate_text"))) &&
       !any(grepl("secretrow123", strings(turns()), fixed = TRUE)) && !any(grepl(KEY, strings(turns()), fixed = TRUE)))
  f <- word_file("The sample holds 12500000 households in strata.")
  drive({ session$setInputs(file = up(f, "report.docx")); session$flushReact() })
  ok("4. a Word report is read and summarised, and counted", identical(utils::tail(turns(), 1L)[[1]]$who, "report") && state$calls == 1L &&
       length(seen$bodies) > asked)
  ok("4. the report's own totals reach the model: its pages are not gated", any(grepl("12500000", strings(utils::tail(seen$bodies, 1L)), fixed = TRUE)))
})

# ---- 5. EstimatoR's boxes -------------------------------------------------------------------------

data(api, package = "survey")
schools <- data.frame(dnum = apiclus1$dnum, pw = apiclus1$pw, api00 = apiclus1$api00)
sav <- tempfile(fileext = ".sav"); haven::write_sav(schools, sav)
dta <- tempfile(fileext = ".dta"); haven::write_dta(schools, dta)
xpt <- tempfile(fileext = ".xpt"); haven::write_xpt(schools, xpt)
pdf_file <- tempfile(fileext = ".pdf")
grDevices::pdf(pdf_file); plot.new(); text(0.5, 0.5, "A cluster sample of school districts."); invisible(grDevices::dev.off())

said <- new.env()
with_stub("showNotification", function(ui, ...) said$x <- c(said$x, paste(as.character(ui), collapse = " ")), {
  shiny::testServer(mod_tool_server, args = list(state = app$new_state()), {
    read <- new.env(); read$n <- 0L
    real <- survey_read
    with_stub("survey_read", function(path) { read$n <- read$n + 1L; real(path) }, {
      others <- list(file_of("csv"), xpt, file_of("sas7bdat"), file_of("xlsx"), file_of("rds"))
      purrr::walk(others, function(f) {
        session$setInputs(upload_data = up(f, paste0("survey.", tools::file_ext(f))))
        session$flushReact()
      })
      ok("5. the data box refuses csv, xpt, sas7bdat, xlsx and rds in one sentence, unread",
         read$n == 0L && length(state$files) == 1L && identical(said$x, rep(TL_WRONG_DATA, 5L)) && !any(file.exists(unlist(others))))
      session$setInputs(upload_data = up(sav, "survey.SAV"))
      session$flushReact()
      session$setInputs(upload_data = up(dta, "survey.dta"))
      session$flushReact()
    })
    upper <- tempfile(fileext = ".SAV")
    invisible(file.copy(sav, upper))
    session$setInputs(upload_data = up(upper, "UPPER.SAV"))
    session$flushReact()
    ok("5. it takes SPSS and Stata files, the extension in either case",
       read$n == 2L && all(c("survey.SAV", "survey.dta", "UPPER.SAV") %in% names(state$files)) && nrow(state$files$survey.dta) == 183L)
    said$x <- NULL
    notes <- list(file_of("md", "Sample notes"), file_of("txt", "Sample notes"), file_of("csv"))
    purrr::walk(notes, function(f) {
      session$setInputs(upload_report = up(f, paste0("notes.", tools::file_ext(f))))
      session$flushReact()
    })
    ok("5. the report box refuses md, txt and csv, and removes them",
       length(state$reports) == 1L && identical(said$x, rep(TL_WRONG_REPORT, 3L)) && !any(file.exists(unlist(notes))))
    session$setInputs(upload_report = up(word_file(c("Sample design", "Schools were drawn in 15 districts.")), "design.docx"))
    session$flushReact()
    session$setInputs(upload_report = up(pdf_file, "design.pdf"))
    session$flushReact()
    ok("5. it takes Word and PDF reports, in chunks", all(c("design.docx", "design.pdf") %in% names(state$reports)) &&
         any(grepl("15 districts", state$reports$design.docx$text, fixed = TRUE)) && grepl("design.docx#c001", state$reports$design.docx$chunk_id[1], fixed = TRUE))
  })
})
broken <- file_of("docx", "not a zip")
ok_error("5. a Word file that cannot be opened is refused by the reader", doc_read(broken), "could not be opened")

# ---- 6. Methodology ------------------------------------------------------------------------------

html_of <- function(x) paste(as.character(x$html), collapse = "")
shiny::testServer(methodology_server, args = list(con = store_open()), {
  cards <- c(html_of(output$what), html_of(output$addresses), html_of(output$tested), html_of(output$more))
  page <- paste(cards, collapse = " ")
  ok("6. both parts, the library table and its plain labels, the figures",
     grepl("ExpeRt answers questions", page) && grepl("EstimatoR computes", page) && grepl("Notes, worked examples and readings", page, fixed = TRUE) &&
       !grepl("{{", page, fixed = TRUE) && !grepl("[TSE figure]", page, fixed = TRUE) && !grepl("[What it does figure]", page, fixed = TRUE) &&
       grepl("graduate-level", page))
  ok("6. the sources of error, what EstimatoR does not cover, and the old scores marked as an earlier version's",
     grepl("Coverage", cards[2]) && grepl("It does not\\s+measure coverage", cards[2]) && grepl("an\\s+earlier version", cards[3]) &&
       grepl("39 of the 40", cards[3]) && grepl("93% of 103", cards[3]) && grepl("no live model has been tested", cards[3]) && grepl("Limits", cards[4]))
  ok("6. the scores are said to be for a version that searched by words only, with their bad news",
     grepl("searched by words only", cards[3]) && grepl("91 statements", cards[3]) && grepl("No live model", cards[3]) &&
       grepl("method was misstated", cards[3]) && grepl("17% of the time", cards[3]))
  ok("6. the page claims neither that formulas are never retyped nor that every statement has its passage",
     !grepl("never\\s+retyped", page) && !grepl("each\\s+statement\\s+comes\\s+from", page))
  clean("6. Methodology names no university, course or person", page, VOICE_OURS)
})
method_html <- as.character(methodology_ui("methodology"))
ok("6. EstimatoR's limits are under the page", grepl("Limits of EstimatoR", method_html, fixed = TRUE) &&
     grepl("Taylor linearisation", method_html, fixed = TRUE) && !exists("method_page"))

# ---- 7. the start with no key ---------------------------------------------------------------------

starter <- tempfile(fileext = ".R")
writeLines(c('.libPaths(c("C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix", .libPaths()))',
             'app <- shiny::shinyAppDir(".")',
             'cat("STARTED", APP_LLM$model, "\\n")'), starter)
purrr::walk(list(c("", "claude-haiku-5-5"), c("home_sonnet", "claude-sonnet-5-6")), function(x) {
  Sys.setenv(SURVAI_PROFILE = x[1])
  said <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"), c("--no-init-file", shQuote(starter)), stdout = TRUE, stderr = TRUE))
  Sys.unsetenv("SURVAI_PROFILE")
  ok(paste("7. the app starts with no key,", if (nzchar(x[1])) x[1] else "no profile named"),
     is.null(attr(said, "status")) && any(grepl("STARTED", said, fixed = TRUE) & grepl(x[2], said, fixed = TRUE)))
})

cat("All checks passed.\n")

# test_expert_page.R: the tool's page: the three pages, the one chat and the one of each upload box, the
# data box, the Start here and Methodology texts, the names scan and the start with no key. What the chat
# does with a message is test_chat_turn.R's. No model and no network.
# Run from inside SurvAI/:  Rscript --no-init-file tests/test_expert_page.R
# NOT covered: anything a browser draws or does (sizes, the look).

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
ok("1. the pages are Start here, Surv_ExpeRt and Methodology", identical(tabs("stage"), c("Start here", "Surv_ExpeRt", "Methodology")))
ok("1. there are no sub-tabs", !length(tabs("survai_part")))
ok("1. the tab's title is Surv_ExpeRt", identical(app$APP_NAME, "Surv_ExpeRt"))
pane <- function(value) xml2::xml_find_all(doc, paste0("//div[contains(@class, 'tab-pane')][@data-value='", value, "']"))
chats <- xml2::xml_find_all(doc, "//shiny-chat-container")
ok("1. there is exactly one chat, the docked one, and the tool's page holds the cards and none",
   length(chats) == 1L && identical(xml2::xml_attr(chats, "id"), "chat-chat") &&
     length(xml2::xml_find_all(pane("Surv_ExpeRt"), ".//*[@id='tool-cards']")) == 1L &&
     !length(xml2::xml_find_all(pane("Surv_ExpeRt"), ".//shiny-chat-container")))
# The boxes are drawn by the server, so they are counted in what it draws.
shiny::testServer(mod_tool_server, args = list(state = app$new_state()), {
  cards <- xml2::read_html(paste0("<div>", as.character(output$cards$html), "</div>"))
  accepts <- xml2::xml_attr(xml2::xml_find_all(cards, ".//input[@type='file']"), "accept")
  ok("1. one data box and one report box", identical(accepts, c(".sav,.dta", ".pdf,.docx")))
})
sheets <- xml2::xml_attr(xml2::xml_find_all(doc, "//link[@rel='stylesheet']"), "href")
ok("1. one stylesheet of the tool's own, after the shared one", identical(sheets[sheets %in% c("drsvyr.css", "survai.css", "estimator.css")], c("drsvyr.css", "survai.css")) &&
     identical(sort(list.files("www", "[.]css$")), c("drsvyr.css", "survai.css")))

own <- setdiff(list.files("R", "[.]R$", full.names = TRUE), "R/chat.R")
draws <- function(f) length(find_calls(parse(f, keep.source = FALSE), CHAT_DRAWS))
ok("1. no tool file calls shinychat: the shared chat draws and appends",
   draws("R/chat.R") > 0L && !any(purrr::map_lgl(c(own, "app.R"), function(f) draws(f) > 0L)) &&
     !any(grepl("shinychat::", unlist(lapply(c(own, "app.R"), readLines, warn = FALSE)), fixed = TRUE)) &&
     !exists("APP_OWN_CHAT"))
paths <- unlist(Filter(function(x) is.character(x) && length(x) == 1L && grepl("^(www|data)/", x), mget(ls(globalenv()), envir = globalenv())))
ok("1. every folder or file a constant in R/ names under www/ or data/ exists, and the figures",
   length(paths) >= 3L && all(file.exists(paths)) && all(file.exists(file.path("www", START_FIGURES))))

# ---- 2. Start here and the names ------------------------------------------------------------------

start <- paste(c(START_WHAT, START_STEPS_TEXT), collapse = " ")
ok("2. Start here is inside its limits, names the tool and speaks of both uses",
   start_words(START_WHAT) <= START_WHAT_MAX_WORDS && length(START_STEPS_TEXT) == START_STEPS && grepl("^Surv_ExpeRt ", START_WHAT) &&
     grepl("question", START_WHAT) && grepl("estimate", START_WHAT) && any(grepl("question", START_STEPS_TEXT)) &&
     any(grepl("estimates", START_STEPS_TEXT)) && !grepl("EstimatoR|sub-tab|Surv_AI", start))
method <- pane("Methodology")
ok("2. the page has one Methodology panel", length(method) == 1L)
xml2::xml_remove(method)
clean("2. nothing on the page outside Methodology names a source", as.character(doc), VOICE_OURS)
clean("2. Start here names no source", start, VOICE_OURS)
md <- list.files(c("www", PIPELINE_DIR), "[.]md$", full.names = TRUE)
ok("2. the instructions and pages under www/ are read", all(c("www/methodology.md", "www/pipeline/plan.md") %in% md))
clean("2. www/*.md and www/pipeline/*.md name no source", unlist(lapply(md, read_md)), VOICE_OURS)
clean("2. the chat's examples, notes and mode lines name no source",
      c(EXAMPLES, PLACEHOLDER, REPORT_ASK, EXPERT_LOGGED, EXPERT_FAILED, EXPERT_NO_REPORT, EXPERT_LONG_REPORT, MODE_LINE, STAGE_NOTE), VOICE_OURS)
ok("2. no page or instruction calls the library lecture notes, slides or exercises",
   !any(grepl("(?i)lecture|slides|worked exercises", c(unlist(lapply(md, read_md)), SOURCE_LABELS, start), perl = TRUE)))

# ---- files for the boxes ------------------------------------------------------------------------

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

# ---- 5. the upload boxes -------------------------------------------------------------------------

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
    # R's comparison of the report with the file (R/report_match.R) is said in the chat at the upload.
    doubts <- function() sum(grepl("may describe another survey", purrr::map_chr(state$chat_tells, "text"), fixed = TRUE))
    year_file <- tempfile(fileext = ".sav"); invisible(file.copy(sav, year_file))
    session$setInputs(upload_data = up(year_file, "schools_2023.sav"))
    session$flushReact()
    ok("5. a file uploaded beside a report that raises nothing says nothing of it", doubts() == 0L)
    session$setInputs(upload_report = up(word_file(c("The 2023 round", "In 2023, 183 schools answered. Fieldwork ran in 2023.", "The stratified sample of clusters carries weights.")), "right.docx"))
    session$flushReact()
    before <- doubts()
    session$setInputs(upload_report = up(word_file(c("The 2026 round", "In 2026 the survey was run again. The 2026 sample had 201 schools in 2026.", "The stratified sample of clusters carries weights.")), "other.docx"))
    session$flushReact()
    told <- purrr::map_chr(state$chat_tells, "text")
    ok("5. a report of another year is said in the chat at once, a paragraph for each point, and a fitting one is not",
       before == 0L && doubts() == 1L && any(grepl("it speaks of 2026 4 times.\n\nThe report nowhere gives 183", told, fixed = TRUE)))
  })
})
broken <- file_of("docx", "not a zip")
ok_error("5. a Word file that cannot be opened is refused by the reader", doc_read(broken), "could not be opened")

# ---- 6. Methodology ------------------------------------------------------------------------------

html_of <- function(x) paste(as.character(x$html), collapse = "")
shiny::testServer(methodology_server, args = list(con = store_open()), {
  cards <- c(html_of(output$what), html_of(output$addresses), html_of(output$tested), html_of(output$more))
  page <- paste(cards, collapse = " ")
  ok("6. both uses, the library table and its plain labels, the figures",
     grepl("Surv_ExpeRt is one tool with two uses", page, fixed = TRUE) && !grepl("EstimatoR|Surv_AI", page) && grepl("Notes, worked examples and readings", page, fixed = TRUE) &&
       !grepl("{{", page, fixed = TRUE) && !grepl("[TSE figure]", page, fixed = TRUE) && !grepl("[What it does figure]", page, fixed = TRUE) &&
       grepl("graduate-level", page))
  ok("6. the sources of error, what the estimates do not cover, and the old scores marked as an earlier version's",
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
ok("6. the estimates' limits are under the page", grepl("Limits of the estimates", method_html, fixed = TRUE) &&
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

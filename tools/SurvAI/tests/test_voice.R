# test_voice.R: nothing a user reads and nothing a model is told names where the library material comes
# from. Run from inside SurvAI/: Rscript --no-init-file tests/test_voice.R
# No model and no network. The patterns here (VOICE_STORE) and the rules of R/neutral.R were written
# together and cover the same list of names: they are not independent, so a name that neither lists
# is not found here. A store export must be there; without one this test fails, unless
# SURVAI_VOICE_SKIP_STORE is "1", and then the checks that need a store are reported as SKIPPED.

source("tests/load.R")
source("tests/scripted_chat.R")

# VOICE_STORE is for text that holds library passages, VOICE_OURS for text we write.
VOICE_STORE <- paste0(
  "(?i)u(?:niversity|niv\\.?|\\.)?\\s+of\\s+(?:[0-9]+\\s+)*(?:maryland|michigan)",
  "|(?<![a-z.])u(?:\\. ?| |-)(?:maryland|mich(?:igan)?)(?![a-z])",
  "|michigan (?:program in|institute for|src)|umich|(?-i:(?<![A-Za-z])U-M(?![A-Za-z]))|(?<![a-z])umd(?![a-z])|jpsm|joint program in survey",
  "|coursework|course materials?|survmeth|surv[ _-]?[0-9]{3}|my_folder [0-9]{3}(?![0-9])|(?:mp|ip)sds|homework",
  "|(?<![a-z])mid[ -]?terms?(?![a-z])(?![ -](?:and presidential|presidential|congress|election|electorate|vote|voting|turnout|campaign|cycle|poll|house|senate))",
  "|(?<![a-z])hw[ _#-]?[0-9]",
  "|(?<![a-z])(?<!random )(?<!treatment )(?<!group )(?<!condition )(?<!cluster )(?<!interviewer )assignment[ _#-]*[1-9]",
  "|(?<![a-z])(?:final|practice|take-home) exams?(?![a-z])",
  "|(?<![a-z])exams?[ _#-]*[0-9]{1,2}(?![0-9])(?!\\s*(?:%|percent|minutes?|hours?|days?|weeks?|months?|years?|times?))",
  "|(?-i:(?<![A-Za-z])(?:ELMS|Canvas(?!\\s+(?:the|each|every|all)\\s+(?:area|block|segment|neighbo|housing|street)))(?![A-Za-z]))",
  "|(?<![a-z])turn in (?:this|your) assignment|final projects?(?![a-z])(?!\\s+(?:data|report|budget))|(?<![a-z])syllab(?:us|i)",
  "|instructors?:[* ]*(?-i:[A-Z])|office: [0-9]+ isr|httpmy_folder|linares|(?<![a-z])kevin(?![a-z])")
VOICE_OURS <- paste0(VOICE_STORE, "|maryland|michigan|#p[0-9]{4}|(?<![A-Za-z0-9])D[0-9]{3}[.][pfcs][0-9]{3,4}")

hits <- function(x, pattern) {
  x <- enc2utf8(as.character(x))
  unlist(regmatches(x, gregexpr(pattern, x, perl = TRUE)))
}
clean <- function(label, x, pattern) {
  found <- unique(hits(x, pattern))
  if (length(found)) cat("found:", paste(utils::head(found, 10), collapse = " | "), "\n")
  ok(label, length(x) > 0 && !length(found))
}

EXPORTS <- purrr::keep(c("data/store", "../../store/export_e5/full"),
                       function(d) file.exists(file.path(d, "passages.rds")))
if (!length(EXPORTS)) {
  if (identical(Sys.getenv("SURVAI_VOICE_SKIP_STORE"), "1")) {
    cat("SKIPPED: no store export; checks 2 (the cited passages), 3, 5, 6, 8 and 9 on a store\n")
  } else {
    ok("there is a store export (SURVAI_VOICE_SKIP_STORE=1 skips the checks that need one)", FALSE)
  }
}

# ---- 1. every text file under www/ ----------------------------------------------------------------

www <- list.files("www", recursive = TRUE, full.names = TRUE,
                  pattern = "[.](md|css|csv|txt|yaml|yml|js|html|svg)$")
ok("there are text files under www/ to read",
   length(www) > 0 && all(file.path("www/roles", c("postdoc.md", "faculty.md")) %in% www))
found_in <- purrr::keep(www, function(f) {
  length(hits(readLines(f, encoding = "UTF-8", warn = FALSE), VOICE_OURS)) > 0
})
if (length(found_in)) cat("found in:", paste(found_in, collapse = ", "), "\n")
ok("1. no text file under www/ names a source", !length(found_in))

# ---- 4. the roles' system prompts -----------------------------------------------------------------

purrr::walk(c("postdoc", "faculty"), function(role) {
  clean(paste("4. the system prompt of the", role, "names no source"), role_system(role), VOICE_OURS)
})

# ---- 7. what the cleaner keeps and what it replaces -----------------------------------------------

# The cases of the cleaner: must_change is input, expected output, in pairs; must_keep comes back as
# it went in.
must_change <- matrix(ncol = 2, byrow = TRUE, data = c(
  # review finding 1
  "SurvMeth/Surv 625: Applied sampling",
    "survey: Applied sampling",
  "SURV 621/SURVMETH 621: COVERAGE",
    "survey: COVERAGE",
  "SurvMeth / Surv 740 Module 7",
    "survey Module 7",
  "the SurvMeth program",
    "the survey program",
  # review finding 2
  "SMM1 Exam 2 > Notes",
    "SMM1 exercise > Notes",
  "after the Midterm Exam)",
    "after the exercise)",
  "Practice Exam",
    "exercise",
  "on Canvas:",
    "on the web site:",
  "the Canvas site for",
    "the web site for",
  "Turn in this assignment as an HTML or PDF file to ELMS.",
    "Save your work as an HTML or PDF file to the web site.",
  "with your final project!",
    "with your project!",
  "the course syllabus",
    "the outline",
  "quizzes to be completed on Canvas each week",
    "quizzes to be completed on the web site each week",
  # review finding 5
  "Instructor: Brady T. West Email: [email] Office: 4118 ISR (734-647-4615)",
    " Email: [email] ",
  "Sunghee Lee (U of Michigan)",
    "the author",
  "Retirement Study (University of Michigan)",
    "Retirement Study (the university)",
  "and **Sunghee Lee** (University of Michigan) for",
    "and the author for",
  "**Frauke Kreuter, Ph.D. (University of Maryland)**",
    "the author",
  # review finding 7
  "helping children with homework",
    "helping children with assigned work",
  "Homework Assignment 2",
    "exercise_2",
  "HW #2 and hw1_data",
    "exercise_2 and exercise_1_data",
  "Assignment #3",
    "exercise_3",
  "Practice for midterm",
    "Practice for exercise",
  "reading/homework daily",
    "reading/assigned work daily",
  "the child's test/homework log isn't used",
    "the child's test/assigned work log isn't used",
  "read_csv(\"~/repos/UMD_classes_code/applied_sampling_SURV625/homework/hw2_q1.csv\")",
    "read_csv(\"my_data.csv\")",
  "load('D:/x/SURV701/midterm')",
    "load('my_folder')",
  # review finding 8
  "U. Maryland",
    "the university",
  "U Mich",
    "the university",
  "U-Michigan",
    "the university",
  "Joint Program in Survey Methods",
    "the university",
  "jpsm course",
    "the university course",
  "University of\nMichigan",
    "the university",
  "University of Maryland at College Park",
    "the university",
  "klinares@umd.edu",
    "[email]",
  # review finding 9
  "from the U-M Statistics Department",
    "from the university Statistics Department",
  "https://github.com/klinares/UMD_classes_code/x.qmd",
    "a web page",
  "through UM or UMD.",
    "through UM or the university."))
must_keep <- c(
  # review finding 1
  "survey/survival analysis",
  # review finding 2
  "National Health and Nutrition Examination Survey exam weights",
  "The MEC exam 2 weeks after the interview",
  "the 2017 health exam sample",
  "Interviewers canvas the block; canvassing",
  "Canvas the area before listing",
  "the final project dataset",
  "final weights by latent class and class intervals",
  "Of course, the course of the disease",
  # review finding 5
  "Kreuter, Presser, & Tourangeau (2009)",
  "instructor effects: Table 2",
  # review finding 7
  "treatment assignment 1 or 0",
  "random assignment 1:1 to arms",
  "assignment 0/1",
  "midterm Congressional elections",
  "2018 midterm vote",
  "midterms and presidential elections",
  "Turnout in the midterm elections.",
  # review finding 8
  "BRFSS data for the state of Michigan.",
  "The Maryland population in 2015.",
  "the U.S. and Maryland",
  # review finding 9
  "see https://www.cdc.gov/nchs/nhanes")

cases_hold <- function(label, input, expected) {
  got <- neutral_text(input)
  bad <- which(got != expected)
  purrr::walk(bad, function(i) {
    cat("input:", encodeString(input[i], quote = "'"), "expected:",
        encodeString(expected[i], quote = "'"), "got:", encodeString(got[i], quote = "'"), "\n")
  })
  ok(label, length(input) > 0 && !length(bad))
}
cases_hold(paste("7.", nrow(must_change), "strings are changed as written"), must_change[, 1],
           must_change[, 2])
cases_hold(paste("7.", length(must_keep), "strings are kept as they are"), must_keep, must_keep)
ok("7. no name of a kind of passage sounds like teaching material",
   !any(grepl("(?i)lecture|slides|exercise|lab|assignment|homework|course|class",
              c(LIBRARY_KINDS, LIBRARY_KIND_OTHER), perl = TRUE)))

# ---- 9. the refs ----------------------------------------------------------------------------------

ok("9. no id gives no ref", length(library_ref(character())) == 0)
purrr::walk(EXPORTS, function(dir) {
  ids <- readRDS(file.path(dir, "passages.rds"))$passage_id
  refs <- library_ref(ids)
  ok(paste("9.", length(ids), "passages have as many refs, letters only:", dir),
     length(ids) > 0 && !anyDuplicated(ids) && !anyDuplicated(refs) &&
       all(grepl("^lib-[a-p]{8}$", refs)))
})

# ---- 6. every title, heading and passage of the store ---------------------------------------------

purrr::walk(EXPORTS, function(dir) {
  read <- function(name) readRDS(file.path(dir, name))
  passages <- read("passages.rds")
  raw <- c(read("docs.rds")$title, passages$heading_path, passages$text,
           if (file.exists(file.path(dir, "sections.rds"))) read("sections.rds")$heading)
  raw <- raw[!is.na(raw)]
  ok(paste("6. the stored text does name sources:", dir), length(hits(raw, VOICE_STORE)) > 0)
  clean(paste("6. and none is left after neutral_text():", dir), neutral_text(raw), VOICE_STORE)
})

# ---- 5 and 8. what a postdoc and a faculty run send -----------------------------------------------

data(api, package = "survey")
chunks <- doc_read("tests/fixtures/api/apistrat.md")
sample_id <- chunks$chunk_id[grepl("200 schools", chunks$text)][1]
requests <- list(list(id = "r1", variable = "api00", stat = "mean", event = NULL, domain = list(),
                      by = character(), label = "Mean school score"))
new_ctx <- function(store) {
  list2env(list(data = apistrat, chunks = chunks, store = store, requests = requests,
                answers = list(), dictionary = NULL, log_dir = tempfile("voice_log")),
           envir = new.env(parent = emptyenv()))
}
proposal <- function(passages) {
  list(sampling = "probability", weight = "pw", weight_sums_to = "population",
       strata = list("stype"), cluster = list(), nest = FALSE, fpc = list("fpc"),
       replicate_weights = FALSE, variance_method = "taylor_fpc",
       documented = list(n_cases = "200", n_strata = "3", n_clusters = ""),
       answers = list(all_taken = "not_known", no_design_documented = "not_known",
                      weight_only_reason = ""),
       evidence = list(n_cases = list(sample_id), n_strata = list(sample_id), n_clusters = list(),
                       all_taken = list(), no_design_documented = list(),
                       weight_only_reason = list()),
       passages = as.list(passages), report_chunks = list(sample_id),
       reasons = list("Schools were sampled by type."), questions = list())
}
verdict <- function(cited) {
  list(decision = "approve", bias = "Stated.", variance = "Stated.",
       weight_only = "not_applicable", issues = list(), cited = as.list(cited))
}

# The stored words, before any cleaning, of the passages a search returned.
stored <- function(store, ids) {
  passages <- store$t$passages[match(ids, store$t$passages$passage_id), ]
  c(store$t$docs$title[match(passages$doc_id, store$t$docs$id)], passages$heading_path,
    passages$text)
}

VOICE_QUERY <- "total survey error study guide sampling variance and bias"
ok("5. the query itself names no source", !length(hits(VOICE_QUERY, VOICE_OURS)))

runs <- purrr::map(purrr::set_names(EXPORTS), function(dir) {
  store <- store_open(dir)
  ids <- store_search(store, VOICE_QUERY, k = ROLE_PASSAGES)$passage_id
  ok(paste("5. the query returns passages whose stored words name a source:", dir),
     length(ids) > 0 && length(hits(stored(store, ids), VOICE_STORE)) > 0)

  ctx <- new_ctx(store)
  s <- scripted_chat(list(
    say_tools(btw_tool_skill = skill_call("choose-variance-estimator"),
              search_library = list(query = VOICE_QUERY),
              search_report = list(query = "sample strata")),
    say("Done."), say_reply(proposal(library_ref(ids[1:2])))))
  decl <- s$run(role_postdoc(ctx, s$make_chat))
  ok(paste("5. the postdoc searched and proposed, citing refs kept as real ids:", dir),
     !inherits(decl, "est_refusal") && identical(decl$passages, ids[1:2]) && s$left() == 0 &&
       grepl(paste("passage id:", library_ref(ids[1])), s$text(), fixed = TRUE))

  ctx$decl <- decl
  f <- scripted_chat(list(
    say_tools(btw_tool_skill = skill_call("review-bias-variance"),
              search_library = list(query = VOICE_QUERY)),
    say("Checked."), say_reply(verdict(c(library_ref(ids[1]), ids[2])))))
  judged <- f$run(role_faculty(ctx, "design", f$make_chat))
  ok(paste("5. the faculty's library search returned passages:", dir),
     length(f$bodies) > 1 && grepl("passage id: lib-", f$text(seq_along(f$bodies)[-1]), fixed = TRUE))
  ok(paste("5. the faculty searched and judged; a ref is kept as its real id, a raw id is not:", dir),
     judged$decision == "approve" && f$left() == 0 && identical(judged$cited, ids[1]) &&
       judged$cited_unverified == 1 &&
       grepl(library_ref(ids[1]), f$text(1), fixed = TRUE))

  sent <- c(s$text(), f$text())
  clean(paste("5. no request of either role names a source:", dir), sent, VOICE_STORE)
  clean(paste("5. nor holds a passage id:", dir), sent, "#p[0-9]{4}|(?<![A-Za-z0-9])D[0-9]{3}[.][pfcs][0-9]{3,4}")

  raw <- scripted_chat(list(say_tools(search_library = list(query = VOICE_QUERY)), say("Done."),
                            say_reply(proposal(ids[1:2]))))
  refused <- raw$run(role_postdoc(new_ctx(store), raw$make_chat))
  ok(paste("8. a real passage id cited by the postdoc is refused:", dir),
     inherits(refused, "est_refusal") && grepl("no search returned", refused$message))
  list(ctx = ctx, store = store, ids = ids)
})

# ---- 2. the page and the explanation --------------------------------------------------------------

app <- new.env(parent = globalenv())
sys.source("app.R", envir = app, chdir = FALSE)
rendered <- htmltools::renderTags(app$ui)
doc <- xml2::read_html(paste0("<html><head>", rendered$head, "</head><body>", rendered$html,
                              "</body></html>"), encoding = "UTF-8")
method <- xml2::xml_find_all(doc, "//div[contains(@class, 'tab-pane')][@data-value='Methodology']")
ok("2. the page has one Methodology panel, which alone may name sources", length(method) == 1)
xml2::xml_remove(method)
html <- as.character(doc)
ok("2. the page has no Source code button and no repository address", !grepl("Source code|github", html))
clean("2. the page names no source", html, VOICE_OURS)

# A course passage and a book passage of the first export, noted as a search would note them.
if (length(runs)) {
  store <- runs[[1]]$store
  all_ids <- store$t$passages$passage_id
  kind_of <- store$t$docs$doc_type[match(store$t$passages$doc_id, store$t$docs$id)]
  course <- all_ids[kind_of == "lecture"][1]
  book <- all_ids[kind_of == "textbook"][1]
  found <- store$t$passages[match(c(course, book), all_ids), c("passage_id", "pages")]
  found$show_text <- !store_is_book(store, found$passage_id)
  noted <- new_ctx(store)
  role_note_passages(noted, found)
  passages <- noted$passages
  ok("2. there is one course passage and one book passage to cite",
     !anyNA(c(course, book)) && length(hits(course, VOICE_OURS)) > 0 &&
       identical(passages$show_text, c(TRUE, FALSE)))

  decl <- decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
                   strata = "stype", fpc = "fpc", variance_method = "taylor_fpc",
                   documented = list(n_cases = 200, n_strata = 3),
                   evidence = list(n_cases = sample_id, n_strata = sample_id),
                   report_chunks = sample_id, passages = course,
                   reasons = "Schools were drawn within school type.")
  noted$decl <- decl
  explained <- as.character(panel_explanation(list(ctx = noted, from = "postdoc")))
  ok("2. the explanation lists the cited passage by its ref",
     grepl(passages$ref[1], explained, fixed = TRUE))
  clean("2. and names no source", explained, VOICE_OURS)

  # ---- 3. a built report --------------------------------------------------------------------------

  judged <- function(stage) {
    list(decision = "approve", bias = "Stated.", variance = "Stated.",
         weight_only = "not_applicable",
         issues = tibble(field = character(), problem = character(), consequence = character()),
         cited = book, stage = stage, design_id = decl$design_id, data_id = data_id(apistrat),
         request_hash = if (stage == "results") request_hash(requests) else NA_character_,
         match_id = if (stage == "results") match_id(NULL, "did_not_look") else NA_character_,
         reviewer = "scripted-reviewer", at = "2026-12-23T01:00:00Z")
  }
  ctx <- list(data = apistrat, decl = decl, requests = requests,
              estimates = apply_report_rules(estimate_request(apistrat, decl, requests[[1]])),
              checks = design_checks(apistrat, decl), match = NULL, attempts = list(),
              verdicts = list(design = judged("design"), results = judged("results")),
              passages = passages, log = list(), chunks = chunks,
              store_version = store_version(store), data_id = data_id(apistrat),
              survey_title = "California schools (apistrat)")
  path <- tempfile("voice", fileext = ".html")
  estimator_report(ctx, path)
  # The embedded pictures are left out: their letters are not words.
  report <- gsub("data:[^\"')]+", "", paste(readLines(path, encoding = "UTF-8", warn = FALSE),
                                            collapse = "\n"))
  ok("3. the report names both passages by ref, kind and pages",
     all(map_lgl(library_line(passages), grepl, x = report, fixed = TRUE)))
  clean("3. the report names no source", report, VOICE_OURS)
}

cat("All checks passed.\n")

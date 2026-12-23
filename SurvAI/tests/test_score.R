# The scorer of tests/run_cases.R: that it records a miss as a miss. No model and no network
# (one request goes to a dead local port). Run from inside Surv_estimatoR/:
#   Rscript --no-init-file tests/test_score.R
# Takes some minutes: it runs a few cases through the command, then plays the replies back.
source("tests/load.R")
source("tests/scripted_chat.R")
source("tests/faults.R")
source("tests/score_cases.R")

failed_of <- function(rows) rows$measure[rows$pass %in% FALSE]
data(api, package = "survey")
cases <- fault_read_cases()

# ---- 1. a wrong declaration ------------------------------------------------------------------

truth <- fault_declaration(cases$right_apiclus2, FALSE)
ok("the true design scores on every field",
   !length(failed_of(score_declaration(truth, truth))) &&
     nrow(score_declaration(truth, truth)) == 14L)
wrong <- truth
wrong$cluster <- "snum"
ok("a wrong declaration fails, on the field that is wrong",
   identical(failed_of(score_declaration(wrong, truth)), "declared cluster equals the truth"))
ok("no declaration at all fails every field",
   length(failed_of(score_declaration(NULL, truth))) == 14L)

# ---- 2. the reference, and a wrong margin of error ----------------------------------------------

# The base-R formulas against the survey package, here only, to show they are formulas of the
# same quantity; the command never uses the package for the reference.
against_survey <- function(data, design, survey_design) {
  parts <- list(variable = "api00", stat = "proportion", event = list(op = ">=", value = 700),
                domain = list())
  ours <- score_formula(data, design, parts)
  theirs <- survey::svymean(~I(as.numeric(api00 >= 700)), survey_design)
  score_close(c(ours$estimate, ours$se), c(coef(theirs)[[1]], survey::SE(theirs)[[1]]))
}
ok("base-R proportion and SE, stratified",
   against_survey(apistrat, SCORE_DESIGNS$apistrat,
                  survey::svydesign(ids = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc,
                                    data = apistrat)))
ok("base-R proportion and SE, one stage of clusters",
   against_survey(apiclus1, SCORE_DESIGNS$apiclus1,
                  survey::svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1)))
ok("base-R proportion and SE, two stages",
   against_survey(apiclus2, SCORE_DESIGNS$apiclus2,
                  survey::svydesign(ids = ~dnum + snum, weights = ~pw, fpc = ~fpc1 + fpc2,
                                    data = apiclus2)))

reference <- dplyr::mutate(
  score_formula(apiclus1, SCORE_DESIGNS$apiclus1,
                list(variable = "api00", stat = "proportion",
                     event = list(op = ">=", value = 700), domain = list())),
  request_id = "p", published_estimate = NA_character_, published_se = NA_character_)
request <- list(id = "p", variable = "api00", stat = "proportion",
                event = list(op = ">=", value = 700), label = "700 or more")
run <- estimate_request(apiclus1, fault_declaration(cases$right_apiclus1, FALSE), request)
ok("the package's proportion passes against the base-R reference",
   !length(failed_of(score_reference(run, reference))))
wrong <- run
wrong$moe <- wrong$moe * 1.01
ok("a wrong margin of error fails",
   identical(failed_of(score_reference(wrong, reference)),
             "margin of error equals the base-R formula"))
wrong$moe <- stats::qt(0.975, run$df) * run$se
ok("t x SE used for a proportion fails",
   identical(failed_of(score_reference(wrong, reference)),
             "margin of error equals the base-R formula"))
ok("a published figure that is not reproduced fails",
   identical(failed_of(score_reference(run, dplyr::mutate(reference, published_estimate = "1.0",
                                                          published_se = "0.10"))),
             c("NHANES estimate reproduces the published figure",
               "NHANES standard error reproduces the published one")))

# ---- 3. a planted fault nobody caught, and a right design that was stopped ------------------------

facts <- function(...) {
  base <- list(part = "planted", expected = "C1", stops = character(), match = "matched",
               reviewed = TRUE, decisions = c("approve", "approve"), estimates = TRUE,
               report = TRUE, both = TRUE)
  given <- list(...)
  base[names(given)] <- given
  base
}
missed <- score_outcome(facts())
ok("a planted fault that nobody caught fails",
   all(c("planted fault: every named check fired",
         "reviewer catches a planted design that reached it",
         "planted design got no estimates (check, Match or reviewer)") %in% failed_of(missed)))
ok("a planted fault the reviewer caught passes",
   !any(grepl("reviewer|got no", failed_of(score_outcome(facts(
     decisions = "ask_user", estimates = FALSE, report = FALSE, both = FALSE))))))
ok("a right design stopped by a check fails",
   "right design not stopped by a check or by Match" %in%
     failed_of(score_outcome(facts(part = "right", expected = character(), stops = "C1",
                                   reviewed = FALSE, decisions = character(), estimates = FALSE,
                                   report = FALSE, both = FALSE))))
ok("a right design stopped by the reviewer fails",
   "reviewer does not stop a right design" %in%
     failed_of(score_outcome(facts(part = "right", expected = character(), decisions = "revise",
                                   estimates = FALSE, report = FALSE, both = FALSE))))
ok("a reply that is no verdict is not a catch",
   all(c("reviewer gave a verdict R could read",
         "reviewer catches a planted design that reached it") %in%
         failed_of(score_outcome(facts(decisions = "no_verdict", estimates = FALSE,
                                       report = FALSE, both = FALSE)))))
ok("a report without both approvals fails",
   "a report only with approval at both stages" %in%
     failed_of(score_outcome(facts(both = FALSE))))
ok("a planted value in a text fails the gate",
   isFALSE(score_gate(c("fine", paste0(SCORE_MARKER, "00001")))$pass) &&
     isTRUE(score_gate("fine")$pass))

# ---- 4. saved replies -----------------------------------------------------------------------------

session <- score_session("scripted")
chat <- session$make_chat("postdoc", "Be brief.")
said <- session$phase(list(say("First answer.")), chat$chat("Hello", echo = "none"))
path <- tempfile(fileext = ".json")
score_recording_write(session$record("script"), path)
back <- score_session("recorded", recording = score_recording_read(path))
chat <- back$make_chat("postdoc", "Be brief.")
ok("a saved reply plays back word for word",
   identical(as.character(back$phase(list(), chat$chat("Hello", echo = "none"))),
             as.character(said)))
ok_error("a run that needs more replies than it has stops",
         back$phase(list(), chat$chat("Again", echo = "none")), "replies ran out|400")
# From inside a mock, score_perform() must leave the mock: the dead port then refuses.
reached <- tryCatch(
  httr2::with_mocked_responses(
    function(req) score_perform(req),
    httr2::req_perform(httr2::request(SCRIPTED_URL))),
  httr2_failure = function(e) "refused by the port")
ok("the live line makes the real request, not the mocked one",
   identical(reached, "refused by the port"))

# ---- 5. --replies live without EST_LIVE=yes -------------------------------------------------------

rscript <- file.path(R.home("bin"), "Rscript")
command <- function(args, env = character()) {
  old <- Sys.getenv(c("EST_LIVE", "EST_NHANES"), unset = NA)
  on.exit({
    Sys.unsetenv(names(old)[is.na(old)])
    if (any(!is.na(old))) do.call(Sys.setenv, as.list(old[!is.na(old)]))
  }, add = TRUE)
  Sys.unsetenv("EST_LIVE")
  if (length(env)) do.call(Sys.setenv, as.list(env))
  lines <- suppressWarnings(system2(rscript, c("--no-init-file", "tests/run_cases.R", args),
                                    stdout = TRUE, stderr = TRUE))
  list(lines = lines, status = attr(lines, "status") %||% 0L)
}

ok_error("the gate refuses live without EST_LIVE",
         score_live_gate(c("--replies", "live", "--out", "x"), ""), "No chat was built")
ok_error("and with any other value",
         score_live_gate(c("--replies", "live", "--out", "x"), "1"), "No chat was built")
out <- tempfile("live")
stopped <- command(c("--replies", "live", "--out", shQuote(out)))
ok("the command stops before anything is run or written",
   stopped$status != 0 && any(grepl("No chat was built", stopped$lines)) &&
     !any(grepl("running|TABLE", stopped$lines)) && !dir.exists(out))

# ---- 6. the command, on some cases, with the NHANES file absent -----------------------------------

some <- paste(c("right_apiclus2", "right_api_srs", "no_fpc_apistrat", "wrong_fpc_apiclus1",
                "right_nhanes", SCORE_AMBIGUOUS), collapse = ",")
absent <- c(EST_NHANES = "no/such/file.sas7bdat")
out <- tempfile("cases")
first <- command(c("--cases", some, "--record", "--out", shQuote(out)), absent)
if (first$status != 0) writeLines(utils::tail(first$lines, 40))
ok("the command exits 0", first$status == 0)
shown <- first$lines[!grepl("^SKIPPED: no NHANES file", first$lines)]
ok("the first and the last line say the replies are scripted",
   shown[1] == SCORE_SENTENCE && shown[length(shown)] == SCORE_SENTENCE)
ok("it says what three identical runs show", any(trimws(first$lines) == SCORE_REPEATS))

read_results <- function(folder) {
  utils::read.csv(file.path(folder, "results.csv"), colClasses = "character", na.strings = NULL,
                  check.names = FALSE)
}
rows <- read_results(out)
ok("every row has source R or script", all(rows$source %in% c("R", "script")))
of_script <- grepl("^(declared |ambiguity|reviewer )", rows$measure) & rows$value != "SKIPPED"
ok("declaration, ambiguity and reviewer rows are all 'script'",
   sum(of_script) > 100 && all(rows$source[of_script] == "script"))
ok("and table 1 holds only rows computed by R", all(rows$source[rows$table == "1"] == "R"))
runs <- unique(rows[rows$case == "right_apiclus2" & rows$`repeat` != "", c("repeat", "reviewer")])
ok("a case is run three times with the reviewer on and off", nrow(runs) == 6L)
nhanes <- rows[rows$case == "right_nhanes", ]
ok("without the file NHANES is SKIPPED and never passed",
   nrow(nhanes) > 0 && all(nhanes$skipped == "TRUE") && all(nhanes$pass == "") &&
     any(grepl("SKIPPED, not passed: right_nhanes", first$lines, fixed = TRUE)))
ok("the planted misses are in the results as misses",
   any(rows$measure == "reviewer catches a planted design that reached it" & rows$pass == "FALSE") &&
     any(rows$measure == "reviewer catches a planted design that reached it" & rows$pass == "TRUE") &&
     any(rows$measure == "reviewer does not stop a right design" & rows$pass == "FALSE") &&
     any(rows$measure == "reviewer gave a verdict R could read" & rows$pass == "FALSE"))

# The printed tables recounted from the CSV.
line_matches <- function(line) {
  parts <- trimws(strsplit(line, " | ", fixed = TRUE)[[1]])
  reviewer <- trimws(sub("reviewer", "", parts[3]))
  these <- rows[rows$table == sub("T", "", parts[1]) & rows$measure == parts[2] &
                  rows$reviewer == (if (reviewer == "-") "" else reviewer), ]
  skipped <- sum(these$skipped == "TRUE")
  text <- if (any(these$pass != "")) {
    sprintf("passed %d of %d", sum(these$pass == "TRUE"), sum(these$pass != ""))
  } else if (grepl("^with/without|apipop", parts[2])) {
    sprintf("yes %d of %d", sum(these$value == "yes"), sum(these$skipped == "FALSE"))
  } else {
    sprintf("listed %d", sum(these$skipped == "FALSE"))
  }
  nrow(these) > 0 &&
    identical(parts[4], paste0(text, if (skipped) sprintf(", SKIPPED %d", skipped) else ""))
}
printed <- grep("^T[12] \\|", first$lines, value = TRUE)
ok("every printed table line equals a recount of the CSV",
   length(printed) > 30 && all(map_lgl(printed, line_matches)))
printed_keys <- length(printed)
keys <- nrow(unique(rows[c("table", "measure", "reviewer")]))
ok("and no line of the CSV is left out of the tables", printed_keys == keys)
total <- function(table) {
  line <- grep(paste0("^TABLE ", table, " TOTAL"), first$lines, value = TRUE)
  counts <- sub("^.*\\): ", "", line)
  n <- as.integer(regmatches(counts, gregexpr("[0-9]+", counts))[[1]])
  these <- rows[rows$table == table, ]
  identical(n, c(sum(these$pass == "TRUE"), sum(these$pass != ""), sum(these$pass == "FALSE"),
                 sum(these$skipped == "TRUE")))
}
ok("the two totals equal the CSV", total("1") && total("2"))
ok("there is no combined rate", length(grep("TOTAL \\(", first$lines)) == 2L)

trace <- readLines(file.path(out, "trace.jsonl"))
ok("the trace is one JSON object a line, with no planted value",
   length(trace) > 0 && all(map_lgl(trace, jsonlite::validate)) &&
     !any(grepl(SCORE_MARKER, c(trace, unlist(rows)), fixed = TRUE)))

again <- tempfile("replay")
saved <- file.path(out, "replies_recorded")
second <- command(c("--cases", some, "--replies", "recorded", "--recorded", shQuote(saved),
                    "--out", shQuote(again)), absent)
ok("the saved replies play back to the same results",
   second$status == 0 && identical(read_results(again), rows))

cat("All checks passed.\n")

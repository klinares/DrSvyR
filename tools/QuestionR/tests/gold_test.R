# gold_test.R: the 20-question test of the Evaluate reviewer, at home or at work.
#
# What it does: reviews 27 test questions (20 with 48 planted faults, 7 well-tested ones) one at a
#   time, the way the Evaluate tab does: the postdoc reviews and the faculty reviewer checks, four
#   requests a question and up to two more with a revision (about 110 to 160). It then asks the
#   postdoc's model, in a chat with no tools, which flag describes which planted fault (20 requests);
#   counts what was found; and writes www/gold_summary.md (the paragraph on the Methodology page) and
#   a summary.md in the run folder. The run folder's flow.txt says which flow reviewed it.
#
# Run it from inside QuestionR/, in R or from a shell:
#   Rscript --no-init-file tests/gold_test.R
# The key comes from the environment variable QUESTIONR_KEY; when it is not set, the script asks
#   for it at the console. It is held in memory and never written anywhere.
#
# Another set of questions: set the environment variable GOLD_SET to its file in tests/ (for example
#   GOLD_SET=fresh_items.csv). Its run folders end in the set's name, and the Methodology page's
#   paragraph, www/gold_summary.md, is left alone: only the first set is reported there.
#
# To correct the matching by hand: open matches.csv in the run folder, change `match` where the
#   model was wrong ("exact", "approximate" or "none"; for a new match also fill in flag_check,
#   flag_level and flag_why from flags.csv), put your name in `checked_by` on every row you
#   checked, set both switches below to FALSE and run the script again. It rebuilds the two
#   summaries from the files, with no calls.

RUN_REVIEWS  <- TRUE     # FALSE: reuse the flags of the latest run folder
RUN_MATCHING <- TRUE     # FALSE: reuse matches.csv as it stands (after a person has corrected it)
AT_ONCE      <- 10L      # matching calls sent together; lower it if the service refuses calls for coming too fast


# 1. Load the app's functions (the roles' models are app.R's), and read the test questions. The questions
#    and their planted faults are from Sturgis, Roberts and Robinson (2026), Appendix B.
stopifnot("Run this from inside QuestionR/" = file.exists("app.R") && dir.exists("tests"))
app <- shiny::shinyAppDir(".")
invisible(app$serverFuncSource())
m <- APP_ROLES$postdoc
model_ids <- paste(unique(purrr::map_chr(APP_ROLES[QR_ROLES], "id")), collapse = " and ")
GOLD_SET <- Sys.getenv("GOLD_SET", "gold_items.csv")
first_set <- identical(GOLD_SET, "gold_items.csv")
set_tag <- if (first_set) "" else paste0("_", tools::file_path_sans_ext(GOLD_SET))
stopifnot("GOLD_SET names no file in tests/" = file.exists(file.path("tests", GOLD_SET)))
lines <- readLines(file.path("tests", GOLD_SET), encoding = "UTF-8", warn = FALSE)
gold <- utils::read.csv(text = lines[!startsWith(lines, "#")], colClasses = "character")
faults <- gold |> dplyr::filter(set == "flawed")
stopifnot("48 planted faults expected" = !first_set || nrow(faults) == 48L)

# Each question as the reviewer sees it: the question and its options. Where the paper prints only
#   the two ends of a scale, the reviewer is told that the options in between are not shown.
items <- gold |>
  dplyr::distinct(id, set, question, scale, scale_complete) |>
  dplyr::mutate(shown = ifelse(scale_complete == "TRUE",
                               paste0("Q1. ", question, "\nResponse options: ", scale),
                               paste0("Q1. ", question, "\nResponse options: a scale running from ", sub(" to .*$", "", scale),
                                      " to ", sub("^.* to ", "", scale), " (the options in between are not shown in this test)")))
stopifnot("27 questions expected" = !first_set || nrow(items) == 27L,
          "7 well-tested questions expected" = !first_set || sum(items$set == "control") == 7L)
n_faults <- nrow(faults)
n_controls <- sum(items$set == "control")

# The key, only when a call will be made.
key <- Sys.getenv("QUESTIONR_KEY")
if (!nzchar(key) && (RUN_REVIEWS || RUN_MATCHING))
  key <- if (requireNamespace("askpass", quietly = TRUE)) askpass::askpass("QuestionR key: ") else readline("QuestionR key: ")
say <- function(msg) cat(format(Sys.time(), "%H:%M:%S"), msg, "\n")
scrub <- function(txt) if (nzchar(key)) gsub(key, "[key]", txt, fixed = TRUE) else txt


# 2. Review each question alone, through run_review(), which the Evaluate tab uses. reviews.json is
#    written after every question, so a run that stops keeps what it paid for.
if (RUN_REVIEWS) {
  run <- file.path("tests", "gold_runs", paste0(format(Sys.time(), "%Y-%m-%d-%H%M%S"), "_", gsub("[^A-Za-z0-9.-]", "-", m$id), set_tag))
  dir.create(run, recursive = TRUE, showWarnings = FALSE)
  writeLines(paste("team: a postdoc reviews and a faculty reviewer checks; models", model_ids), file.path(run, "flow.txt"))
  make_chat <- make_chat_live(APP_ROLES, key)
  review_one <- function(i) {
    say(paste("Reviewing", items$id[i], paste0("(", i, " of ", nrow(items), ")")))
    llm_clear_counters(llm_session_id())
    rv <- run_review(list(task = "evaluate", research_question = "Evaluate this survey question",
                          population = "Adults in the general population", modes = "web", questionnaire = items$shown[i]), make_chat)
    if (!length(rv$batches)) return(list(status = "failed", error = rv$error))
    b <- rv$batches[[1]]
    list(reply = b$reply, status = b$status, error = b$error, verdict = rv$verdict$outcome,
         seconds = sum(purrr::map_dbl(rv$calls, function(x) as.numeric(x$seconds %||% 0))),
         attempts = sum(purrr::map_int(rv$calls, function(x) as.integer(x$attempts %||% 0L))),
         refused = unlist(purrr::map(rv$calls, "refused")))
  }
  invisible(purrr::reduce(seq_len(nrow(items)), function(done, i) {
    done <- c(done, list(review_one(i)))
    writeLines(scrub(as.character(jsonlite::toJSON(done, auto_unbox = TRUE, null = "null", na = "null"))),
               file.path(run, "reviews.json"), useBytes = TRUE)
    done
  }, .init = list()))
} else {
  # The latest run folder that holds a review (an empty folder left by a stopped run is skipped).
  runs <- sort(list.dirs(file.path("tests", "gold_runs"), recursive = FALSE))
  runs <- runs[if (first_set) !grepl("_[a-z_]+_items$", runs) else endsWith(runs, set_tag)]
  run <- utils::tail(runs[file.exists(file.path(runs, "flags.csv")) | file.exists(file.path(runs, "reviews.json"))], 1L)
  stopifnot("No run folder with a review in it; set RUN_REVIEWS to TRUE" = length(run) == 1L)
}

# Every flag goes to flags.csv and every call to calls.csv. Built from reviews.json, so this step
#   can be run again with RUN_REVIEWS <- FALSE if it ever stops.
if (!file.exists(file.path(run, "flags.csv"))) {
  batches <- jsonlite::read_json(file.path(run, "reviews.json"), simplifyVector = FALSE)
  text_of <- function(fl, field) purrr::map_chr(fl, function(x) as.character(x[[field]] %||% ""))
  flags <- purrr::map2(batches, seq_len(nrow(items)), function(b, i) {
    fl = if (length(b$reply$items)) b$reply$items[[1]]$flags %||% list() else list()
    tibble::tibble(item = rep(items$id[i], length(fl)), set = rep(items$set[i], length(fl)),
                   check = text_of(fl, "check"), label = as.character(unname(check_label(text_of(fl, "check")))),
                   level = text_of(fl, "level"), quote = text_of(fl, "quote"),
                   quote_found = purrr::map_lgl(fl, function(x) isTRUE(quote_found(x$quote, items$shown[i]))),
                   why = text_of(fl, "why"))
  }) |> dplyr::bind_rows()
  calls <- tibble::tibble(step = "review", item = items$id,
                          status = purrr::map_chr(batches, function(b) as.character(b$status %||% "failed")),
                          seconds = purrr::map_dbl(batches, function(b) as.numeric(b$seconds %||% NA_real_)),
                          attempts = purrr::map_int(batches, function(b) as.integer(b$attempts %||% NA_integer_)),
                          refused = purrr::map_chr(batches, function(b) paste(c(unlist(b$refused), if (!identical(b$status, "ok")) unlist(b$error)), collapse = " || ")))
  utils::write.csv(flags, file.path(run, "flags.csv"), row.names = FALSE)
  utils::write.csv(calls, file.path(run, "calls.csv"), row.names = FALSE)
  if (any(calls$status != "ok")) say(paste("Not reviewed:", paste(calls$item[calls$status != "ok"], collapse = ", ")))
}
say(paste("Run folder:", run))
flags <- utils::read.csv(file.path(run, "flags.csv"), colClasses = c(quote_found = "logical"))
calls <- utils::read.csv(file.path(run, "calls.csv"))
model_id <- sub(paste0(set_tag, "$"), "", sub("^[^_]*_", "", basename(run)))


# 3. Match the flags to the planted faults. One call per flawed question, to the postdoc's model, in
#    a fresh chat with no tools that is not the review's. It sees the question, its planted faults
#    and its flags, and says which flag (if any) describes each fault. A reply that uses a flag twice
#    or leaves a fault out is refused and tried again, as in the app.
MATCH_INSTRUCTIONS <- paste(
  "You compare an expert review of one survey question with the faults that were planted in it.",
  "For each planted fault, give the number of the one flag that describes it, or null.",
  "A flag matches a fault when it names the same problem in the same part of the question.",
  "One flag matches at most one fault. Do not match on topic alone. When unsure, give null and \"none\".",
  "Say \"exact\" when the flag names the fault as stated, \"approximate\" when it names the same problem less precisely,",
  "and \"none\" when no flag describes it.",
  "Reply with one JSON object and nothing else:",
  "{\"matches\": [{\"problem_id\": \"F1-P1\", \"flag\": 2, \"match\": \"exact\"}, {\"problem_id\": \"F1-P2\", \"flag\": null, \"match\": \"none\"}]}")
if (RUN_MATCHING) {
  flawed <- items |> dplyr::filter(set == "flawed")
  match_chat <- make_chat_live(APP_ROLES, key)
  jobs <- purrr::map(flawed$id, function(i) {
    fs = faults |> dplyr::filter(id == i)
    fl = flags |> dplyr::filter(item == i)
    user = paste0("THE QUESTION\n", flawed$shown[flawed$id == i], "\n\nPLANTED FAULTS\n",
                  paste0(fs$problem_id, ": ", fs$problem, collapse = "\n"), "\n\nFLAGS\n",
                  if (nrow(fl)) paste0(seq_len(nrow(fl)), ". ", fl$label, " (", fl$level, "): \"", fl$quote, "\". ", fl$why, collapse = "\n")
                  else "(none)")
    validate = function(obj) {
      ms = obj$matches
      ids = purrr::map_chr(ms, function(x) as.character(x$problem_id %||% ""))
      used = unlist(purrr::map(ms, "flag"))
      kinds = purrr::map_chr(ms, function(x) as.character(x$match %||% ""))
      problems = c(if (!setequal(ids, fs$problem_id) || anyDuplicated(ids)) "give each planted fault exactly once",
                   if (anyDuplicated(used)) "a flag is used for two faults",
                   if (any(!used %in% seq_len(nrow(fl)))) "a flag number is not in the list",
                   if (!all(kinds %in% c("exact", "approximate", "none"))) "match must be exact, approximate or none",
                   if (any(purrr::map_lgl(ms, function(x) is.null(x$flag) != identical(x$match, "none")))) "a null flag goes with none, and only then")
      if (length(problems)) stop(paste(problems, collapse = "; "), call. = FALSE)
    }
    list(chat = match_chat("postdoc", MATCH_INSTRUCTIONS, 8000L), role = "postdoc", say = user, validate = validate,
         needs = character(0), step = "evaluate")
  })
  # role_turns() sends REVIEW_AT_ONCE calls together (4 in the app, to suit one analyst). The test
  #   raises it for this session only.
  assign("REVIEW_AT_ONCE", as.integer(AT_ONCE), envir = environment(role_turns))
  say(paste("Matching", length(jobs), "questions"))
  llm_clear_counters(llm_session_id())
  replies <- role_turns(jobs)
  failed <- flawed$id[purrr::map_lgl(replies, function(r) r$status != "ok")]
  if (length(failed)) stop("The matching did not come back for ", paste(failed, collapse = ", "), ". Run it again.", call. = FALSE)
  matches <- purrr::map2(replies, flawed$id, function(r, i) {
    fl = flags |> dplyr::filter(item == i)
    ms = r$reply$matches
    n = purrr::map_int(ms, function(x) if (is.null(x$flag)) NA_integer_ else as.integer(x$flag))
    tibble::tibble(problem_id = purrr::map_chr(ms, "problem_id"), match = purrr::map_chr(ms, "match"),
                   flag_check = fl$check[n], flag_level = fl$level[n], flag_why = fl$why[n], checked_by = "")
  }) |> dplyr::bind_rows() |>
    dplyr::inner_join(faults |> dplyr::select(problem_id, type = problem_type, problem), by = "problem_id") |>
    dplyr::select(problem_id, type, problem, match, flag_check, flag_level, flag_why, checked_by) |>
    dplyr::arrange(match(problem_id, faults$problem_id))
  calls <- calls |> dplyr::filter(step != "match") |>
    dplyr::bind_rows(tibble::tibble(step = "match", item = flawed$id, status = "ok",
                                    seconds = purrr::map_dbl(replies, "seconds"), attempts = purrr::map_int(replies, "attempts"),
                                    refused = purrr::map_chr(replies, function(r) scrub(paste(unlist(r$refused), collapse = " || ")))))
  utils::write.csv(matches, file.path(run, "matches.csv"), row.names = FALSE, na = "")
  utils::write.csv(calls, file.path(run, "calls.csv"), row.names = FALSE)
}
stopifnot("No matches.csv in the run folder: set RUN_MATCHING to TRUE" = file.exists(file.path(run, "matches.csv")))
matches <- utils::read.csv(file.path(run, "matches.csv"), colClasses = "character", na.strings = character(0))


# 4. Count. A fault is found when its match is "exact" or "approximate", at the level of the flag
#    it was matched to.
found <- matches |> dplyr::mutate(found = match != "none")
n_found <- sum(found$found)
n_fix <- sum(found$found & found$flag_level == "fix")
by_type <- found |> dplyr::group_by(type) |> dplyr::summarise(found = sum(found), known = dplyr::n()) |> dplyr::arrange(dplyr::desc(known), type)
controls <- flags |> dplyr::filter(set == "control")
n_control_fix <- sum(controls$level == "fix")
q_control_fix <- dplyr::n_distinct(controls$item[controls$level == "fix"])
q_control_consider <- dplyr::n_distinct(controls$item[controls$level == "consider"])
n_checked <- sum(found$found & nzchar(trimws(found$checked_by)))


# 5. Write the paragraph for the Methodology page, and the run's summary. A run folder with no
#    flow.txt was reviewed by the earlier version.
team_run <- file.exists(file.path(run, "flow.txt"))
flow <- if (team_run) "in which a postdoc reviews each question and a faculty reviewer checks the review" else
  "of the earlier version, in which one assistant did the whole review"
paragraph <- paste0(
  "In that run (", substr(basename(run), 1, 10), ", model ", model_id, "), ", flow, ", the reviewer flagged ", n_found,
  " of the ", n_faults, " planted faults (", round(100 * n_found / n_faults), " percent): ", n_fix, " as \"fix\" and ", n_found - n_fix,
  " as \"consider\". By kind of fault it found ", paste0(by_type$type, ": ", by_type$found, " of ", by_type$known, collapse = ", "),
  ". On the ", n_controls, if (first_set) " well-tested" else " sound", " questions it raised ", n_control_fix, " \"fix\" flags, on ", q_control_fix, " of them, and \"consider\" flags on ",
  q_control_consider, ". The flags were matched to the planted faults by the AI model in a separate step; a person has checked ",
  n_checked, " of the ", n_found, " matches.")
if (first_set) writeLines(paragraph, file.path("www", "gold_summary.md"), useBytes = TRUE)
missed <- found |> dplyr::filter(!found)
writeLines(c(
  paste("# Gold run", basename(run)), "", paragraph, "",
  paste0("Quotes found in the question: ", sum(flags$quote_found), " of ", nrow(flags), " (", round(100 * mean(flags$quote_found)), " percent)."), "",
  "## By kind of fault", "", "| Kind | Found | Planted |", "|---|---|---|",
  paste0("| ", by_type$type, " | ", by_type$found, " | ", by_type$known, " |"), "",
  "## Planted faults not found", "", if (nrow(missed)) paste0("- ", missed$problem_id, " (", missed$type, "): ", missed$problem) else "None.", "",
  "## Calls", "", "| Step | Item | Status | Seconds | Attempts | Refused |", "|---|---|---|---|---|---|",
  paste0("| ", calls$step, " | ", calls$item, " | ", calls$status, " | ", round(calls$seconds), " | ", calls$attempts, " | ",
         ifelse(is.na(calls$refused), "", calls$refused), " |")),
  file.path(run, "summary.md"), useBytes = TRUE)
cat(paragraph, "\n")

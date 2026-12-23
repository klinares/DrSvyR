# The one command. From inside Surv_estimatoR/:
#   Rscript --no-init-file tests/run_cases.R [--out <folder>]
# Every case of tests/cases/ and one ambiguous case, three times, with the faculty reviewer on
# and off, through run_design(), run_estimates() and run_report(). Prints two tables with
# separate totals and writes results.csv and trace.jsonl to --out (default: tempdir(), which
# is removed when R ends). Exits 1 when a check of the first table fails.
#
#   --replies scripted   (default) no model is called
#   --replies live       paid calls; needs EST_LIVE=yes, --out and the key in the environment
#   --replies recorded --recorded <folder>   plays saved replies back
#   --record             saves the replies under <out>/replies_recorded (live always does)
#   --cases a,b          some cases only; the ambiguous one is ambiguous_silent_on_clusters
source("tests/score_cases.R")

local({
  opts <- score_live_gate(commandArgs(trailingOnly = TRUE))
  if (opts$replies == "scripted") cat(SCORE_SENTENCE, "\n", sep = "")
  source("tests/load.R")
  source("tests/scripted_chat.R")
  source("tests/faults.R")

  out <- opts$out %||% tempdir()
  dir.create(out, showWarnings = FALSE, recursive = TRUE)
  key <- if (opts$replies == "live") Sys.getenv(APP_LLM$key_var)
  if (opts$replies == "live" && !nzchar(key)) {
    stop("No key in the environment variable ", APP_LLM$key_var, ".", call. = FALSE)
  }

  cases <- fault_read_cases()
  ids <- c(names(cases), SCORE_AMBIGUOUS)
  if (!is.null(opts$cases)) {
    unknown <- setdiff(opts$cases, ids)
    if (length(unknown)) stop("Unknown case: ", paste(unknown, collapse = ", "), call. = FALSE)
    ids <- intersect(ids, opts$cases)
  }
  chosen <- cases[intersect(ids, names(cases))]

  # Whether table 2 is a model's work: live, or replies saved from a live run.
  origin <- if (opts$replies == "live") {
    "model"
  } else if (opts$replies == "recorded") {
    saved <- list.files(opts$recorded, pattern = "[.]json$", full.names = TRUE)
    if (!length(saved)) stop("The folder of saved replies is empty.", call. = FALSE)
    score_recording_read(saved[1])$origin
  } else {
    "script"
  }

  env <- new.env()
  env$mode <- opts$replies
  env$key <- key
  env$recorded <- opts$recorded
  env$record <- opts$record || opts$replies == "live"
  env$save_to <- file.path(out, "replies_recorded")
  env$origin <- origin
  env$source <- origin
  env$cases <- cases
  env$cache <- new.env()
  env$script <- yaml::read_yaml(SCORE_REPLIES)
  env$store <- tryCatch(store_open(), error = function(e) NULL)
  env$folder <- tempfile("reports")
  dir.create(env$folder)

  # The E11a tables first: the runs are compared with them.
  cat("\nComputing the fault tables of tests/faults.R ...\n")
  table_ <- if (length(chosen)) fault_table(chosen, cache = env$cache)
  controls <- fault_controls(cases)
  with_controls <- c(controls, chosen[setdiff(names(chosen), names(controls))])
  power <- if (length(chosen)) match_power_table(with_controls, cache = env$cache)
  one <- if (length(chosen)) fault_one_figure(with_controls, cache = env$cache)
  env$expected <- if (!is.null(table_)) table_[table_$counts & table_$figures, ]

  references <- new.env()
  env$reference <- function(case) {
    if (is.null(references[[case$id]])) {
      references[[case$id]] <- score_reference_table(case, fault_raw(case, env$cache))
    }
    references[[case$id]]
  }

  runs <- expand.grid(reviewer = c("on", "off"), rep = 1:3, id = ids,
                      stringsAsFactors = FALSE)
  results <- purrr::pmap(runs, function(reviewer, rep, id) {
    if (rep == 1L && reviewer == "on") cat("running", id, "\n")
    score_one(id, rep, reviewer, env)
  })
  unlink(env$folder, recursive = TRUE)

  rows <- dplyr::bind_rows(purrr::map(results, "rows"))
  rows <- dplyr::bind_rows(rows, score_repeats(rows),
                           if (!is.null(table_)) score_fault_rows(table_, power))
  trace <- dplyr::bind_rows(purrr::map(results, "trace"))
  # The last gate: the files themselves.
  rows <- dplyr::bind_rows(rows, dplyr::mutate(
    score_gate(c(unlist(rows, use.names = FALSE), unlist(trace, use.names = FALSE))),
    case = "results.csv and trace.jsonl"))

  utils::write.csv(rows, file.path(out, "results.csv"), row.names = FALSE, na = "")
  writeLines(purrr::map_chr(seq_len(nrow(trace)), function(i) {
    as.character(jsonlite::toJSON(as.list(trace[i, ]), auto_unbox = TRUE, na = "null"))
  }), file.path(out, "trace.jsonl"))

  # --- on screen ---------------------------------------------------------------------
  cat("\n==============================================================================\n")
  cat("TABLE 1. Computed by R (real tonight)\n")
  cat("==============================================================================\n")
  if (length(chosen)) {
    fault_print(table_)
    fault_print_one(one)
    fault_print_power(power)
  }
  cat("\nSTOP checks fired and Match status in the runs\n")
  writeLines(score_case_lines(rows))
  cat("\nAgainst the references. api: base-R formulas of tests/score_cases.R. NHANES: the\n")
  cat("published estimate and SE at printed precision, and a base-R Korn-Graubard margin. The\n")
  cat("age-adjusted case is not compared with its published figure. Whether an interval holds\n")
  cat("the apipop value is information, not a pass or a fail.\n\n")
  writeLines(score_lines(rows, "1"))
  cat("\n", score_total(rows, "1", "computed by R"), "\n", sep = "")

  cat("\n==============================================================================\n")
  if (origin == "model") {
    cat("TABLE 2. Measured on the model",
        if (opts$replies == "recorded") " (saved replies played back)", "\n", sep = "")
  } else {
    cat("TABLE 2. Set by the script (not a result)\n")
  }
  cat("==============================================================================\n")
  if (origin == "script") {
    cat("Every row below is fixed by the scripted replies, so it is true by construction. The\n")
    cat("misses are planted in tests/replies/scripted.yaml to show that they are counted.\n")
  }
  cat("A right case is proposed by the postdoc. A planted design is handed to the run, so that\n")
  cat("the checks and the reviewer meet it. with/without: compare reviewer on with off.\n\n")
  writeLines(score_lines(rows, "2"))
  cat("\n", score_total(rows, "2",
                        if (origin == "model") "measured on the model" else "set by the script"),
      "\n", sep = "")
  cat("The two totals count different things and are not added.\n")

  cat("\nRuns: ", length(ids), " cases x 3 repeats x reviewer on and off = ", nrow(runs),
      if (!is.null(opts$cases)) " (A SUBSET OF THE CASES, not the full run)", "\n", sep = "")
  skipped <- unique(rows$case[rows$skipped & !grepl("counts=", rows$case)])
  if (length(skipped)) cat("SKIPPED, not passed:", paste(skipped, collapse = ", "), "\n")
  if (origin == "script") cat(SCORE_REPEATS, "\n")
  cat("Written: ", file.path(out, "results.csv"), " and ", file.path(out, "trace.jsonl"), "\n",
      sep = "")
  if (env$record) cat("Saved replies:", env$save_to, "\n")
  failed <- rows[rows$table == "1" & rows$pass %in% FALSE, ]
  if (nrow(failed)) {
    cat("\nFAILED in table 1:\n")
    writeLines(unique(sprintf("  %s | %s | reviewer %s", failed$case, failed$measure,
                              dplyr::coalesce(failed$reviewer, "-"))))
  }
  if (opts$replies == "scripted") cat(SCORE_SENTENCE, "\n", sep = "")
  if (nrow(failed)) quit(save = "no", status = 1L)
})

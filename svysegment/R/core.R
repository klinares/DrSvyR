# core.R for DrSvyR
# Paths, the repository guard, caching, the decision log, and every line of help text the analyst reads.

# Merged from: 
#   project.R
#   00_project.R
#   logging.R
#   help_text.R

# ---- project -----------------------------------------------------------

# Where the workflow is allowed to read and write, and what gets cached.

#   1. The repository boundary
#   2. The work folder
#   3. Remembering the work folder between sessions
#   4. Stage caching

# The repository holds code, templates and the material the language model
#   reads. Everything belonging to a dataset -- the file itself, the technical
#   report, the dictionary, the decision log, the cached fits and every output
#   -- lives in a folder the analyst owns, outside the repository. Nothing in
#   the workflow writes to the repository at run time.

# Requires: fs, digest, purrr, tibble


# Section 1 keeps outputs off the repository. .gitignore prevents committing,
#   which is not the same thing: a file written into the repo is still on disk,
#   still in the working tree, and still one `git add -f` from being published.
#   The guard is what actually prevents it.
#______________________________________________________________________________

# Stamped on every report so an analyst can say which version produced their
#   numbers, and so a reader can ask for that version rather than whatever is
#   current. Bump it when anything that changes a result changes.
WISE_VERSION <- "1.0"

# Where this code is living, which is what the write guard below is protecting.

# Shiny sets the working directory to the app directory before app.R runs --
#   under runApp(), RStudio's Run App button and Posit Connect alike -- so the
#   app folder is getwd(). here::here() is not used: it finds the user's
#   project root, which need not be this folder.
repo_root <- function() fs::path_real(getwd())

# Lexical normalisation rather than resolution, because the target usually does
#   not exist yet -- it is about to be written. A symlink or a Windows junction
#   pointing from outside the repo into it would defeat this; on a single
#   analyst machine that is a theoretical risk rather than a live one, and
#   resolving it would mean walking to the nearest existing ancestor on every
#   write.
# Outputs never land inside the clone. The work folder holds the decision log,
#   the cached fits, the scored survey file and the report, and a git status
#   that lists respondent-level data is one `git add .` away from a disclosure
#   no .gitignore is asked about. The refusal is here rather than only in the
#   screen that picks the folder, because wise_path() is the single place every
#   write is built.
assert_outside_repo <- function(path) {
  p = fs::path_abs(path)
  if (fs::path_has_parent(p, repo_root()))
    stop("That path is inside the app's own folder: ", p, "\n",
         "Outputs, the decision log and scored respondent data belong in the ",
         "session's own folder, never beside the code. This is a bug rather ",
         "than something to configure -- work folders are created under ",
         "tempdir() and cannot normally land here.", call. = FALSE)
  invisible(path)
}


# Section 2 is the work folder. The analyst creates one folder and drops the
#   data file and the technical report into it; everything below is scaffolded
#   rather than required, because a half-built folder tree is a whole category
#   of failure that looks like a bug in the workflow.
#______________________________________________________________________________

WISE_SUBDIRS <- c("data", "docs", "dict", "decisions", "cache", "output")

# The app's tabs, in order. Here rather than in app.R because modules use
#   them to move the analyst (state$goto), and R/ cannot see app.R's objects.
#   Start here is first so it is where the app opens.
WISE_TABS <- c("Start here",
               "1. Project", "2. Design", "3. Items", "4. Domains",
               "5. Review", "6. Search", "7. Model", "8. Names",
               "9. Scoring", "10. Results", "11. Outputs")

.wise <- new.env(parent = emptyenv())
.wise$work_dir <- NULL      # the no-Shiny case: a script, a test, one user
.wise$sessions <- list()    # browser token -> folder, for a shared server



# The work folder has to be per analyst, not per process. On a laptop those
#   are the same thing. On Posit Connect one R process serves several people
#   at once, and a single folder held in this environment means the second
#   analyst to choose one silently redirects the first analyst's writes into
#   it -- scored respondent-level files included. That is a disclosure, not a
#   bug, so the folder is keyed on the Shiny session.

# Shiny hands the current session to anything called inside a reactive and
#   NULL to anything called outside one. The NULL case is a test script, which
#   gets the single .wise$work_dir slot instead.
.wise_session <- function() shiny::getDefaultReactiveDomain()

work_dir <- function() {
  s = .wise_session()
  p = if (is.null(s)) .wise$work_dir else .wise$sessions[[s$token]]
  if (is.null(p))
    stop("No work folder for this session. Load a survey on 1. Project first.",
         call. = FALSE)
  p
}

# Every path the workflow writes to is built here, so the guard is applied once
#   rather than remembered at each call site.
wise_path <- function(...) {
  assert_outside_repo(fs::path(work_dir(), ...))
}

# The work folder, made rather than chosen.

# A temporary folder per session, made rather than chosen: on a shared server
#   the analyst has no filesystem to point at, and the server's belongs to
#   every session at once. The analyst downloads the report and the survey
#   with segments from the Outputs screen. Everything writes through
#   wise_path(), so nothing else needs to know where the folder is.
open_session_folder <- function() {
  path = fs::path(tempfile("svysegment_"))
  fs::dir_create(fs::path(path, WISE_SUBDIRS))
  s = .wise_session()
  if (is.null(s)) {
    .wise$work_dir <- path
  } else {
    tok = s$token
    .wise$sessions[[tok]] <- path
    # Deleted when the session ends, not merely forgotten. A forgotten folder
    #   is respondent data left on a shared server with nobody's name on it.
    s$onSessionEnded(function() {
      .wise$sessions[[tok]] <- NULL
      try(fs::dir_delete(path), silent = TRUE)
    })
  }
  invisible(path)
}

# The demonstration survey. One place to look: data/ beside app.R. It ships
#   with the app, so a deployment that lost it is a deployment that was
#   bundled wrong -- returning NULL makes the Project screen say so rather
#   than fail.
demo_survey_path <- function() {
  d = fs::path(getwd(), "data")
  cand = if (fs::dir_exists(d))
    fs::dir_ls(d, regexp = "[.](sav|zsav|dta)$", fail = FALSE) else character(0)
  if (length(cand)) as.character(cand[[1]]) else NULL
}


# Returns NULL rather than erroring when there is nothing remembered or the
#   folder has since moved, so the app can offer it as a default and fall back
#   to asking.



# What a domain variable is called on the page
#______________________________________________________________________________

# The variable name is the key and stays the key: cfg$aux, the scored frame,
#   svyby's by-formula and the indicator matrices are all built from it, and a
#   population share computed against a display name would be computed against
#   nothing. So the label is resolved at the moment of rendering and never
#   substituted into the data.

# Defaults to the variable name, so a configuration written before labels
#   existed reads exactly as it did.
aux_label <- function(cfg, v) {
  labs = cfg$aux_labels %||% character(0)
  lab = if (v %in% names(labs)) as.character(labs[[v]]) else NA_character_
  if (is.na(lab) || !nzchar(lab)) v else lab
}

# Headings carry both, because a reader needs the words and a methodologist
#   re-running this needs the column. Prose carries the label alone.
aux_heading <- function(cfg, v) {
  lab = aux_label(cfg, v)
  if (identical(lab, v)) v else paste0(lab, " (", v, ")")
}

# The order the analyst declared, or NULL where there is nothing to declare it
#   from. Every table and figure of a domain reads it from here, so they cannot
#   disagree about the order of the same categories.
aux_levels <- function(state, v) {
  d = state$demo_dat
  if (is.null(d) || !v %in% names(d)) NULL else levels(d[[v]])
}

# The survey details the analyst records on Items, in the order the prompts
#   show them. The research question is kept apart, in state$question.
SURVEY_FIELDS <- c(survey = "Survey", population = "Population",
                   topic = "What the battery asks about", notes = "Other context")

# The survey as the prompts read it: one labelled line per field filled in,
#   and "" when none is.
survey_context_text <- function(info) {
  vals = purrr::map_chr(names(SURVEY_FIELDS), function(f) trimws(info[[f]] %||% ""))
  filled = nzchar(vals)
  paste0(SURVEY_FIELDS[filled], ": ", vals[filled], collapse = "\n")
}


# Errors that say where they came from
#______________________________________________________________________________

# try(expr, silent = TRUE) keeps the message and throws the call stack away.
#   That is why a failure in a results panel could report "non-conformable
#   arguments" and nothing else -- true, unhelpful, and impossible to place
#   without rerunning the whole session under a debugger.

# A calling handler runs at the moment the error is signalled, while the stack
#   is still standing, so the stack is captured there and the condition is let
#   through to tryCatch to unwind as usual. The app's own functions are the
#   ones in the global environment after R/ is sourced, so the deepest frame
#   that is one of ours is the place worth naming; everything below it is
#   dplyr or survey internals that mean nothing to an analyst.

# purrr and rlang wrap an error raised inside map() in one that names the
#   index, and keep the original as $parent. The innermost error is the cause.
root_cause <- function(e)
  if (inherits(e$parent, "condition")) root_cause(e$parent) else e

# The returned object is shaped exactly like try()'s, so every existing call
#   site keeps working and simply gets a better message.
wise_try <- function(expr, what = "This step") {
  trace = NULL

  res = tryCatch(
    withCallingHandlers(
      expr,
      error = function(e) {
        trace <<- vapply(sys.calls(), function(cl)
          tryCatch(deparse(cl[[1]])[1], error = function(...) NA_character_),
          character(1))
      }),
    error = function(e) e)

  if (!inherits(res, "condition")) return(res)

  ours = if (is.null(trace)) character(0)
         else trace[!is.na(trace) & trace %in% ls(globalenv())]
  where = if (length(ours)) ours[length(ours)] else NA_character_

  # A fresh condition rather than an edited one: an rlang error prints the
  #   whole chain it wraps, so editing its message would still show purrr's
  #   "In index: 1. Caused by error:" ahead of the cause.
  res = simpleError(paste0(
    what, " failed",
    if (!is.na(where)) paste0(" in ", where, "()") else "",
    ": ", conditionMessage(root_cause(res))))

  # The full stack goes to the work folder rather than into a notification an
  #   analyst cannot copy out of. Wrapped because a failure before the folder
  #   is chosen must not turn into a second failure about logging the first.
  try({
    p = fs::path(work_dir(), "errors.log")
    cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), " | ", res$message, "\n",
        if (length(trace)) paste0("  ", rev(trace), collapse = "\n") else "",
        "\n\n", sep = "", file = p, append = TRUE)
  }, silent = TRUE)

  invisible(structure(paste0("Error: ", res$message, "\n"),
                      class = "try-error", condition = res))
}

# The other half of wise_try() at every call site: TRUE, after telling the
#   analyst why, when res failed. So a handler reads
#   if (wise_failed(res)) return()
#   and the notification is worded and timed the same everywhere. It stays up
#   until dismissed, because the analyst needs to read which step failed.
wise_failed <- function(res, prefix = NULL) {
  if (!inherits(res, "try-error")) return(FALSE)
  shiny::showNotification(paste0(prefix, conditionMessage(attr(res, "condition"))),
                          type = "error", duration = NULL)
  TRUE
}

# Named dimension checks, so a mismatch reports the two things that disagreed
#   rather than "non-conformable arguments". Used at the points where a matrix
#   built from the respondents meets one built from the estimates: that is
#   where a domain level with no respondents, or a segment count that moved
#   under a refit, actually shows up.
check_dims <- function(n, expected, what, detail = NULL) {
  if (!isTRUE(n == expected))
    stop(what, ": expected ", expected, " but got ", n, ".",
         if (!is.null(detail)) paste0(" ", detail) else "",
         call. = FALSE)
  invisible(TRUE)
}


# Section 4 caches the expensive stages. The analyst's loop is drop an item,
#   refit, look, repeat: without caching, every pass re-runs the replicate
#   design and the whole dimension search, neither of which changed.
#______________________________________________________________________________

cache_file <- function(stage, key) {
  wise_path("cache", paste0(stage, "_", substr(key, 1, 12), ".rds"))
}

cache_read <- function(stage, key) {
  f = cache_file(stage, key)
  if (fs::file_exists(f)) readRDS(f) else NULL
}

cache_write <- function(stage, key, value) {
  saveRDS(value, cache_file(stage, key))
  invisible(value)
}

# The pattern every stage uses. Cached results are returned silently; a miss
#   says so, because a stage the analyst expected to be instant and was not is
#   usually a sign that something upstream changed when they did not mean it to.
cached <- function(stage, key, compute) {
  hit = cache_read(stage, key)
  if (!is.null(hit)) return(hit)
  message("Running ", stage, " (no cached result for this specification).")
  cache_write(stage, key, compute())
}

# ---- logging -----------------------------------------------------------

# The decision log.

# Every choice the analyst makes is written to the work folder as it is made,
#   with the evidence that was in front of them at the time. Two reasons. The
#   analyst is not a modeller, so "the analyst decided" is only a real defence
#   if the basis for the decision travels with it. And a specification arrived
#   at through several rounds is defensible when the rounds are disclosed and
#   not otherwise.

# Append-only markdown rather than a structured format: it is read by people,
#   it diffs, and a corrupted line costs one entry rather than the file.

# Requires: fs, glue

WISE_LOGS <- c(
  scope      = "00_scope.md",
  design     = "01_design.md",
  recodes    = "02_recodes.md",
  iterations = "03_iterations.md",
  dimension  = "04_dimension.md",
  labels     = "05_labels.md")

log_path <- function(which) {
  wise_path("decisions", WISE_LOGS[[which]])
}

# stamp is passed in rather than taken from the clock, so a caller that needs
#   several entries to share a time can do that, and so this is testable.
log_decision <- function(which, heading, decision, evidence = NULL,
                         stamp = format(Sys.time(), "%Y-%m-%d %H:%M")) {
  f = log_path(which)
  if (!fs::file_exists(f)) {
    cat("# ", tools::toTitleCase(gsub("_", " ", which)), "\n\n",
        "Written by svysegment as decisions are made. Do not edit; it is the ",
        "record of what was chosen and why.\n", sep = "", file = f)
  }

  cat("\n## ", heading, "\n",
      "_", stamp, "_\n\n",
      decision, "\n",
      if (!is.null(evidence)) paste0("\n**Evidence at the time**\n\n", evidence, "\n")
        else "",
      sep = "", file = f, append = TRUE)

  invisible(f)
}

# A table rendered as markdown, for the evidence block. Kept here rather than
#   pulling in a formatting package for one job.
log_table <- function(df) {
  hdr = paste0("| ", paste(names(df), collapse = " | "), " |")
  sep = paste0("| ", paste(rep("---", ncol(df)), collapse = " | "), " |")
  rows = purrr::map_chr(seq_len(nrow(df)), function(i)
    paste0("| ", paste(as.character(unlist(df[i, ])), collapse = " | "), " |"))
  paste(c(hdr, sep, rows), collapse = "\n")
}

read_decisions <- function(which) {
  f = log_path(which)
  if (fs::file_exists(f)) paste(readLines(f, warn = FALSE), collapse = "\n") else ""
}

# How many times the analyst went back and refitted. Printed in the report,
#   because fit statistics reported after a search are optimistic and a reader
#   cannot discount what they are not told.
iteration_count <- function() {
  f = log_path("iterations")
  if (!fs::file_exists(f)) return(0L)
  sum(grepl("^## ", readLines(f, warn = FALSE)))
}

# ---- help_text ---------------------------------------------------------

# Every instruction the analyst reads, in one place.

# Kept together rather than scattered through the modules so the wording can be
#   revised without touching any logic, and so it is obvious at a glance what
#   the app claims to explain. Written for an analyst who designed the
#   questionnaire and does not fit latent variable models: say what the number
#   means for the decision in front of them, not what the statistic is.

WISE_HELP <- list(

  project = paste(
    "Upload the survey file (SPSS or Stata), or use the demonstration survey.",
    "Your file is only read; the tool works in a temporary folder of its own",
    "that is deleted when you close the tab."),

  context = paste(
    "These details go into the prompt that drafts each segment's name, and",
    "into every written reading of the results, so the wording fits your",
    "survey and what you want to know. They never change a number, and the",
    "model still describes each segment only from how its members answered.",
    "The research question also sets what the report leads with."),

  design = paste(
    "Complex surveys are not simple random samples: people are selected in",
    "groups, and some count for more than others. Tell the app which columns",
    "record that, and it will check whether the specification holds together.",
    "The variable named 'strata' is not always the stratum -- read the labels.",
    "If the file has no strata or sampling units, say so: the interviewer, or",
    "random groups of respondents, then stand in for them, and the report says",
    "what the intervals do and do not reflect. Tick the quota box if",
    "respondents were not selected at random."),

  na_codes = paste(
    "Answers like 'don't know' and 'refused' are stored as numbers. These were",
    "read from the file itself. Leave them checked to treat them as missing.",
    "Uncheck one only if you want it kept as a real answer category."),

  items = paste(
    "Choose the questions that belong to one battery -- items you would expect",
    "to hang together because they ask about the same underlying thing. Three",
    "at minimum, and more is usually better. You can change this later."),

  variation = paste(
    "The chart and table show how people actually answered. Look for an item",
    "where nearly everyone gave the same response: it will not help",
    "distinguish anyone from anyone else, however sensible the question. The",
    "Modal % column is that number. Anything above 85% is worth a second look.",
    "\n\nShared with fewest is how many respondents answered this item and the",
    "item it overlaps least with. A zero means the two were asked of different",
    "people -- a split ballot -- and no model can relate them however well they",
    "belong together."),

  domains_pick = paste(
    "Choose the background variables you want to compare across -- age, sex,",
    "region, education, and so on. These are not part of the model. They are",
    "how you will describe who ended up where. Items already in your battery",
    "are excluded."),

  recode_map = paste(
    "One box per answer category. Type the group you want it to belong to.",
    "Typing the same name against two categories merges them. Leaving a box",
    "empty treats that category as missing.",
    "\n\nThe reference level is the group later comparisons are read against.",
    "The dropdown offers whatever groups you have typed. This one is yours to",
    "choose -- it decides how the findings read, so it depends on what you",
    "want to say, not on anything in the data."),

  recode_cut = paste(
    "This variable is a number, so it is cut into bands. Give the cut points",
    "and a name for each band. There should be one fewer name than cut point.",
    "The distribution below is what people actually reported."),

  recode_result = paste(
    "Counts for each collapsed group. A group under about thirty respondents",
    "will produce an estimate with an interval too wide to act on -- merge it",
    "into a neighbour or accept that it cannot be reported."),

  recode_audit = paste(
    "What each original answer became. Read this once. It is the only place a",
    "mistake here would show: nothing will fail, no statistic will look wrong,",
    "and every later table would quietly be about the wrong people."),

  config = paste(
    "Everything you have decided, in the order you decided it. Read it as a",
    "whole rather than field by field: this is the analysis that is about to",
    "run, and it is the last point at which changing your mind is cheap."),

  config_commit = paste(
    "Approving records the configuration and the data dictionary and starts",
    "the decision log. You can still go back afterwards,",
    "but going back means going back through the model search."),

  search = paste(
    "The model will be fitted at every plausible number of groups.",
    "No number is correct in the abstract -- you are choosing between",
    "descriptions of the same people. The statistics support that choice; they",
    "do not make it."),

  profiles = paste(
    "Each line is one group, and the height at each item is where that group",
    "sits on it, rescaled so every item spans the same range. This is the",
    "picture to judge. Two lines that track each other describe the same",
    "people twice, which means the number is too high. Lines that cross --",
    "one group high where another is low -- are what distinct groups look",
    "like. If nothing crosses anywhere, people may differ in degree rather",
    "than in kind, and the other model would say so with far fewer numbers."),

  dimension_choice = paste(
    "Enter the number you want. Nothing is suggested and no number is",
    "pre-filled, because whichever appeared here first would become the",
    "answer. Your choice is recorded with the evidence above it before any",
    "interpretation is offered."),

  search_reading = paste(
    "Now that your choice is recorded, the AI Survey Methodologist will read the",
    "evidence and say what it supports. It cannot change what was logged. If",
    "it changes your mind, enter a different number -- both are recorded, and",
    "that is the honest record of how the decision was reached."),

  final_model = paste(
    "The search compared sizes. This fits the one you chose, properly, and",
    "reports what it does not account for. It is cached, so coming back to",
    "this screen does not refit and the group numbering cannot shift under",
    "your labels."),

  level_pattern = paste(
    "How much of the difference between groups is level and how much is",
    "pattern. Each item's expected answer is put on a 0-to-1 scale first, so a",
    "binary item and a seven-point item contribute the same possible spread.",
    "A ratio well under 1 says the groups differ mainly in how high they",
    "answer overall -- that is a continuum, and a class model is cutting it",
    "into slices rather than finding types. Near or above 1 says the groups",
    "reorder the items, which is structure no single scale holds. This is the",
    "number to look at before reporting groups as though they were kinds of",
    "people."),

  diagnostics = paste(
    "These say how well the model accounts for the answers people gave.",
    "\n\nEvery one of them ranks items or pairs. None is a test, none has a",
    "threshold, and an item at the bottom of a ranking is not thereby a bad",
    "item -- something has to be last. Whether an item belongs is a question",
    "about the question, which is yours and not the model's."),

  measurement_variance = paste(
    "Every number above is an estimate from a sample, so every one of them has",
    "a margin. Getting an honest margin under a complex design means refitting",
    "the whole model many times over -- once for each replicate of the sample",
    "-- and seeing how far the answer moves.",
    "\n\nThis is the reason the tool exists. Standard software computes that",
    "margin as if people had been picked one at a time and independently, and",
    "yours were not. How much difference that makes is a property of this",
    "survey and of the quantity being estimated, not a constant: the report",
    "states the factor it came to on your data. Where it is large, a",
    "difference that looks real under the independence assumption is not.",
    "\n\nWhat to do with it: where two groups' bands overlap on an item, the",
    "data do not separate them on that item, whatever the lines appear to do."),

  refit = paste(
    "You may go back once to remove an item. The limit is not about your",
    "judgement: a model narrating diagnostics will always find a plausible",
    "reason to drop something, and an unbounded loop ends with a battery",
    "selected to fit rather than one that measures.",
    "\n\nWhatever you do, the number of rounds appears in the report. Fit",
    "statistics reported after a search are optimistic, and a reader cannot",
    "discount what they are not told."),

  labels = paste(
    "Names are drafted one at a time from the response pattern and the question",
    "wording. The model sees no respondent records and no statistics -- only",
    "the pattern it is naming.",
    "\n\nNothing computed depends on these. A wrong name is a presentation",
    "error, not a statistical one, and every table stays checkable against the",
    "numbers above it."),

  labels_check = paste(
    "The profile sits beside each name because that is the check: does the",
    "name describe the shape next to it? A name that sounds right and does not",
    "match the picture is the failure this screen exists to catch.",
    "\n\nWhether you edited the names is recorded. Accepting all of them",
    "unchanged is not wrong, but the report will say so, because a reader",
    "should know whether a person looked."),

  scoring = paste(
    "The model was built on people who answered every item. Scoring extends to",
    "people who answered most of them, because item nonresponse is not random",
    "and leaving them out would select on the very thing being measured. The",
    "counts below say how many of each."),

  shares = paste(
    "A check on the scoring, not the figure to report. Assigned share is the",
    "weighted share of respondents placed in each segment. Model prevalence is",
    "the size of the segment in the population, estimated as a parameter of",
    "the model rather than by counting people into bins, and that is the one",
    "that belongs in a write-up: it is on the Segments tab of the report with",
    "its interval.",
    "\n\nThe gap is what to read here. Placing each respondent in their most",
    "likely segment flattens the differences between segments, so the assigned",
    "shares sit closer to even than the prevalences do. A large gap and a low",
    "entropy are the same finding twice: the segments overlap, and assignment",
    "is losing information the model has. That loss is what the corrected",
    "column in the domain tables puts back."),

  quality = paste(
    "How confidently each respondent was placed, against how many items they",
    "answered. Someone who answered everything is placed on more information",
    "than someone who answered half.",
    "\n\nA sharp fall at the low end means the floor is set too low: those",
    "respondents are being assigned on too little, and their scores carry more",
    "error than the rest. That error depends on item nonresponse, so it is not",
    "spread evenly across the sample."),

  domains = paste(
    "The same quantity three ways. Unweighted ignores the survey design.",
    "Design-based accounts for it. Corrected additionally removes the",
    "flattening that assigning people to groups introduces.",
    "\n\nThe gap between the first two is what ignoring the design costs. The",
    "gap between the last two is what the assignment costs. Neither is an",
    "error to be fixed; both are quantities worth knowing before you quote a",
    "number."),

  invariance = paste(
    "One assumption worth knowing before you quote any of this. Comparing",
    "groups takes for granted that each question works the same way in all of",
    "them -- that 'trust the courts' means the same thing to a 25-year-old and",
    "a 65-year-old, and is answered on the same footing.",
    "\n\nThat has not been tested here, and testing it is a separate piece of",
    "work. If an item is understood differently by one group, the difference",
    "you see may be about the question rather than about what it measures. The",
    "two look identical in this table. Where you have reason to suspect it, ask",
    "a methodologist trained in psychometrics."),

  estimator_gap = paste(
    "Read every shift against the design-based standard error underneath it.",
    "A shift well inside that error is not moving anything the data can",
    "resolve, whatever it looks like in the table.",
    "\n\nThe last row is the one to remember: it says how much wider the",
    "honest interval is than the one standard software would have given you.",
    "Where it is around two, a difference that looked significant under the",
    "defaults needs to be twice as large before it really is."),

  resolved = paste(
    "Which pairs of levels actually separate, worked out here rather than by",
    "eye. Each pair is a design-based test on the difference, adjusted for the",
    "number of comparisons within this domain.",
    "\n\nThe tests run on the design-based column deliberately. Assignment",
    "flattens differences, so a pair that separates there separates despite",
    "the flattening, and the corrected column can only widen the gap. A pair",
    "not listed is one the data do not separate -- which is not the same as",
    "saying the groups are alike."),

  report = paste(
    "The report is source material, not a finished argument: tables you can",
    "lift, findings you can quote, and the caveats attached to the numbers",
    "they belong to rather than collected at the back.",
    "\n\nEvery table is inside the report, and each one has a button that",
    "saves it as a CSV. You also get your survey file back with the new",
    "columns added. The caveats are assembled from what actually happened in",
    "this run, so one that does not apply to you will not be there."),

  report_save = paste(
    "Saving writes the report exactly as previewed and your survey file with",
    "the new columns added. Nothing has been written yet.",
    "\n\nThe report is a single HTML file with the figures inside it, so it",
    "can be emailed as one attachment and opens in Word if a Word document is",
    "what someone wants."),

  finished = paste(
    "Two things to carry forward. The delivered file holds the posterior",
    "columns as well as the assignment: cross-tabulating the assignment on its",
    "own puts back the flattening the corrected column removed, and the",
    "variable label in the file says so.",
    "\n\nThe decision log, inside the report, is the record of how this",
    "analysis was reached. If anyone asks why this number of groups rather",
    "than another, the answer and the evidence behind it are both in there.")
)

# One consistent block. Muted rather than styled as an alert, because most of
#   this is orientation and an app that shouts at every step stops being read.

# Colours come from Bootstrap variables rather than fixed hex, so the same
#   markup reads correctly in light and dark without the module knowing which
#   is in use.
help_box <- function(key) {
  txt <- WISE_HELP[[key]]
  if (is.null(txt)) return(NULL)
  shiny::tags$div(
    style = paste("background: var(--bs-secondary-bg);",
                  "border-left: 3px solid var(--bs-border-color);",
                  "color: var(--bs-body-color);",
                  "padding: 8px 12px; margin: 6px 0 12px 0;",
                  "font-size: 90%; white-space: pre-line;"),
    txt)
}

# The model's own voice, distinguished from the app's. Same variables so it
#   follows the theme.
advice_box <- function(...) {
  shiny::tags$div(
    style = paste("background: var(--bs-tertiary-bg);",
                  "border-left: 3px solid var(--bs-primary);",
                  "color: var(--bs-body-color);",
                  "padding: 8px 12px; margin: 12px 0;"),
    ...)
}

# A consequence the analyst should see before they cause it. The fallbacks
#   matter: a fixed background with an inherited foreground is how a panel ends
#   up pale text on a pale block the moment the theme changes underneath it.
warn_box <- function(...) {
  shiny::tags$div(
    style = paste(
      "background: var(--bs-warning-bg-subtle, #fdf6ec);",
      "border-left: 3px solid var(--bs-warning, #d9a441);",
      "color: var(--bs-warning-text-emphasis, var(--bs-body-color));",
      "padding: 8px 12px; margin: 12px 0; font-size: 90%;"),
    ...)
}



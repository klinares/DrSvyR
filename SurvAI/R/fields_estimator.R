# fields_estimator.R: the estimates' fields, R's checks of
# each value, and the builders that turn the fields into the design declaration,
# the request and the published figures. Function definitions and constants only.
#
# One stage, one Approve: the request, the design and any published figure are shown
# together. A figure may be given or withdrawn later; the design and its review stand.
#
# A check's message is read by the chat's model and kept in the decision log, so
# it names no value of the data: it uses the `chat` text of design_checks() or a
# fixed sentence. The `card` text is for the screen only (tool_run.R).
#
# WHAT THE CHAT MAY FILL. A gated field's chat_check asks for the analyst's own
# words before the chat may answer a question that switches a check of R off or
# changes what is compared. The words are matched by pattern, so a phrasing the
# pattern does not know is refused (the analyst can fill the field by hand), and
# the direction of a condition's operator is not checked. Approve shows the value.
#
# AN ANSWER BELONGS TO ITS DESIGN. "Everyone taken" and the reason for a count
# difference are cleared when what they were said about changes, and so is a
# population size whose number of columns no longer matches the stages
# (tl_watch() in tool_estimator.R, with fld_bound_to() here).
#
# THE CONDITIONAL QUESTIONS (everyone taken, only a weight, counts that differ)
# apply while their check can still fire, so that answering another field never
# adds a new question behind the analyst's back; once the columns are answered
# that is exactly when the check has fired.
#
# `example` and `prepare` are read by the contract test only. A prepare here sets
# up the case in which a conditional question exists, through field_set() and
# field_confirm(); the app never calls it.

APP_CARDS <- c(data = "The data file", report = "The technical report", survey = "The survey",
               request = "What to estimate", design = "The sample design", figures = "Published figures")

APP_STAGE_NAMES <- c(plan = "What will be computed")

FLD_NONE <- "none"
FLD_NO_REPORT <- "no technical report"
FLD_EXAMPLE_DATA <- "api example (apiclus1)"
FLD_EXAMPLE_REPORT <- "api example description"
FLD_NOT_STATED <- "not stated"
FLD_CHOICE <- c("I have published figures" = "figures", "none exists" = "none_exists",
                "I did not look" = "did_not_look")
FLD_STATS <- c("by column type", "mean", "proportion")
FLD_EVERY <- "every answer"     # an event: one share for each answer of the column
FLD_MAX_EVERY <- 12L            # answers a column may have for "every answer"
FLD_MAX_REQUESTS <- 24L         # estimates in one run; the text step has ROLE_MAX_TOOL_CALLS calls
FLD_FIGURE_IDS <- c("figure_1", "figure_2", "figure_3")
FLD_FIGURE_PARTS <- c("estimate", "se", "unit", "source", "page", "variance_method", "fpc_used",
                      "weight", "group", "withdrawn", "reason", "variable", "event")
FLD_COUNT_WORDS <- c(n_cases = "cases", n_strata = "strata", n_clusters = "clusters")
FLD_COLUMN_OPS <- "^\\s*(.+?)\\s*(>=|<=|==|>|<|\\s[Ii][Nn]\\s)\\s*(.+?)\\s*$"
FLD_EVENT_OPS <- "^\\s*(>=|<=|==|>|<|[Ii][Nn]\\s)\\s*(.+?)\\s*$"
FLD_F3_STAGES <- "not given for every stage"
FLD_STAGE_ORDER <- paste(
  "Name one population size for each column of the cluster field, in the same order, or say none.",
  "To add a later stage, add its column to the cluster field first.")
FLD_CONDITION_FORM <- paste(
  "Write each condition as a column, an operator (>=, >, <=, <, == or in) and a value,",
  "with the values after 'in' separated by commas.")

# --- the built-in example ------------------------------------------------------

fld_example_data <- function() {
  env <- new.env()
  utils::data("api", package = "survey", envir = env)
  env$apiclus1
}

fld_example_report <- function() {
  tibble::tibble(
    chunk_id = c("api-example#c001", "api-example#c002"),
    heading = c("Sample", "Weights and variance"),
    page = c(NA_integer_, NA_integer_),
    text = c(
      paste("A stand-in description written for this app from the help page of the api data in the",
            "R survey package. apiclus1 is a one-stage cluster sample of California schools: 15 school",
            "districts (column dnum) were sampled from 757, and every school in each selected district",
            "was taken. The sample holds 183 schools. There is no stratification."),
      paste("The column pw is the sampling weight. The column fpc holds the number of school districts",
            "in the population, 757. The variable api00 is the Academic Performance Index in 2000.")))
}

# --- reading the state ---------------------------------------------------------

fld_field <- function(id) field_by_id(APP_FIELDS, id)

# The latest value of a field, proposed or applied; NULL when empty or out of date.
fld_now <- function(state, id) {
  slot <- field_slot(state, id)
  if (identical(slot$status, "empty") || field_stale(fld_field(id), state)) return(NULL)
  slot$value
}

fld_data <- function(state) {
  name <- field_value(state, "data")
  if (is.null(name)) NULL else state$files[[name]]
}

fld_chunks <- function(state) {
  name <- field_value(state, "report")
  if (is.null(name)) NULL else state$reports[[name]]
}

fld_names <- function(state) names(fld_data(state))

fld_columns <- function(x) setdiff(as.character(unlist(x)), FLD_NONE)

# TRUE when the field has been answered and the answer is "none".
fld_is_none <- function(state, id) {
  value <- fld_now(state, id)
  !is.null(value) && !length(fld_columns(value))
}

fld_has_columns <- function(state, id) length(fld_columns(fld_now(state, id))) > 0

fld_is_binary <- function(x) {
  is.logical(x) || (est_is_number(x) && all(est_numbers(x) %in% c(0, 1, NA)))
}

fld_words <- function(x) length(strsplit(trimws(paste(unlist(x), collapse = " ")), "\\s+")[[1]])

# --- conditions ----------------------------------------------------------------

fld_condition_value <- function(text, op, column) {
  parts <- if (op == "in") strsplit(text, ",", fixed = TRUE)[[1]] else text
  parts <- gsub("^[\"']|[\"']$", "", trimws(parts))
  numbers <- suppressWarnings(as.numeric(parts))
  if (!is.null(column) && est_is_number(column) && !anyNA(numbers)) numbers else parts
}

# "column op value" to list(var, op, value), or NULL when it is not of that form.
fld_parse_condition <- function(text, data) {
  found <- regmatches(text, regexec(FLD_COLUMN_OPS, text, perl = TRUE))[[1]]
  if (!length(found)) return(NULL)
  var <- found[2]
  op <- tolower(trimws(found[3]))
  list(var = var, op = op, value = fld_condition_value(found[4], op, data[[var]]))
}

# "op value" for the event of a proportion.
fld_parse_event <- function(text, column) {
  text <- paste(unlist(text), collapse = " ")
  found <- regmatches(text, regexec(FLD_EVENT_OPS, text, perl = TRUE))[[1]]
  if (!length(found)) return(NULL)
  op <- tolower(trimws(found[2]))
  list(op = op, value = fld_condition_value(found[3], op, column))
}

# What is wrong with one parsed condition on a column, or character(0).
fld_condition_problem <- function(column, op, value) {
  tryCatch({
    est_condition(column, op, value)
    character(0)
  }, error = function(e) {
    paste("A condition does not fit its column: an order comparison needs numbers, and a value",
          "after == or in must be one of the column's categories.")
  })
}

fld_conditions_problem <- function(texts, data) {
  parsed <- purrr::map(as.character(unlist(texts)), fld_parse_condition, data = data)
  if (any(purrr::map_lgl(parsed, is.null))) return(FLD_CONDITION_FORM)
  unique(unlist(purrr::map(parsed, function(part) {
    if (!part$var %in% names(data)) return("A condition names a column that is not in the data file.")
    column <- data[[part$var]]
    if (part$op %in% c("==", "in") && gate_is_identifier(column)) {
      return("A condition may not pick out single values of an identifier column.")
    }
    fld_condition_problem(column, part$op, part$value)
  })))
}

# --- the design declaration and R's checks -------------------------------------

# The declaration from the fields. get is fld_now for checking and field_value for
# computing; change replaces fields' values; unset fields are read leniently only
# when lenient is TRUE (a field not yet answered must not fail another field).
fld_decl <- function(state, get = field_value, change = list(), lenient = FALSE) {
  value <- function(id) if (id %in% names(change)) change[[id]] else get(state, id)
  columns <- function(id) fld_columns(value(id))
  one <- function(id) {
    x <- columns(id)
    if (length(x)) x[1]
  }
  counts <- value("counts")
  counts <- if (is.list(counts)) counts[intersect(names(counts), names(FLD_COUNT_WORDS))] else list()
  documented <- purrr::keep(counts, function(x) nzchar(trimws(paste(x))))
  nest <- value("nest")
  answers <- purrr::compact(list(
    all_taken = value("all_taken"),
    weight_only_reason = value("weight_only_reason"),
    count_difference_reason = value("count_difference_reason")))
  given <- c(names(documented), names(answers))
  fpc <- columns("fpc")
  decl_new(
    sampling = value("sample_type") %||% if (lenient) "probability" else "not_known",
    weight = one("weight"),
    strata = columns("strata"),
    cluster = columns("cluster"),
    nest = if (is.null(nest)) lenient else identical(as.character(nest), "yes"),
    fpc = fpc,
    variance_method = if (length(fpc)) "taylor_fpc" else "taylor_wr",
    documented = documented,
    answers = answers,
    evidence = stats::setNames(rep(list("user"), length(given)), given))
}

# design_checks() on the latest values; NULL when there is no file. One drawing of the page asks for
# the same checks once for each box, so the answer is kept in the session's memo (state$memo, an
# environment that ends with the session) while the file and the declared design are the same. It
# is never kept anywhere a second session could read it.
FLD_MEMO_MAX <- 40L
fld_checks <- function(state, change = list()) {
  data <- fld_data(state)
  if (is.null(data)) return(NULL)
  decl <- tryCatch(fld_decl(state, fld_now, change, lenient = TRUE), error = function(e) e)
  run <- function() {
    tryCatch(if (inherits(decl, "error")) stop(decl) else design_checks(data, decl),
             error = function(e) dchk_row("R", "STOP", gate_error(e, "check the design"),
                                          "the design could not be checked."))
  }
  memo <- shiny::isolate(state$memo)
  if (!is.environment(memo) || inherits(decl, "error")) return(run())
  # identical() on the file itself: the same object is settled at once, another file empties the memo
  if (!identical(memo$data, data) || length(memo$found) >= FLD_MEMO_MAX) {
    memo$data <- data
    memo$found <- list()
  }
  key <- digest::digest(decl)
  if (is.null(memo$found[[key]])) memo$found[[key]] <- run()
  memo$found[[key]]
}

# The open problems a design value would cause. The three checks that an answer
# clears have their own fields and are left to them.
fld_design_problems <- function(id, value, state) {
  change <- stats::setNames(list(value), id)
  found <- fld_checks(state, change)
  bad <- found[found$action == "STOP" & !found$check %in% c("A1", "C1", "F4"), ]
  latest <- function(field) if (field == id) value else fld_now(state, field)
  if (is.null(latest("weight"))) bad <- bad[bad$check != "W1", ]
  if (is.null(latest("cluster"))) bad <- bad[bad$check != "SCOPE", ]
  # The population sizes are read within strata and stages: not judged before both.
  if (is.null(latest("strata")) || is.null(latest("cluster"))) {
    bad <- bad[!bad$check %in% c("F1", "F2", "F3"), ]
  }
  # A stage may be added before its population size: the old sizes are then
  # cleared (tl_watch) and asked again, so the two need not change at once.
  short <- grepl(FLD_F3_STAGES, bad$chat, fixed = TRUE)
  if (id == "cluster") bad <- bad[!short, ]
  if (id == "fpc") bad$chat[short] <- FLD_STAGE_ORDER
  repeated <- bad$check == "S2"
  bad$chat[repeated] <- paste(bad$chat[repeated],
                              "If the codes start again in each stratum, set that field to yes first.")
  unique(bad$chat)
}

fld_check_columns <- function(id) {
  force(id)
  function(value, state) {
    x <- as.character(unlist(value))
    if (FLD_NONE %in% x && length(x) > 1L) return("Choose 'none' on its own, or columns without it.")
    fld_design_problems(id, value, state)
  }
}

fld_check_weight <- function(value, state) fld_design_problems("weight", value, state)
fld_check_nest <- function(value, state) fld_design_problems("nest", value, state)

fld_check_sample_type <- function(value, state) fld_design_problems("sample_type", value, state)

fld_check_counts <- function(value, state) {
  if (identical(names(value), "counts")) {
    if (identical(fld_figure_text(value, "counts"), FLD_NOT_STATED)) return(character(0))
    return("The entry 'counts' can only be 'not stated'.")
  }
  if (!all(names(value) %in% names(FLD_COUNT_WORDS))) {
    return("The documented counts are n_cases, n_strata and n_clusters.")
  }
  given <- purrr::map_chr(value, function(x) trimws(paste(unlist(x), collapse = " ")))
  if (!length(given)) return("Give at least one count, or say the documents do not state them.")
  if (!all(grepl("^([0-9]+|[0-9]{1,3}(,[0-9]{3})+)$", given))) return("Each count is a whole number.")
  character(0)
}

# The numbers the analyst has typed in the chat, as written.
fld_typed_numbers <- function(state) {
  text <- paste(analyst_words(state), collapse = " ")
  found <- regmatches(text, gregexpr("[0-9]+([.,][0-9]+)*", text))[[1]]
  c(found, gsub(",", "", found))
}

# --- what the analyst has said -------------------------------------------------

# TRUE when something the analyst typed (or confirmed with a plain yes) holds the
# pattern without a "not" or "no" just before it.
fld_said <- function(state, pattern) {
  words <- tolower(analyst_words(state))
  negated <- paste0("(\\bnot\\b|\\bno\\b|n't|\\bwithout\\b|\\bnever\\b)[^.;,]{0,25}?(", pattern, ")")
  any(grepl(pattern, words, perl = TRUE) & !grepl(negated, words, perl = TRUE))
}

# Each message of the analyst with the chat's or R's message just before it.
fld_exchanges <- function(state) {
  log <- state$chat_log %||% list()
  since <- log[seq_along(log) >= (state$chat_from %||% 1L)]
  purrr::compact(purrr::imap(unname(since), function(m, i) {
    if (!identical(m$who, "you")) return(NULL)
    before <- if (i > 1L && since[[i - 1L]]$who %in% c("chat", "tool")) since[[i - 1L]]$text else ""
    list(question = tolower(paste(before, collapse = " ")), reply = tolower(paste(m$text, collapse = " ")),
         at = i + (state$chat_from %||% 1L) - 1L)
  }))
}

fld_word <- function(x) {
  paste0("(?<![[:alnum:]_])", gsub("([][{}()+*^$|\\\\.?-])", "\\\\\\1", tolower(x)), "(?![[:alnum:]_])")
}

# The documents state no count: said outright, or "no" or "I do not know" to a
# question about the counts.
fld_said_no_counts <- function(state) {
  about <- "\\b(counts?|numbers?|how many)\\b"
  none <- paste0("not stated|\\b(do(es)?( not|n't)|not|no|never)\\b[^.;]{0,40}\\b(state[sd]?|say[s]?|give[sn]?|",
                 "report(ed|s)?|mention(ed|s)?|counts?|numbers?)\\b")
  short <- "^\\s*(no\\b|none|not stated|they do not|they don't|i do not know|i don't know|not sure|no idea)"
  any(purrr::map_lgl(fld_exchanges(state), function(x) {
    (grepl(about, x$reply, perl = TRUE) && grepl(none, x$reply, perl = TRUE)) ||
      (grepl(about, x$question, perl = TRUE) && grepl(short, x$reply, perl = TRUE))
  }))
}

# The chat may fill only numbers the analyst typed.
fld_chat_counts <- function(value, state) {
  if (identical(names(value), "counts")) {
    if (fld_said_no_counts(state)) return(character(0))
    return(paste("Only the analyst can say that the documents state no counts. Ask them, and set it",
                 "only after they answer."))
  }
  given <- purrr::map_chr(value, function(x) trimws(paste(unlist(x), collapse = " ")))
  if (!all(given %in% fld_typed_numbers(state))) {
    "A documented count comes from the analyst: use only a number they typed."
  }
}

fld_applies_nest <- function(state) !fld_is_none(state, "cluster")

fld_applies_all_taken <- function(state) {
  if (fld_is_none(state, "cluster") || fld_is_none(state, "fpc")) return(FALSE)
  if (!fld_has_columns(state, "cluster") || !fld_has_columns(state, "fpc")) return(TRUE)
  "F4" %in% fld_checks(state)$check
}

fld_applies_weight_only <- function(state) {
  !fld_has_columns(state, "strata") && !fld_has_columns(state, "cluster")
}

fld_applies_count_reason <- function(state) {
  found <- fld_checks(state)
  any(found$check == "C1" & found$action %in% c("STOP", "CLEARED"))
}

fld_check_all_taken <- function(value, state) {
  if (!identical(as.character(value), "yes")) {
    paste("A population size on a cluster can be used only when everyone in each selected cluster",
          "was taken. If only some were taken, either add the column of the later stage to the",
          "cluster field (the population sizes are then asked again: one for each stage), or set",
          "the population size to none (the with-replacement method). If you do not know, set it to",
          "none.")
  }
}

# Only the analyst's own answer says that everyone was taken: a sentence that says
# so, or a yes to a question that asked it. The latest word on it decides.
fld_chat_all_taken <- function(value, state) {
  verbs <- "(taken|take|took|selected|sampled|included|interviewed|surveyed|tested)"
  asked <- paste0("\\b(everyone|everybody|every|all)\\b.*\\b", verbs, "\\b|\\b", verbs,
                  "\\b.*\\b(everyone|everybody|every|all)\\b")
  stated <- paste0("\\b(everyone|everybody|every [a-z]+|all( of)?( the)? [a-z]+) (in|within|inside|from|of) ",
                   "(each|every|the|a|those)\\b.*\\b", verbs, "\\b|\\b(everyone|everybody) (was |were |got )?",
                   verbs, "\\b")
  doubt <- paste0("\\b(not|no|only|some|except|but|most|nearly|almost|about|around|half|part|few|",
                  "percent)\\b|n't|\\bsample of\\b|%|[0-9]")
  yes <- "^\\s*(yes|yeah|yep|correct|right|that is right|that's right|exactly|they were|everyone|all of them)\\b"
  later <- purrr::keep(fld_exchanges(state), function(x) x$at > (state$taken_from %||% 0L))
  verdicts <- purrr::map(later, function(x) {
    question <- grepl(asked, x$question, perl = TRUE) && !grepl("\\b(only|some)\\b", x$question, perl = TRUE)
    says <- grepl(asked, x$reply, perl = TRUE)
    if (!question && !says) return(NULL)
    # A question is no statement, though one that holds a doubt still counts against.
    if (grepl("[?]\\s*$", x$reply) && !grepl(doubt, x$reply, perl = TRUE)) return(NULL)
    !grepl(doubt, x$reply, perl = TRUE) &&
      (grepl(stated, x$reply, perl = TRUE) || (question && grepl(yes, x$reply, perl = TRUE)))
  })
  verdicts <- unlist(purrr::compact(verdicts))
  if (!isTRUE(utils::tail(verdicts, 1L))) {
    paste("Only the analyst can say that everyone in each selected cluster was taken. Ask them that",
          "question, and set it only after they answer yes.")
  }
}

fld_check_reason <- function(value, state) {
  text <- paste(unlist(value), collapse = " ")
  if (fld_words(text) < 3) "Give the reason in at least a few words."
  else if (nchar(text) > 300) "Keep the reason under 300 characters."
}

# --- the request ---------------------------------------------------------------

fld_check_data <- function(value, state) {
  data <- state$files[[value]]
  if (is.null(data) || !nrow(data) || !ncol(data)) "The file has no rows or no columns."
}

fld_check_description <- function(value, state) {
  if (nchar(value) > 600) "Keep the description under 600 characters."
  else if (fld_words(value) < 3) "Say a little more: at least a few words."
}

fld_mean_problem <- function(data, variable) {
  tryCatch({
    est_outcome(data, list(variable = variable, stat = "mean"))
    character(0)
  }, error = function(e) "A mean needs a column of numbers with more than two values.")
}

# A mean only for a column of numbers with more than two values; anything else gets shares.
fld_column_stat <- function(x) {
  if (gate_type(x) == "number" && length(unique(x[!is.na(x)])) > 2L) "mean" else "proportion"
}

fld_stat_of <- function(stat, x) {
  if (identical(as.character(stat), FLD_STATS[1])) fld_column_stat(x) else as.character(stat)
}

fld_is_every <- function(text) identical(tolower(trimws(paste(unlist(text), collapse = " "))), FLD_EVERY)

# The answers observed in a column, as the values an event can name: the label of a labelled code
# where one label has one code, else the code.
fld_answers <- function(x) {
  text <- est_text(x)
  seen <- !is.na(text)
  if (is.factor(x)) return(as.list(intersect(levels(x), text)))
  if (inherits(x, "haven_labelled")) {
    labels <- attr(x, "labels", exact = TRUE)
    return(purrr::map(sort(unique(design_plain(x)[seen]), method = "radix"), function(code) {
      label <- names(labels)[match(code, unclass(labels))]
      if (length(label) && !is.na(label) && sum(names(labels) == label) == 1L) label else code
    }))
  }
  values <- if (est_is_number(x)) est_numbers(x)[seen] else text[seen]
  as.list(sort(unique(values[!is.na(values)]), method = "radix"))
}

# Too many shares for one column, or too many estimates for one run.
fld_size_problem <- function(data, variables, stat, event) {
  if (!length(variables) || is.null(stat)) return(character(0))
  each <- purrr::map_int(variables, function(name) {
    x <- data[[name]]
    if (fld_is_every(event) && fld_stat_of(stat, x) == "proportion") length(fld_answers(x)) else 1L
  })
  c(if (fld_is_every(event) && any(each > FLD_MAX_EVERY)) {
      paste0("'", FLD_EVERY, "' is for a column with at most ", FLD_MAX_EVERY,
             " answers: say which answers count as yes.")
    },
    if (sum(each) > FLD_MAX_REQUESTS) {
      paste0("That makes more than ", FLD_MAX_REQUESTS, " estimates: choose fewer columns, or one answer.")
    })
}

fld_mean_problems <- function(data, variables) {
  as.character(unique(unlist(purrr::map(variables, function(name) fld_mean_problem(data, name)))))
}

fld_check_variable <- function(value, state) {
  data <- fld_data(state)
  columns <- as.character(unlist(value))
  if (any(purrr::map_lgl(columns, function(name) gate_is_text(data[[name]]) && gate_is_identifier(data[[name]])))) {
    return("A text column that identifies records cannot be estimated.")
  }
  stat <- fld_now(state, "stat")
  c(if (identical(stat, "mean")) fld_mean_problems(data, columns),
    fld_size_problem(data, columns, stat, fld_now(state, "event")))
}

fld_check_stat <- function(value, state) {
  variables <- fld_columns(fld_now(state, "variable"))
  c(if (identical(as.character(value), "mean")) fld_mean_problems(fld_data(state), variables),
    fld_size_problem(fld_data(state), variables, as.character(value), fld_now(state, "event")))
}

# Every proportion names what it counts, a 0/1 or TRUE/FALSE column included: a silent
# default could report the complement of what was asked.
fld_applies_event <- function(state) {
  stat <- fld_now(state, "stat")
  if (identical(stat, "mean")) return(FALSE)
  variables <- fld_columns(fld_now(state, "variable"))
  data <- fld_data(state)
  if (!identical(stat, FLD_STATS[1]) || !length(variables) || is.null(data)) return(TRUE)
  any(purrr::map_lgl(variables, function(name) fld_column_stat(data[[name]]) == "proportion"))
}

# A condition that fits, and on a 0/1 column does not name a number it cannot hold.
fld_event_problem <- function(column, op, value) {
  problem <- fld_condition_problem(column, op, value)
  if (length(problem)) return(problem)
  if (!is.logical(column) && fld_is_binary(column) && op %in% c("==", "in") && is.numeric(value) &&
      !all(value %in% c(0, 1))) {
    "This column holds only 0 and 1: after == or in, write 0 or 1."
  } else {
    character(0)
  }
}

fld_check_event <- function(value, state) {
  data <- fld_data(state)
  variables <- fld_columns(fld_now(state, "variable"))
  stat <- fld_now(state, "stat") %||% "proportion"
  if (fld_is_every(value)) return(fld_size_problem(data, variables, stat, value))
  shares <- purrr::keep(variables, function(name) fld_stat_of(stat, data[[name]]) == "proportion")
  if (is.null(fld_parse_event(value, NULL))) {
    return(paste("Write the event as an operator and a value, such as == 1, >= 500, == Yes or in A, B,",
                 "or write every answer."))
  }
  unique(unlist(purrr::map(shares, function(name) {
    event <- fld_parse_event(value, data[[name]])
    fld_event_problem(data[[name]], event$op, event$value)
  })))
}

fld_check_by <- function(value, state) {
  if (identical(as.character(value), FLD_NONE)) return(character(0))
  no_design <- list(cluster = character(), weight = NULL, fpc = character())
  groups <- tryCatch(est_by_factor(fld_data(state), no_design, value), error = function(e) NULL)
  if (is.null(groups)) "Groups cannot be made from an identifier column."
  else if (nlevels(groups) > EST_MAX_GROUPS) "That column makes too many groups."
}

fld_check_domain <- function(value, state) {
  if (length(value) > 3L) return("Give at most three conditions.")
  fld_conditions_problem(value, fld_data(state))
}

# Who the estimate is about, in words, from the conditions.
fld_population <- function(state, get = field_value) {
  conditions <- as.character(unlist(get(state, "domain")))
  if (!length(conditions)) return("everyone in the file")
  paste("only cases with", paste(conditions, collapse = " and "))
}

# What is estimated, in words; a proportion names the event it counts.
fld_what <- function(variable, stat, event) {
  if (stat == "mean") paste("Mean of", variable)
  else if (is.null(event)) paste("Share with", variable, "(event not given)")
  else est_share_label(variable, event)
}

# The events of one column: none for a mean, one for each answer for "every answer".
fld_events <- function(text, x) {
  if (is.null(text)) return(list(NULL))
  if (fld_is_every(text)) return(purrr::map(fld_answers(x), function(v) list(op = "==", value = v)))
  list(fld_parse_event(text, x))
}

# The requests of this version, from the fields: one per column, or one per answer of a column
# for "every answer". Empty until they can be made.
fld_requests <- function(state, get = field_value) {
  data <- fld_data(state)
  variables <- fld_columns(get(state, "variable"))
  stat <- get(state, "stat")
  if (is.null(data) || !length(variables) || is.null(stat)) return(list())
  conditions <- as.character(unlist(get(state, "domain")))
  domain <- unname(purrr::map(conditions, fld_parse_condition, data = data))
  by <- fld_columns(get(state, "by"))
  made <- purrr::list_flatten(purrr::map(variables, function(variable) {
    x <- data[[variable]]
    one <- fld_stat_of(stat, x)
    events <- fld_events(if (one == "proportion") get(state, "event"), x)
    purrr::map(events, function(event) {
      label <- paste(c(fld_what(variable, one, event),
                       if (length(domain)) paste0("(", paste(conditions, collapse = "; "), ")"),
                       if (length(by)) paste("by", paste(by, collapse = ", "))), collapse = " ")
      list(id = "", variable = variable, stat = one, event = event, domain = domain, by = by, label = label)
    })
  }))
  purrr::imap(unname(made), function(request, i) {
    request$id <- paste0("r", i)
    request
  })
}

# The first of them; NULL until one can be made.
fld_request <- function(state, get = field_value) {
  requests <- fld_requests(state, get)
  if (length(requests)) requests[[1]]
}

# What is wrong with one request on its column.
fld_one_request_problem <- function(request, data) {
  if (request$stat == "mean") return(fld_mean_problem(data, request$variable))
  if (is.null(request$event)) return("The event does not say which answers count as yes.")
  fld_event_problem(data[[request$variable]], request$event$op, request$event$value)
}

# Whether the requests can be computed: the values may each have passed and still not
# fit, when one was changed after another. get as in fld_decl(); the figures are
# checked as applied.
fld_request_problems <- function(state, get = field_value) {
  data <- fld_data(state)
  variables <- fld_columns(get(state, "variable"))
  stat <- get(state, "stat")
  if (is.null(data) || !length(variables) || is.null(stat)) return(character(0))
  requests <- fld_requests(state, get)
  if (!length(requests)) return("A column has no answers to take shares of.")
  c(unique(unlist(purrr::map(requests, fld_one_request_problem, data = data))),
    fld_size_problem(data, variables, stat, get(state, "event")),
    if (length(get(state, "domain"))) fld_conditions_problem(get(state, "domain"), data),
    fld_by_problem(state, data, requests[[1]]$by, get),
    fld_figure_problems(state))
}

# A group column that the approved design already uses.
fld_by_problem <- function(state, data, by, get = field_value) {
  if (!length(by)) return(character(0))
  tryCatch({
    decl <- fld_decl(state, get, lenient = TRUE)
    purrr::walk(by, function(name) est_by_factor(data, decl, name))
    character(0)
  }, error = function(e) "Groups cannot be made from the cluster, weight or population size column.")
}

# --- the published figures -----------------------------------------------------

fld_figure_text <- function(value, part) trimws(paste(unlist(value[[part]]), collapse = " "))

fld_group_conditions <- function(group) {
  parts <- trimws(strsplit(group, ";", fixed = TRUE)[[1]])
  parts[nzchar(parts)]
}

# Which column a figure is about, and which answer: said when there is more than one.
fld_figure_column_problem <- function(value, state, get = fld_now) {
  data <- fld_data(state)
  variables <- fld_columns(get(state, "variable"))
  stat <- get(state, "stat")
  column <- fld_figure_text(value, "variable")
  if (nzchar(column) && !column %in% variables) return("The figure's column is not one of the columns to estimate.")
  if (!length(variables) || fld_figure_text(value, "withdrawn") == "yes") return(character(0))
  if (!nzchar(column)) {
    if (length(variables) > 1L) return("Say which column the figure is about (the entry 'variable').")
    column <- variables
  }
  x <- data[[column]]
  share <- !is.null(stat) && fld_stat_of(stat, x) == "proportion"
  answer <- fld_figure_text(value, "event")
  if (!nzchar(answer)) {
    return(if (share && fld_is_every(get(state, "event")) && length(fld_answers(x)) > 1L) {
      "Say which answer the figure counts (the entry 'event', such as == 1)."
    } else {
      character(0)
    })
  }
  event <- fld_parse_event(answer, x)
  if (is.null(event)) return("The entry 'event' is an operator and a value, such as == 1.")
  fld_event_problem(x, event$op, event$value)
}

# The approved figures against the columns as they are now.
fld_figure_problems <- function(state) {
  if (fld_figures_choice(state) != "figures") return(character(0))
  values <- purrr::compact(purrr::map(FLD_FIGURE_IDS, function(id) field_value(state, id)))
  as.character(unique(unlist(purrr::map(values, fld_figure_column_problem, state = state, get = field_value))))
}

# TRUE when a figure's own column, or else the only one, is estimated as a mean.
fld_figure_is_mean <- function(value, state) {
  variables <- fld_columns(fld_now(state, "variable"))
  column <- fld_figure_text(value, "variable")
  if (!nzchar(column) && length(variables) == 1L) column <- variables
  stat <- fld_now(state, "stat")
  if (identical(stat, "mean")) return(TRUE)
  !is.null(stat) && column %in% variables && fld_stat_of(stat, fld_data(state)[[column]]) == "mean"
}

fld_check_figure <- function(value, state) {
  if (!all(names(value) %in% FLD_FIGURE_PARTS)) {
    return(paste0("A figure's entries are ", paste(FLD_FIGURE_PARTS, collapse = ", "), "."))
  }
  if (!all(purrr::map_lgl(value, function(x) is.character(unlist(x))))) {
    return("Give every entry as text, the numbers exactly as printed.")
  }
  text <- function(part) fld_figure_text(value, part)
  one_of <- function(part, allowed) {
    if (nzchar(text(part)) && !text(part) %in% allowed) {
      paste0("The entry '", part, "' is one of: ", paste(allowed, collapse = ", "), ".")
    }
  }
  printed <- purrr::keep(c(text("estimate"), text("se")), nzchar)
  group <- text("group")
  c(if (!nzchar(text("estimate"))) "Type the published estimate.",
    if (length(printed) && anyNA(match_parse(printed)$value)) "The published numbers are typed as printed.",
    if (!nzchar(text("unit"))) "Say the unit: percent or value.",
    one_of("unit", MATCH_UNITS),
    if (!nzchar(text("source")) || !nzchar(text("page"))) "Say the source and the page of the figure.",
    one_of("variance_method", MATCH_METHODS),
    one_of("fpc_used", MATCH_FPC),
    if (nzchar(text("weight")) && !text("weight") %in% fld_names(state)) "The weight is not a column of the file.",
    if (identical(text("unit"), "percent") && fld_figure_is_mean(value, state)) {
      "A mean cannot be compared in percent: use the unit value."
    },
    fld_figure_column_problem(value, state),
    one_of("withdrawn", c("yes", "no")),
    if (identical(text("withdrawn"), "yes") && !text("reason") %in% MATCH_REASONS) {
      paste0("A withdrawn figure needs one of these reasons: ", paste(MATCH_REASONS, collapse = "; "), ".")
    },
    if (nzchar(group) && group != "all") fld_conditions_problem(fld_group_conditions(group), fld_data(state)))
}

# Numbers the analyst typed as a standard error.
fld_typed_se <- function(state) {
  words <- tolower(paste(analyst_words(state), collapse = " \n "))
  number <- "[0-9]+(?:[.,][0-9]+)*"
  name <- "(?:standard errors?|std\\.? ?err(?:or)?s?|\\bs\\.?e\\.?(?![[:alnum:]]))"
  found <- function(pattern) regmatches(words, gregexpr(pattern, words, perl = TRUE))[[1]]
  hits <- c(found(paste0(name, "[^0-9\n]{0,20}", number)),
            found(paste0(number, " (?:as |is )?(?:the |its )?", name)))
  unlist(regmatches(hits, gregexpr(number, hits, perl = TRUE)))
}

# A standard error the analyst gave may not be left out: it would not be compared.
fld_se_left_out <- function(value, state) {
  if (nzchar(fld_figure_text(value, "se"))) return(FALSE)
  others <- purrr::compact(purrr::map(FLD_FIGURE_IDS, function(id) fld_now(state, id)))
  part <- function(name) purrr::map_chr(others, fld_figure_text, part = name)
  by_hand <- any(part("estimate") == fld_figure_text(value, "estimate") & nzchar(part("se")))
  spare <- setdiff(fld_typed_se(state), c(part("se"), part("estimate"), fld_figure_text(value, "estimate")))
  by_hand || length(spare) > 0
}

FLD_METHOD_WORDS <- c(taylor = "taylor|linear[iz]", jackknife = "jack[ -]?knife|\\bjk[12n]?\\b",
                      brr = "\\bbrr\\b|balanced repeated", fay = "\\bfay", bootstrap = "bootstrap",
                      other = "(other|another) (variance )?method")
FLD_FPC_WORDS <- "fpc|finite[ -]population|population correction"
FLD_WITHDRAW_WORDS <- paste0("withdraw|\\bdrop|remove|set (it |this |that )?aside|take (it |this )?(out|back)|",
                             "discard|ignore|leave (it |this |that )?out")

fld_said_fpc <- function(state, used) {
  if (used == "yes") return(fld_said(state, FLD_FPC_WORDS))
  denied <- paste0("\\b(no|not|without)\\b[^.;,]{0,25}(", FLD_FPC_WORDS, ")|(", FLD_FPC_WORDS,
                   ")[^.;,]{0,25}\\b(not|no)\\b")
  any(purrr::map_lgl(fld_exchanges(state), function(x) {
    grepl(denied, x$reply, perl = TRUE) ||
      (grepl(FLD_FPC_WORDS, x$question, perl = TRUE) && grepl("^\\s*no\\b", x$reply, perl = TRUE))
  }))
}

# The group: the analyst's own words, or every column and value of its conditions.
fld_said_group <- function(state, group) {
  if (group == "all") {
    return(fld_said(state, paste0("everyone|everybody|overall|whole (sample|population|file)|^\\s*all\\s*[.!]?$|",
                                  "all (persons|people|adults|respondents|cases|schools|of them)")))
  }
  if (verbatim_found(group, state)) return(TRUE)
  data <- fld_data(state)
  words <- tolower(paste(analyst_words(state), collapse = " \n "))
  typed <- fld_typed_numbers(state)
  all(purrr::map_lgl(fld_group_conditions(group), function(text) {
    part <- fld_parse_condition(text, data)
    if (is.null(part)) return(FALSE)
    values <- as.character(part$value)
    grepl(fld_word(part$var), words, perl = TRUE) &&
      all(purrr::map_lgl(values, function(v) v %in% typed || grepl(fld_word(v), words, perl = TRUE)))
  }))
}

# The answer a figure counts: its value is something the analyst typed.
fld_said_answer <- function(state, text) {
  event <- fld_parse_event(text, NULL)
  words <- tolower(paste(analyst_words(state), collapse = " \n "))
  !is.null(event) && all(purrr::map_lgl(as.character(event$value), function(v) {
    grepl(fld_word(v), words, perl = TRUE)
  }))
}

# The chat may not invent a figure or a reason, nor say on its own how a figure
# was computed, for whom, or that it is withdrawn.
fld_chat_figure <- function(value, state) {
  text <- function(part) fld_figure_text(value, part)
  numbers <- purrr::keep(c(text("estimate"), text("se"), text("page")), nzchar)
  words <- purrr::keep(c(text("source"), text("reason")), nzchar)
  if (!all(sub("\\s*%$", "", numbers) %in% fld_typed_numbers(state)) ||
      !all(purrr::map_lgl(words, verbatim_found, state = state))) {
    return(paste("A published figure, its source, its page and a reason for withdrawing it come from the",
                 "analyst: use only what they typed, word for word."))
  }
  method <- text("variance_method")
  fpc <- text("fpc_used")
  unsupported <- c(
    if (!method %in% c("", "not_stated") && !fld_said(state, FLD_METHOD_WORDS[[method]])) "variance_method",
    if (!fpc %in% c("", "not_stated") && !fld_said_fpc(state, fpc)) "fpc_used",
    if (nzchar(text("weight")) && !fld_said(state, fld_word(text("weight")))) "weight",
    if (nzchar(text("group")) && !fld_said_group(state, text("group"))) "group",
    if (nzchar(text("variable")) && !identical(text("variable"), fld_columns(fld_now(state, "variable"))) &&
        !fld_said(state, fld_word(text("variable")))) "variable",
    if (nzchar(text("event")) && !fld_said_answer(state, text("event"))) "event",
    if (text("withdrawn") == "yes" && !fld_said(state, FLD_WITHDRAW_WORDS)) "withdrawn")
  c(if (length(unsupported)) {
      paste0("The analyst has not said this: ", paste(unsupported, collapse = ", "),
             ". Leave the entry out, or ask them and set it only after they answer.")
    },
    if (fld_se_left_out(value, state)) {
      paste("The analyst gave a standard error that this figure lacks. Include it as typed, or ask",
            "which figure it belongs to.")
    })
}

fld_applies_figure <- function(state) {
  identical(as.character(fld_now(state, "figures_choice")), names(FLD_CHOICE)[1])
}

fld_figures_choice <- function(state, get = field_value) {
  unname(FLD_CHOICE[as.character(get(state, "figures_choice") %||% "I did not look")])
}

fld_figure_row <- function(value, id, requests, data) {
  text <- function(part) fld_figure_text(value, part)
  group <- text("group")
  column <- if (text("variable") %in% names(data)) text("variable") else requests[[1]]$variable
  request <- purrr::detect(requests, function(r) identical(r$variable, column))
  if (is.null(request)) {
    request <- requests[[1]]
    request$variable <- column
    request$stat <- fld_column_stat(data[[column]])
    request["event"] <- list(NULL)
  }
  if (nzchar(text("event")) && request$stat == "proportion") {
    request$event <- fld_parse_event(text("event"), data[[column]])
  }
  request$id <- id
  request$by <- character()
  if (nzchar(group)) {
    request$domain <- if (group == "all") list() else {
      unname(purrr::map(fld_group_conditions(group), fld_parse_condition, data = data))
    }
  }
  request$label <- fld_what(request$variable, request$stat, request$event)
  tibble::tibble(
    figure_id = id, request = list(request), published_estimate = text("estimate"),
    published_se = text("se"), unit = text("unit"), source = text("source"), page = text("page"),
    variance_method = if (nzchar(text("variance_method"))) text("variance_method") else "not_stated",
    fpc_used = if (nzchar(text("fpc_used"))) text("fpc_used") else "not_stated",
    weight = text("weight"), withdrawn = text("withdrawn") == "yes", reason = text("reason"))
}

# The figures as match_figures() takes them; NULL when there is none.
fld_figures <- function(state, get = field_value) {
  requests <- fld_requests(state, get)
  if (!length(requests) || fld_figures_choice(state, get) != "figures") return(NULL)
  values <- purrr::compact(purrr::map(purrr::set_names(FLD_FIGURE_IDS), function(id) get(state, id)))
  if (!length(values)) return(NULL)
  purrr::list_rbind(unname(purrr::imap(values, fld_figure_row, requests = requests, data = fld_data(state))))
}

# --- answers that belong to one design ------------------------------------------

FLD_BOUND <- c("all_taken", "count_difference_reason")

# What an answer was said about, on the latest values; NULL when there is nothing
# to compare yet.
fld_bound_to <- function(id, state) {
  if (id == "all_taken") {
    cluster <- fld_columns(fld_now(state, "cluster"))
    return(if (length(cluster)) cluster)
  }
  found <- fld_checks(state)
  differs <- found$card[found$check == "C1" & found$action %in% c("STOP", "CLEARED")]
  if (length(differs)) sort(differs)
}

# TRUE when the population size columns do not match the number of stages.
fld_fpc_outdated <- function(state) {
  fpc <- fld_columns(fld_now(state, "fpc"))
  cluster <- fld_now(state, "cluster")
  length(fpc) > 0 && !is.null(cluster) && length(fpc) != max(1L, length(fld_columns(cluster)))
}

# --- what only the contract test reads -----------------------------------------

fld_fixed <- function(value) {
  force(value)
  function(state) value
}

fld_confirmed <- function(id, state, value) {
  field_set(state, APP_FIELDS, id, value, by = "analyst")
  field_confirm(state, APP_FIELDS, id)
}

# Only an answered column is replaced: an unanswered one is left to whoever is
# filling the stage.
fld_prepare_weight_only <- function(state) {
  answered <- purrr::keep(c("strata", "cluster"), fld_has_columns, state = state)
  purrr::walk(answered, fld_confirmed, state = state, value = FLD_NONE)
}

fld_prepare_figures <- function(state) fld_confirmed("figures_choice", state, names(FLD_CHOICE)[1])

# A second or third figure is added to a first one.
fld_prepare_more_figures <- function(state) {
  fld_prepare_figures(state)
  first <- fld_field(FLD_FIGURE_IDS[1])
  fld_confirmed(first$id, state, first$example(state))
}

fld_prepare_count_reason <- function(state) fld_confirmed("counts", state, list(n_cases = "1"))

# --- the fields ----------------------------------------------------------------

fld_column_choices <- function(state) fld_names(state)

# How a column is listed in a box on the page: its name, then the file's own label for it (often the
# question asked), so that a column named q2 can be found by what it holds. Never a value.
FLD_WORDS_CHARS <- 70L
fld_column_words <- function(data) {
  if (is.null(data)) return(NULL)
  columns <- gate_columns(data)
  label <- trimws(gsub("[[:space:]]+", " ", columns$label))
  cut <- ifelse(nchar(label) > FLD_WORDS_CHARS, paste0(substr(label, 1L, FLD_WORDS_CHARS), "..."), label)
  stats::setNames(ifelse(nzchar(label) & tolower(label) != tolower(columns$name), paste0(columns$name, ": ", cut), columns$name),
                  columns$name)
}
# The same for the file in use, made once for a file and kept in the session's memo: the page asks at
# every drawing, for every box that lists columns.
fld_words_kept <- function(state) {
  data <- fld_data(state)
  memo <- shiny::isolate(state$memo)
  if (!is.environment(memo) || is.null(data)) return(fld_column_words(data))
  if (!identical(memo$words_data, data)) {
    memo$words_data <- data
    memo$words <- fld_column_words(data)
  }
  memo$words
}
# The id of the file in use, kept the same way (data_id_kept()).
fld_data_id <- function(state) data_id_kept(fld_data(state), shiny::isolate(state$memo))
fld_column_or_none <- function(state) c(fld_names(state), FLD_NONE)

# A gated field that needs the data file, the usual kind here.
fld_gated <- function(id, card, stage, label, ask, type, check, ...) {
  c(list(id = id, card = card, label = label, ask = ask, type = type, check = check, gated = TRUE,
         needs = "data", stage = stage), list(...))
}

fld_figure_field <- function(id, number, required) {
  fld_gated(
    id, "figures", "plan", paste("Published figure", number),
    paste("Type a published figure as printed: the estimate, its standard error, the unit, the source",
          "and page, how the variance was computed, and the group it describes."),
    "map", fld_check_figure, required = required, chat_check = fld_chat_figure,
    applies = fld_applies_figure,
    prepare = if (id == FLD_FIGURE_IDS[1]) fld_prepare_figures else fld_prepare_more_figures,
    example = fld_fixed(list(estimate = "644.17", se = "23.542", unit = "value",
                             source = "survey package vignette", page = "2", variance_method = "taylor",
                             fpc_used = "yes", weight = "pw")))
}

APP_FIELDS <- list(
  list(id = "data", card = "data", label = "Data file",
       ask = paste("What do you need? Ask a survey methodology question, or choose a data file in the data box",
                   "(upload one, or use the built-in api example) and say what you want to estimate. If there is a",
                   "technical report, add it in its box too."),
       type = "choice", choices = function(state) names(state$files), check = fld_check_data,
       gated = FALSE, needs = character(0), required = TRUE, own_box = TRUE, stage = "plan"),
  list(id = "report", card = "report", label = "Technical report",
       ask = paste("Is there a technical report? Upload it in the report box on the tool's page, or choose",
                   "there that there is none."),
       type = "choice", choices = function(state) c(names(state$reports), FLD_NO_REPORT),
       check = function(value, state) NULL,
       gated = FALSE, needs = character(0), required = FALSE, own_box = TRUE, stage = "plan"),
  list(id = "description", card = "survey", label = "Survey description",
       ask = "In a sentence or two, what is this survey: who was asked, when, and how were they selected?",
       type = "text", check = fld_check_description,
       gated = FALSE, needs = character(0), required = FALSE, stage = "plan"),

  fld_gated("variable", "request", "plan", "Columns to estimate",
            "What do you want to estimate? Say it in your own words.",
            "columns", fld_check_variable, choices = fld_column_choices, required = TRUE,
            example = fld_fixed("api00")),
  fld_gated("stat", "request", "plan", "Mean or proportion", "Do you want a mean or a proportion?",
            "choice", fld_check_stat, choices = function(state) FLD_STATS, required = TRUE,
            example = fld_fixed("proportion")),
  fld_gated("event", "request", "plan", "Event",
            paste("Which answers count as yes? Write every answer for one share per answer, or an operator",
                  "and a value, such as == 1 or == 0 for a column of 0 and 1."),
            "text", fld_check_event, required = TRUE, verbatim = FALSE, applies = fld_applies_event,
            example = fld_fixed(">= 500")),
  fld_gated("by", "request", "plan", "Group column",
            "Should the estimate be broken down by the categories of a column?",
            "column", fld_check_by, choices = fld_column_or_none, required = FALSE),
  fld_gated("domain", "request", "plan", "Who the estimate is about",
            "Is the estimate about everyone, or only some people, such as those of a certain age?",
            "map", fld_check_domain, required = FALSE,
            example = fld_fixed(list(condition_one = "api99 >= 200"))),

  fld_gated("weight", "design", "plan", "Weight column", "Which column holds the final survey weight?",
            "column", fld_check_weight, choices = fld_column_choices, required = TRUE,
            example = fld_fixed("pw")),
  fld_gated("strata", "design", "plan", "Stratum column",
            "Was the sample drawn separately within groups (strata)? Name the column, or say none.",
            "columns", fld_check_columns("strata"), choices = fld_column_or_none, required = TRUE,
            example = fld_fixed(FLD_NONE)),
  fld_gated("cluster", "design", "plan", "Cluster columns, in stage order",
            "Were whole groups, such as areas or schools, drawn first? Name the columns in order, or say none.",
            "columns", fld_check_columns("cluster"), choices = fld_column_or_none, required = TRUE,
            example = fld_fixed("dnum")),
  fld_gated("nest", "design", "plan", "Cluster codes start again in each stratum",
            "Do the cluster codes start again in each stratum? Say yes or no.",
            "choice", fld_check_nest, choices = function(state) c("no", "yes"), required = TRUE,
            applies = fld_applies_nest, example = fld_fixed("no")),
  fld_gated("fpc", "design", "plan", "Population size columns",
            "Does a column hold the number in the population at each stage? Name them in order, or say none.",
            "columns", fld_check_columns("fpc"), choices = fld_column_or_none, required = TRUE,
            example = fld_fixed("fpc")),
  fld_gated("counts", "design", "plan", "Documented counts",
            paste("What numbers of cases, strata and first-stage clusters do the documents state?",
                  "If they state none, say so (entered as counts = not stated)."),
            "map", fld_check_counts, required = FALSE,
            chat_check = fld_chat_counts, example = fld_fixed(list(counts = FLD_NOT_STATED))),
  fld_gated("sample_type", "design", "plan", "Sample type",
            "Was every stage of the sample drawn at random?",
            "choice", fld_check_sample_type,
            choices = function(state) c("probability", "nonprobability", "not_known"), required = TRUE,
            example = fld_fixed("probability")),
  fld_gated("all_taken", "design", "plan", "Everyone in each selected cluster taken",
            "Was everyone in each selected cluster taken?",
            "choice", fld_check_all_taken, choices = function(state) c("yes", "no", "not_known"),
            required = TRUE, applies = fld_applies_all_taken, chat_check = fld_chat_all_taken,
            example = fld_fixed("yes")),
  fld_gated("weight_only_reason", "design", "plan", "Why only a weight",
            "Only a weight is declared, with no strata and no clusters. In your own words, why go on with it?",
            "text", fld_check_reason, required = TRUE, applies = fld_applies_weight_only,
            prepare = fld_prepare_weight_only,
            example = fld_fixed("The documents describe a simple random sample.")),
  fld_gated("count_difference_reason", "design", "plan", "Why the counts differ",
            "A count differs from the documents. In your own words, why?",
            "text", fld_check_reason, required = TRUE, applies = fld_applies_count_reason,
            prepare = fld_prepare_count_reason,
            example = fld_fixed("Some records were removed before release.")),

  fld_gated("figures_choice", "figures", "plan", "Published figures",
            "Has anyone published figures from this same file? Say you have them, none exists, or you did not look.",
            "choice", function(value, state) NULL, choices = function(state) names(FLD_CHOICE)[c(2, 3, 1)],
            required = FALSE, example = fld_fixed(names(FLD_CHOICE)[2])),
  fld_figure_field(FLD_FIGURE_IDS[1], "one", TRUE),
  fld_figure_field(FLD_FIGURE_IDS[2], "two", FALSE),
  fld_figure_field(FLD_FIGURE_IDS[3], "three", FALSE))

# --- what the chat is given ----------------------------------------------------

# Names, types, counts and each column's own label (the question asked, in an SPSS or Stata file), cut
# at FACTS_LABEL_CHARS: never a value, a category's label or a result.
FACTS_LABEL_CHARS <- 200L
tool_facts <- function(state) {
  data <- fld_data(state)
  if (is.null(data)) {
    return(paste("Files available:", paste(names(state$files), collapse = ", "),
                 "\nNo file is chosen yet."))
  }
  columns <- gate_columns(data)
  found <- if (!is.null(fld_now(state, "weight"))) fld_checks(state)
  paste(c(
    paste("Files available:", paste(names(state$files), collapse = ", ")),
    paste0("The chosen file has ", nrow(data), " rows and these columns; a label is the file's own ",
           "description of a column, often the question asked:"),
    paste0("- ", columns$name, ifelse(nzchar(columns$label), paste0(" (label: ", substr(columns$label, 1L, FACTS_LABEL_CHARS), ")"), ""),
           ": ", columns$type, ", missing ", columns$n_missing,
           ", distinct ", columns$n_distinct),
    if (NROW(found)) c("Checks of the design so far:", paste("-", found$action, found$chat)),
    "Candidate columns for the design, from names, labels and structure:",
    design_find_text(data),
    fld_stat_facts(state)),
    collapse = "\n")
}

# The statistic each chosen column gets by its type.
fld_stat_facts <- function(state) {
  variables <- fld_columns(fld_now(state, "variable"))
  if (!length(variables)) return(NULL)
  data <- fld_data(state)
  c("The suggested statistic for each chosen column:",
    purrr::map_chr(variables, function(name) {
      paste0("- ", name, ": ", if (fld_column_stat(data[[name]]) == "mean") "a mean, a column of numbers"
             else "the share of each answer, its answers are categories")
    }))
}

# --- the chat's summary and the line after Approve -----------------------------

est_summary <- function(state, stage) {
  data <- fld_data(state)
  if (is.null(data)) return(NULL)
  found <- fld_checks(state)
  # The postdoc's notes, only while the design they were given for is the one shown.
  notes <- state$plan_notes
  if (!is.null(notes) && !identical(notes$values, panel_design_values(state, fld_now))) notes <- NULL
  c(data = paste0(field_value(state, "data"), ", ", nrow(data), " rows and ", ncol(data), " columns"),
    domain = fld_population(state, fld_now),
    est_column_lines(state, data),
    paste("Why this design:", as.character(notes$reasons), recycle0 = TRUE),
    if (isTRUE(notes$reviewed)) "The faculty reviewer approved this design.",
    est_count_line(state, data),
    found$chat[found$action %in% c("WARN", "CLEARED", "STOP")],
    est_flags(state, data, found, notes))
}

# One line for each column: its name, its label and what is computed for it.
est_column_lines <- function(state, data) {
  stat <- as.character(fld_now(state, "stat") %||% FLD_STATS[1])
  event <- fld_now(state, "event")
  purrr::map_chr(fld_columns(fld_now(state, "variable")), function(name) {
    x <- data[[name]]
    mean <- fld_stat_of(stat, x) == "mean"
    what <- if (mean) "mean" else if (is.null(event) || fld_is_every(event)) "share of each answer" else {
      paste("share with", paste(unlist(event), collapse = " "))
    }
    why <- if (stat != FLD_STATS[1]) "as asked" else if (mean) "because it holds numbers" else {
      if (inherits(x, "haven_labelled") || is.factor(x)) "because its answers are labelled categories"
      else "because it holds categories"
    }
    label <- find_label(x)
    paste0(name, if (nzchar(label)) paste0(" (", substr(label, 1L, FACTS_LABEL_CHARS), ")"), ": ", what, ", ", why)
  })
}

# Counted from the file for the design shown. Never written as documented counts.
est_count_line <- function(state, data) {
  if (is.null(fld_now(state, "weight"))) return(NULL)
  counts <- tryCatch(design_counts(data, fld_decl(state, fld_now, lenient = TRUE)), error = function(e) NULL)
  if (is.null(counts) || is.na(counts$df)) return(NULL)
  paste0("Counted in the file, not documented: ", counts$n_cases, " cases, ", counts$n_strata, " strata, ",
         counts$n_clusters, " first-stage units, ", counts$df, " degrees of freedom")
}

# What is worth a second look: only a conflict or something absent.
# A pooled file whose weight averages the same in every country, and an estimate that is not broken
# down by country: the figure for all of them counts each country by its number of cases, not by its
# population. Said before Approve, because the result itself cannot show it.
est_flag_pooled <- function(state, data) {
  weight <- fld_columns(fld_now(state, "weight"))
  strata <- fld_columns(fld_now(state, "strata"))
  by <- fld_columns(fld_now(state, "by"))
  pooled <- tryCatch(find_pooled(data, intersect(strata, names(data))), error = function(e) NULL)
  if (is.null(pooled) || pooled %in% by) return(NULL)
  balanced <- tryCatch(find_balanced(data, intersect(weight, names(data)), pooled), error = function(e) character())
  if (length(balanced)) {
    paste0(balanced[1], " averages the same in every country (", pooled, "): a figure for all countries together counts each by its ",
           "number of cases, not by its population. Break it down by ", pooled, " for one figure per country")
  }
}

# The cases "Who the estimate is about" keeps; every case when it is empty or cannot be read yet.
est_flag_inside <- function(state, data) {
  conditions <- purrr::compact(purrr::map(as.character(unlist(fld_now(state, "domain"))), fld_parse_condition, data = data))
  inside <- tryCatch(est_domain(data, unname(conditions)), error = function(e) NULL)
  if (is.logical(inside) && length(inside) == nrow(data)) inside & !is.na(inside) else rep(TRUE, nrow(data))
}

est_flags <- function(state, data, found, notes) {
  variables <- fld_columns(fld_now(state, "variable"))
  stat <- as.character(fld_now(state, "stat") %||% FLD_STATS[1])
  inside <- est_flag_inside(state, data)
  columns <- purrr::map(variables, function(name) {
    x <- data[[name]]
    if (fld_stat_of(stat, x) != "mean") return(NULL)
    if (inherits(x, "haven_labelled") || is.factor(x)) {
      stray <- est_stray_codes(x[inside])
      if (length(stray)) {
        return(paste0("Check ", name, ": its mean would count ", est_stray_text(x[inside], stray), " as a number. Under \"",
                      "Who the estimate is about\", keep only the answers on the scale"))
      }
      return(if (stat != FLD_STATS[1]) paste0("Check ", name, ": a mean of a labelled category"))
    }
    if (length(unique(x[!is.na(x)])) <= FLD_MAX_EVERY) {
      paste0("Check ", name, ": a number with few values and no labels; ask for shares if they are codes")
    }
  })
  c(if (is.null(fld_chunks(state)) && !is.null(fld_now(state, "weight"))) {
      "No technical report: the design is assumed from the file's columns"
    },
    report_against_file(data, fld_chunks(state), field_value(state, "data")),
    est_flag_pooled(state, data),
    if ("W6" %in% found$check) "Every case weighs the same: check that this is the final weight",
    if (length(notes$conflict)) {
      paste0("More than one column could hold the strata (", paste(notes$conflict, collapse = ", "), ")")
    },
    unlist(columns))
}

# The shared chat's own-turn hook (mod_chat_server(own =)): the tool's server puts its turn
# in state$plan_turn. NULL (the interviewer answers) when there is none yet.
est_own <- function(msg, state, who) {
  turn <- shiny::isolate(state$plan_turn)
  if (is.function(turn)) turn(msg, who)
}

# After a box on the page is filled, R asks the next question only while nothing is chosen to
# estimate: after that the design is found, not asked for.
est_box_asks <- function(state) is.null(fld_now(state, "variable"))

est_approved <- function(stage, state) {
  paste("Approved. The estimates are being computed: see the tool's page, where a result says whether it was reviewed",
        "(with no key there is no review and no report). A published figure from this same file can be",
        "given at any time.")
}

# fields_chart.R: chaRt's fields, its Start here text, the facts the interviewer is given and the hook of chaRt's own
#   turn in the shared chat (T5). The rule: what changes a number is gated. The file as read, the values that mean
#   missing and the text columns read as numbers change the data every chart, table and fact is drawn from; what one
#   row is goes into every prompt and every headline. The dictionary editor, the labels, the palette, the Style dialog,
#   the summary table and section cards and the export stay tool controls, logged when used (chart_control_log()).
#   Function definitions and constants only.

# The tool's folder name: www/chart.css and the class of its own tab.
APP_TOOL <- "chart"

# The tool's own tab, the middle page.
APP_TAB <- "Charts"

# Start here, the tool's two cards: at most 70 words, then three sentences.
START_WHAT <- paste(
  "chaRt reads a data file you bring, builds its data dictionary with you, and draws publishable charts that follow",
  "written visualization rules. Ask for a chart in the chat and change it in words; R computes every number, and each",
  "chart gets a headline and a short summary checked against those numbers. Charts collect on a canvas you export as a",
  "dashboard. Every chart describes the file, not a population.")
START_STEPS_TEXT <- c(
  "Choose a data file on the Charts tab, answer the chat about it, and press Approve under R's summary in the chat.",
  "Ask the chat for a chart, or press Suggest charts, and change a selected chart in words.",
  "Write headlines, then export the canvas as a dashboard with its data dictionary and code.")

# The cards that hold the fields, in order: id = title.
APP_CARDS <- c(file = "The file as read", dictionary = "What one row is")

# The answers that mean "none" for the two fields that take one.
CHART_KEEP_VALUES <- "keep as values"
CHART_NOT_KNOWN <- "not known"

# The values a missing_codes value names, one to a line (as the card's box writes them) or as a vector; none for
#   CHART_KEEP_VALUES.
missing_of <- function(value) {
  v = trimws(unlist(strsplit(as.character(unlist(value)), "\n", fixed = TRUE)))
  v = unique(v[nzchar(v)])
  if (identical(tolower(v), CHART_KEEP_VALUES)) character(0) else v
}

# The values entered as missing that are applied: the only ones the file is read with.
applied_missing <- function(state) missing_of(field_value(state, "missing_codes"))

# The text columns of a sheet read as numbers that are applied.
applied_numbers <- function(state) as.character(unlist(field_value(state, "as_numbers")))

# What R itself has offered in this session: the cells that may mean missing (missing), the text columns of a sheet
#   that hold numbers (numbers) and the model's guess at what one row is (row). The chat may propose only these, or what
#   the analyst typed.
chart_offers <- function(state) state$offers %||% list()
chart_offer <- function(state, part, value) {
  o = shiny::isolate(state$offers) %||% list()
  o[[part]] = value
  state$offers <- o
}

# The parts of a value the chat set that neither R offered nor the analyst typed.
chart_unoffered <- function(values, offered, state)
  purrr::discard(values, function(v) v %in% offered || verbatim_found(v, state))

# The file field's value: the upload's name and, when R has it, the start of its MD5, so that another file of the same name is
#   another value. Fields that need the file (missing_codes, as_numbers, row_unit) go stale when it changes (T5 answers, ruling 3).
chart_upload_value <- function(u) if (!is.null(u)) paste0(u$name, if (is.character(u$md5) && length(u$md5) == 1L) paste0(" (", substr(u$md5, 1, 8), ")"))

APP_FIELDS <- list(
  list(id = "file", card = "file", label = "Data file",
       ask = "Which data file shall we chart? Choose it on the Charts tab: the chat cannot read a file for you.",
       type = "text", verbatim = FALSE, choices = NULL,
       check = function(value, state) {
         u = state$upload
         if (is.null(u) || !identical(as.character(value), chart_upload_value(u))) "That is not the file chosen on the Charts tab."
       },
       chat_check = function(value, state) "Only the analyst chooses the file, on the Charts tab.",
       # For the contract test only: a file to stand for an upload (the app never calls prepare).
       prepare = function(state) if (is.null(shiny::isolate(state$upload)))
         state$upload <- list(name = "orders.csv", path = file.path("tests", "data", "orders.csv")),
       example = function(state) chart_upload_value(shiny::isolate(state$upload)),
       # The analyst's own material (T8): the file chooser stays on the Charts tab, never behind Fill in by hand.
       gated = TRUE, needs = character(0), required = TRUE, own_box = TRUE),
  list(id = "missing_codes", card = "file", label = "Values that mean missing",
       ask = paste("Does any value in the file stand for a missing answer, such as -99 or two dots? Say which,",
                   "or say keep as values."),
       type = "text", verbatim = FALSE, choices = NULL, unknown = CHART_KEEP_VALUES,
       check = function(value, state) {
         v = missing_of(value)
         if (any(nchar(v) > 40)) "A value that means missing is at most 40 characters: one cell's whole text."
       },
       chat_check = function(value, state) {
         bad = chart_unoffered(missing_of(value), chart_offers(state)$missing, state)
         if (length(bad)) paste0("R did not flag ", paste0("'", bad, "'", collapse = ", "), " and the analyst did not type it.")
       },
       # needs the file: values confirmed for one file are out of date, and not applied, once another is read (ruling 3)
       gated = TRUE, needs = "file", required = FALSE),
  list(id = "as_numbers", card = "file", label = "Text columns read as numbers",
       ask = "These columns of the sheet hold numbers stored as text. Shall any of them be read as numbers?",
       type = "columns", choices = function(state) union(chart_offers(state)$numbers, applied_numbers(state)),
       check = function(value, state) NULL,
       applies = function(state) !is.null(state$excel),
       # For the contract test only: a sheet with one text column of numbers, as R would offer it (the app never calls prepare).
       prepare = function(state) if (is.null(shiny::isolate(state$excel))) {
         state$excel <- list(opts = list())
         chart_offer(state, "numbers", "amount")
       },
       example = function(state) "amount",
       gated = TRUE, needs = "file", required = FALSE),
  list(id = "row_unit", card = "dictionary", label = "What one row is",
       ask = "What does one row of the file stand for: one order, one person, one country in one year? Say not known if you do not know.",
       type = "text", verbatim = FALSE, choices = NULL, unknown = CHART_NOT_KNOWN,
       check = function(value, state) if (nchar(paste(value, collapse = " ")) > 200) "Say what one row is in at most 200 characters.",
       chat_check = function(value, state) {
         v = trimws(paste(value, collapse = " "))
         if (length(chart_unoffered(v, chart_offers(state)$row, state)))
           "That is neither the guess R offered nor words the analyst typed."
       },
       gated = TRUE, needs = "file", required = TRUE))

# ---- what the interviewer is given --------------------------------------------------------

# The DATA block of the chart call (data_block(), R/reflexes.R: column names, labels, types, roles, the share missing and
#   the detail of the columns in play, never a row), then what R has offered. Before a file is read, one sentence.
tool_facts <- function(state) {
  cb = state$codebook
  if (is.null(cb) || is.null(state$data)) return("No data file has been read yet. The analyst chooses one on the Charts tab.")
  in_play = purrr::map_chr(purrr::keep(cb$columns, function(e) !identical(e$role, "ignore")), "name")
  o = chart_offers(state)
  paste(c(data_block(cb, utils::head(in_play, CODEBOOK_MAX_DETAIL)),
          if (length(o$missing)) paste0("R flagged these cells as values that may mean missing: ", paste0("'", o$missing, "'", collapse = ", "), "."),
          if (length(o$numbers)) paste0("R found these text columns of the sheet holding numbers: ", paste(o$numbers, collapse = ", "), "."),
          if (is_text1(o$row)) paste0("The model's guess at what one row is, which R offers: ", o$row, "."),
          "chaRt applies no weight and no survey design: every chart and number describes the rows of the file."),
        collapse = "\n")
}

# ---- chaRt's own turn ------------------------------------------------------------------------

# The shared chat's own-turn hook (mod_chat_server(own =)): the Charts tab's server puts its turn in state$chart_turn.
#   NULL (the interviewer answers) when there is none yet.
chart_own <- function(message, state, who) {
  f = shiny::isolate(state$chart_turn)
  if (is.function(f)) f(message, who)
}

# What a number in the interviewer's reply may be (mod_chat_server(evidence =), T7; Kevin's ruling "Yours, not R's facts"): a
#   field's value in use, a value proposed and waiting for Confirm, and what the analyst typed in the chat (analyst_words(), as the
#   verbatim check reads it). Not FACTS, the prompt or the file: "order_id has 3000 distinct values" is refused. chaRt's own turn
#   keeps its own checks.
chart_chat_evidence <- function(state)
  c(as.character(unlist(purrr::map(APP_FIELDS, function(f) {
    s = field_slot(state, f$id)
    list(field_value(state, f$id), if (identical(s$status, "proposed")) s$value)
  }))), analyst_words(state))

# ---- the interview (T8) ------------------------------------------------------------------------
# The four fields are one stage. The chat interviews, R shows them in one summary in the chat, and the analyst's Approve under
#   it is the Confirm: it confirms every proposal shown. What one row is reaches the data dictionary only while that approval
#   holds (mod_data_server()), so the dictionary is ready, and the charts open, on Approve; any applied change ends it.

# Whether the analyst's Approve holds: the values in use are the ones approved (approval_holds(), R/fields.R).
chart_approved <- function(state) approval_holds(state, APP_FIELDS, "all")

# After a start over (fields_restart(), R/fields.R) the file field is empty while the file read before is still on the page: the
#   data, its dictionary and the charts drawn from them are set aside, kept as they were (stale) until the file is chosen again.
chart_set_aside <- function(state) !is.null(state$upload) && is.null(field_value(state, "file"))

# How many cells of the data as read hold exactly one of the values: what treating them as missing would read differently.
chart_cells_of <- function(data, values)
  if (is.null(data) || !length(values)) 0L else
    sum(purrr::map_int(as.list(data), function(x) sum(trimws(as.character(x)) %in% values, na.rm = TRUE)))

# What R adds to its summary (mod_chat_server(summary_extra =)): the file as R read it in place of its name and digest; for
#   values that mean missing waiting for Approve, how many cells R would read as missing that it reads as values now; the
#   values R flagged and the text columns of numbers R found that are not chosen. Words only, from the data as read.
chart_summary <- function(state, stage) {
  cb = state$codebook
  d = state$data
  file = if (!is.null(field_value(state, "file")) && !is.null(cb) && !is.null(d))
    c(file = paste0(cb$file, if (is_text1(cb$sheet)) paste0(", sheet ", cb$sheet), ": R read ", format_num(nrow(d)), " rows and ",
                    format_num(ncol(d)), " columns"))
  s = field_slot(state, "missing_codes")
  waiting = if (identical(s$status, "proposed")) setdiff(missing_of(s$value), applied_missing(state)) else character(0)
  n = chart_cells_of(d, waiting)
  flagged = setdiff(chart_offers(state)$missing, missing_of(s$value))
  nums = if (field_applies(field_by_id(APP_FIELDS, "as_numbers"), state))
    setdiff(chart_offers(state)$numbers, as.character(unlist(field_slot(state, "as_numbers")$value)))
  c(file,
    if (length(waiting)) paste0("with ", paste0("'", waiting, "'", collapse = ", "), " as missing, R would read ", format_num(n),
                                if (n == 1L) " cell" else " cells", " as missing that it reads as values now"),
    if (length(flagged)) paste0("these values may mean missing and are read as values: ", paste0("'", flagged, "'", collapse = ", "),
                                ". To treat one as missing, press Change something"),
    if (length(nums)) paste0("these text columns of the sheet hold numbers and are read as text: ", paste(nums, collapse = ", ")))
}

# R's line after the analyst's Approve (mod_chat_server(approved =)).
CHART_APPROVED <- "Approved. What one row is is in the data dictionary, and the charts are open on the Charts tab: ask for a chart, or press Suggest charts."
chart_approved_line <- function(stage, state) CHART_APPROVED

# ---- the tool controls' log ----------------------------------------------------------------

# A button or dialog of the tool used: when, what, and a detail. The report prints it beside the decision log.
chart_control_log <- function(state, what, detail = "")
  state$controls <- c(shiny::isolate(state$controls),
                      list(list(time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), what = what, detail = paste(detail, collapse = " "))))

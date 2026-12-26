# fields_template.R: the template's own fields, its Start here text and its
#   made-up example file. A tool owns this file (as R/fields_<tool>.R): replace
#   it. Function definitions and constants only.
#   The template is a small runnable tool so the whole loop can be seen: a data
#   file and a survey context (not gated), a weight column (gated, with a check
#   that can fail), and one result R computes from the applied fields once the
#   analyst has pressed Approve under R's summary (the interview, phase T8). The
#   data file is the analyst's own choice, in a box on the tab (own_box).

# The tool's folder name: www/<tool>.css and the class of its own tab.
APP_TOOL <- "template"

# The tool's own tab, the middle page.
APP_TAB <- "Weighted count"

# Start here, the tool's two cards: at most 70 words, then three sentences.
START_WHAT <- paste(
  "A small working example of a DrSvyR tool. The chat asks which data file to use, what the survey is",
  "and which column is the survey weight; the tool checks each answer and shows them for your Approve",
  "before it computes the weighted count. Replace this text, the fields and the result with the tool's own.")
START_STEPS_TEXT <- c(
  "Paste a key above, or choose Fill in by hand on the Weighted count tab.",
  "Answer the chat's questions, then press Approve under the summary in the chat.",
  "Read the weighted count and download the report.")

# The cards of the tool's own tab, in order: id = title.
APP_CARDS <- c(data = "The data", context = "The survey", weight = "The weight", result = "The weighted count")

# A made-up file, so the template runs with nothing uploaded and no survey data
#   is ever sent. Deterministic: the same rows every time.
example_data <- function(n = 120L) {
  i = seq_len(n)
  data.frame(id = i,
             region = c("North", "South", "East", "West")[(i %% 4L) + 1L],
             age_group = c("18-34", "35-54", "55+")[(i %% 3L) + 1L],
             wt = 0.5 + ((i * 37L) %% 25L) / 10,
             wt_raw = ((i * 53L) %% 7L) - 1,
             stringsAsFactors = FALSE)
}

# The data the fields point at: the file chosen in "data", or NULL.
chosen_data <- function(state) {
  f = field_value(state, "data")
  if (is.null(f)) NULL else state$files[[f]]
}

# R's own checks on a column as a weight: the evidence beside the proposal and
#   the reasons a value is refused.
weight_checks <- function(x) {
  num = is.numeric(x)
  list(numeric = num, missing = sum(is.na(x)),
       not_positive = if (num) sum(x <= 0, na.rm = TRUE) else NA_integer_)
}

APP_FIELDS <- list(
  list(id = "data", card = "data", label = "Data file",
       ask = "Which file should we work with? Choose it in the data box on the Weighted count tab: upload a CSV there, or use the made-up example file.",
       type = "choice", choices = function(state) names(state$files),
       check = function(value, state) {
         d = state$files[[value]]
         if (is.null(d) || !nrow(d) || !ncol(d)) "The file has no rows or no columns."
       },
       gated = FALSE, needs = character(0), required = TRUE, own_box = TRUE),
  list(id = "context", card = "context", label = "Survey context",
       ask = "In a sentence or two, what is this survey: who was asked, when, and how were they selected?",
       type = "text", choices = NULL,
       check = function(value, state) {
         if (nchar(value) > 600) "Keep the context under 600 characters."
         else if (start_words(value) < 3) "Say a little more: at least a few words."
       },
       gated = FALSE, needs = character(0), required = TRUE,
       unknown = NULL),
  list(id = "weight", card = "weight", label = "Weight column",
       ask = "Which column holds the survey weight?",
       type = "column", choices = function(state) names(chosen_data(state)),
       check = function(value, state) {
         ck = weight_checks(chosen_data(state)[[value]])
         c(if (!ck$numeric) paste0("'", value, "' is not numeric, so it cannot be a weight."),
           if (isTRUE(ck$missing > 0)) paste0("'", value, "' has ", ck$missing, " missing values."),
           if (isTRUE(ck$not_positive > 0)) paste0("'", value, "' has ", ck$not_positive, " values that are zero or negative."))
       },
       gated = TRUE, needs = "data", required = TRUE))

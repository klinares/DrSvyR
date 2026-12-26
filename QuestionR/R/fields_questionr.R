# fields_questionr.R: QuestionR's fields, its Start here text, and the form the prompts are built
#   from. The fields are the analyst's inputs of the two task pages before T3, one each, plus two:
#   job (which page it was) and message (the box "The full request", a field the tool writes from the
#   brief and the analyst confirms with Approve, under R's summary in the chat: phase T8). The questionnaire is the
#   analyst's own material, pasted in its box on the Questions tab (own_box). Every check calls a
#   part of clean_form() (R/reflexes.R), so a field and the whole form cannot disagree. One stage.
#   Function definitions and constants only.

# The tool's folder name: www/questionr.css and the class of its own tab.
APP_TOOL <- "questionr"

# The tool's own tab, the middle page.
APP_TAB <- "Questions"

# Start here, the tool's two cards: at most 70 words, then three sentences.
START_WHAT <- paste(
  "QuestionR reads survey questions against written rules of questionnaire design called AI reflexes.",
  "Evaluate: it says which of your questions are likely to give wrong answers, why, and how to reword",
  "them. Write: it drafts new questions from a short brief. Each time one AI assistant does the work and a",
  "second one checks it. You decide what to keep. It is not a pretest.")
START_STEPS_TEXT <- c(
  "Paste a key above for the chat, or choose Fill in by hand on the Questions tab.",
  "Answer the chat's questions, then press Approve under the summary.",
  "Press Run, read the result, edit it, and copy it into Word.")

# The two jobs, as the cards and the interview name them.
JOBS <- c(evaluate = "Evaluate questions", write = "Write questions")

# The cards of the tab, in order: id = title.
APP_CARDS <- c(job = "What you want to do", brief = "The brief", questionnaire = "The questionnaire",
               message = "The full request")

# ---- when a field applies ----------------------------------------------------------

job_is <- function(job) function(state) identical(field_value(state, "job"), job)
is_behavioral <- function(state) job_is("write")(state) && identical(field_value(state, "kind"), "behavioral")

# ---- the checks --------------------------------------------------------------------------

# A part of clean_form() as a field's check: its words when it stops, none when it does not.
check_by <- function(part) function(value, state) tryCatch({ part(value); character(0) }, error = conditionMessage)
no_check <- function(value, state) character(0)

check_questionnaire <- function(value, state)
  tryCatch({ review_plan(form_questionnaire(value)); character(0) }, error = conditionMessage)

# The full request: not empty, and the brief it goes with is whole (the one check of the
#   whole form, clean_form(), run on the fields as applied).
check_message <- function(value, state) {
  if (!nzchar(trimws(paste(value, collapse = " ")))) return("The text is empty: there is nothing to send.")
  tryCatch({ fields_form(state); character(0) }, error = function(e) paste("The brief is not whole yet:", conditionMessage(e)))
}

# What the chat may not set (rulings on the chat, 2): the questionnaire is pasted on its card, and
#   the full request is assembled by R and edited only by the analyst.
QUESTIONNAIRE_CHAT <- "The questionnaire is pasted on its card by the analyst; the chat does not set it. Point to the card."
MESSAGE_CHAT <- "The tool writes the full request, and only the analyst may edit it, on its card. Point to the card."

# What R's summary says in place of the full request's text (the field's composed), and whether
#   the analyst has edited it from what the tool writes from the brief.
MESSAGE_ON_TAB <- "The full request is on the Questions tab, under Fill in by hand."
MESSAGE_EDITED <- "It includes your edits."
message_composed <- function(state) {
  sent = field_slot(state, "message")$value
  built = tryCatch(assemble_message(fields_form(state)), error = function(e) NULL)
  flat = function(x) trimws(gsub("\r\n?", "\n", x))
  edited = !is.null(built) && !is.null(sent) && !identical(flat(sent), flat(built))
  paste(c(MESSAGE_ON_TAB, if (edited) MESSAGE_EDITED), collapse = " ")
}

# For the contract test only (the app never calls it): applies passing values to the fields of the
#   job that the message's check needs, so its gate can be driven.
prepare_message <- function(state) {
  fill = list(questionnaire = "Q1. Are you well?\nYes / No", kind = "attitudinal", construct = "A test construct",
              n_items = 3, population = "Adults", country = NOT_KNOWN, modes = "web")
  purrr::iwalk(fill, function(v, id) if (is.null(field_value(state, id)) && field_applies(field_by_id(APP_FIELDS, id), state))
    field_set(state, APP_FIELDS, id, v, by = "analyst"))
}

# ---- the fields ----------------------------------------------------------------------------

# What the three fields the interview always asks for hold when the analyst cannot say. The prompts
#   take them as nothing (form_value()).
NOT_KNOWN <- "not known"
NOT_DECIDED <- "not decided"

# Who will answer: with the country, unless the country is already given.
ASK_POPULATION_COUNTRY <- "Who will answer these, and in which country?"
ask_population <- function(state) {
  country = field_value(state, "country")
  if (is.null(country) || identical(country, NOT_KNOWN)) ASK_POPULATION_COUNTRY else "Who will answer these?"
}

# The most items in one run, in words for the interview's question (MAX_ITEMS_PER_RUN in
#   R/reflexes.R): no digits in what the chat is told.
MAX_ITEMS_PER_RUN_WORDS <- "ten"

APP_FIELDS <- list(
  list(id = "job", card = "job", label = "What you want to do",
       ask = "Do you want to evaluate questions you already have, or write new ones?",
       type = "choice", choices = function(state) names(JOBS), check = no_check,
       gated = FALSE, needs = character(0), required = TRUE),
  list(id = "research_question", card = "brief", label = "Research question",
       ask = "What is the research question these questions serve, in your own words?",
       type = "text", check = check_by(form_research_question),
       gated = FALSE, needs = character(0), required = TRUE),
  list(id = "kinds", card = "brief", label = "Kinds of question in the questionnaire",
       ask = "Which kinds of question does the questionnaire hold: attitudinal, behavioral, sensitive? None chosen means all three.",
       type = "columns", choices = function(state) KINDS,
       check = check_by(function(v) form_choice(v, KINDS, "kind of question")),
       gated = FALSE, needs = character(0), required = FALSE, applies = job_is("evaluate")),
  list(id = "questionnaire", card = "questionnaire", label = "Questions with their response options",
       ask = "Please paste the questions, with their response options, on the questionnaire card.",
       type = "text", check = check_questionnaire, chat_check = function(value, state) QUESTIONNAIRE_CHAT,
       gated = FALSE, needs = character(0), required = TRUE, applies = job_is("evaluate"), own_box = TRUE),
  list(id = "kind", card = "brief", label = "Kind of item",
       ask = "Should the items ask what people think (attitudinal), what they do (behavioral), or something sensitive?",
       type = "choice", choices = function(state) DRAFT_TASKS, check = no_check,
       gated = FALSE, needs = character(0), required = TRUE, applies = job_is("write")),
  list(id = "construct", card = "brief", label = "Construct",
       ask = "What exactly should the items measure, in your own words? Name its parts if it has several.",
       type = "text", check = no_check,
       gated = FALSE, needs = character(0), required = TRUE, applies = job_is("write")),
  list(id = "n_items", card = "brief", label = "Number of items",
       ask = paste("How many items would you like, at most", MAX_ITEMS_PER_RUN_WORDS, "in one run?"),
       type = "number", check = check_by(form_n_items),
       gated = FALSE, needs = character(0), required = TRUE, applies = job_is("write")),
  list(id = "population", card = "brief", label = "Target population",
       ask = ask_population, ask_plain = ASK_POPULATION_COUNTRY, type = "text", check = no_check,
       gated = FALSE, needs = character(0), required = TRUE, unknown = NOT_KNOWN),
  list(id = "country", card = "brief", label = "Country",
       ask = "Which country is the survey in?", type = "text", check = no_check,
       gated = FALSE, needs = character(0), required = TRUE, unknown = NOT_KNOWN),
  list(id = "modes", card = "brief", label = "Survey mode",
       ask = "How will people take it: web, mobile web, telephone, face-to-face or paper?",
       type = "columns", choices = function(state) c(names(MODE_LABELS), NOT_DECIDED),
       check = check_by(function(v) form_choice(v, c(names(MODE_LABELS), NOT_DECIDED), "survey mode")),
       gated = FALSE, needs = character(0), required = TRUE, unknown = NOT_DECIDED),
  list(id = "reference_period", card = "brief", label = "Reference period",
       ask = "What reference period should the items use, for example the past week?",
       type = "text", check = no_check,
       gated = FALSE, needs = character(0), required = FALSE, applies = is_behavioral),
  list(id = "message", card = "message", label = "The full request",
       ask = "That is all I need. Check the summary and press Approve.",
       type = "text", composed = message_composed, check = check_message, chat_check = function(value, state) MESSAGE_CHAT, verbatim = FALSE,
       gated = TRUE, holds = FALSE, needs = c("job", "research_question"), required = TRUE, prepare = prepare_message))

# ---- the form the prompts are built from -------------------------------------------------------

# The form of a job, from applied fields only (field_value()), cleaned by clean_form(): the same
#   form the two task pages built before T3 from what was typed. Stops, saying why, when it cannot
#   be built.
fields_form <- function(state, job = field_value(state, "job")) {
  if (is.null(job)) stop("Choose first whether to evaluate questions or write them.", call. = FALSE)
  task = if (identical(job, "evaluate")) "evaluate" else field_value(state, "kind")
  if (is.null(task)) stop("Choose the kind of item.", call. = FALSE)
  clean_form(c(list(task = task), purrr::map(purrr::set_names(TASKS[[task]]$fields), function(k) form_value(state, k))))
}

# A field's applied value as the prompts take it: its not-known value is nothing.
form_value <- function(state, id) {
  v = field_value(state, id)
  unknown = field_by_id(APP_FIELDS, id)$unknown
  if (is.null(unknown) || is.null(v)) return(v)
  v = v[!v %in% unknown]
  if (length(v)) v
}

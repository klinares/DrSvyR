# fields_survai.R: what the interview fills in SurvAI_Expert, and what the chat is told. One gated
#   field, the question, in the analyst's own words, and one stage: the analyst's Approve under R's
#   summary is asking it (R/tool_survai.R runs the pipeline on Approve). The survey and the data
#   columns are the analyst's words, optional and not gated. Function definitions and constants only.

APP_TOOL <- "survai"
APP_TAB <- "Ask"

# ---- Start here -------------------------------------------------------------------------------
START_WHAT_WORK <- paste(
  "SurvAI Expert answers survey methodology questions from a library of course materials: sampling,",
  "weighting, variance estimation, nonresponse, questionnaire design and survey analysis in R. Each answer",
  "is written from the passages the search finds, with the library's formulas and R code, and R checks",
  "every citation, formula and function before you see it. It also advises on a situation you describe.")
START_WHAT_PUBLIC <- paste(
  "Kevin's AI assistant for survey methodology: sampling, weighting, variance estimation, nonresponse,",
  "questionnaire design and survey analysis in R. It answers in Kevin's voice from his graduate coursework,",
  "but it is an AI model, not Kevin, and it can be wrong: check anything that matters.")
START_STEPS_WORK <- c(
  "Tell the chat your question, or the situation you want advice on, and describe your survey and your data's columns if you wish.",
  "Press Approve under the summary the chat shows to ask it: the tool plans a search, searches the library and writes the answer.",
  "Ask a follow-up by telling the chat and approving it again, or press New topic to start afresh.")
START_STEPS_PUBLIC <- c(
  "Tell the chat your question, which it keeps in your own words.",
  "Press Approve under the summary the chat shows to ask it: the answer is written from the library, and you need no key.",
  "Questions are limited per visit and per day to keep the cost modest, so press New topic when you change subject.")

# ---- the fields -----------------------------------------------------------------------------------
# My survey on the Ask page: the survey in the person's words (SURVEY_KEYS), then the columns of their
#   data file, for the R code. Moved unchanged from R/pipeline.R, which reads them in its requests.
DATA_FIELDS <- c(population = "Who the survey is about", selection = "How people were chosen",
                 collection = "How they answered", counts = "How many were selected and how many answered",
                 estimates = "What must be estimated, and for which groups", limits = "Limits (budget, time, what cannot change)",
                 design = "About the design",
                 weight = "Weight variable", strata = "Strata variable", cluster = "Cluster (PSU) variable",
                 fpc = "Population size (finite population correction) variable", replicates = "Replicate weight variables",
                 outcomes = "Outcome variables")
SURVEY_KEYS <- c("population", "selection", "collection", "counts", "estimates", "limits", "design")

QUESTION_MAX_CHARS <- 6000L
SURVEY_FIELD_MAX_CHARS <- 1000L

# What the interview asks for each of the survey's and the data's fields (labels: DATA_FIELDS, above).
SURVEY_ASK <- c(
  population = "Who is the survey about?",
  selection = "How were people chosen for it?",
  collection = "How did they answer: web, phone, in person, on paper?",
  counts = "How many were selected, and how many answered?",
  estimates = "What must be estimated, and for which groups?",
  limits = "What are the limits: budget, time, what cannot change?",
  design = "Is there anything else about the design, such as stages or strata?",
  weight = "What is the weight column called in your data file?",
  strata = "What is the strata column called?",
  cluster = "What is the cluster (PSU) column called?",
  fpc = "What is the population size (finite population correction) column called?",
  replicates = "What are the replicate weight columns called?",
  outcomes = "Which outcome columns do you want to estimate?")
DATA_KEYS <- c("weight", "strata", "cluster", "fpc", "replicates", "outcomes")

text_limit <- function(n) function(value, state) {
  v = trimws(paste(unlist(value), collapse = " "))
  if (nchar(v) > n) sprintf("Keep it under %d characters.", n) else character(0)
}

survey_field <- function(id) list(
  id = id, card = if (id %in% DATA_KEYS) "data" else "survey", label = DATA_FIELDS[[id]], ask = SURVEY_ASK[[id]],
  type = "text", check = text_limit(SURVEY_FIELD_MAX_CHARS), gated = FALSE, needs = NULL, required = FALSE,
  unknown = "not known")

APP_FIELDS <- c(
  list(list(
    id = "question", card = "question", label = "Your question",
    ask = "What would you like to ask about survey methodology? Type the question, or describe the situation you want advice on.",
    type = "text", check = text_limit(QUESTION_MAX_CHARS), gated = TRUE, needs = NULL, required = TRUE)),
  purrr::map(c(SURVEY_KEYS, DATA_KEYS), survey_field))

# The survey and the data as the pipeline takes them (my_data): applied values only, "" otherwise,
#   and the not-known answer left out, as an empty box was before.
fields_my_data <- function(state)
  rlang::set_names(purrr::map(c(SURVEY_KEYS, DATA_KEYS), function(id) {
    v = format_value(field_value(state, id))
    if (identical(trimws(v), "not known")) "" else v
  }), c(SURVEY_KEYS, DATA_KEYS))

# ---- what the chat is told ------------------------------------------------------------------------
FACTS_ANSWER_CHARS <- 6000L
FACTS_READER_CHARS <- 3000L

# The answer as the analyst sees it: sources renumbered, citations taken out when they are hidden
#   (SHOW_SOURCES), each formula token named.
answer_as_shown <- function(r) {
  rn = renumber_sources(r$answer, r$gathered)
  txt = if (isTRUE(SHOW_SOURCES)) rn$answer else hide_sources(rn$answer)
  Fm = r$gathered$formulas
  stringr::str_replace_all(txt, FORMULA_TOKEN_RX, function(m) purrr::map_chr(m, function(one) {
    id = stringr::str_match(one, FORMULA_TOKEN_RX)[, 2]
    nm = if (!is.null(Fm) && nrow(Fm) && id %in% Fm$fid) Fm$name[match(id, Fm$fid)] else "a formula"
    paste0("[the library's formula: ", nm, "]")
  }))
}

answer_facts <- function(r) {
  ck = r$checks
  units = prose_units(renumber_sources(r$answer, r$gathered)$answer)
  uncited = unique(units$text[!units$cited])
  notes = flag_notes(ck)
  cited = r$cited
  paste0(
    "The question asked: ", r$question, "\n", MODE_LINE[[r$mode %||% "lookup"]], "\n\n",
    "The answer as shown:\n", stringr::str_trunc(answer_as_shown(r), FACTS_ANSWER_CHARS), "\n\n",
    "R's check of the answer:\n",
    if (length(uncited)) paste0("- Sentences tied to no passage of the library (not supported by a source):\n",
                                paste0("  - ", uncited, collapse = "\n"), "\n") else "- Every sentence is tied to a passage.\n",
    if (length(notes)) paste0("- ", notes, collapse = "\n") else "- R flagged nothing else.",
    "\n\nSources: ",
    if (!isTRUE(SHOW_SOURCES)) "this copy does not show the answer's sources, so do not name or describe any."
    else if (!nrow(cited)) "the answer cites none."
    else paste0("as shown under the answer:\n", paste0("- ", cited$label, ": ", cited$description, " (",
                                                         cited$title, if ("pages" %in% names(cited)) paste0(", ", cited$pages), ")", collapse = "\n")))
}

# FACTS for the chat: the calls a question uses, the last answer as shown with R's check, and the
#   report reader's advice when a report was read (never the report's own text).
tool_facts <- function(state) {
  r = state$result
  rd = state$report_read
  paste(c(
    paste0("Each question uses ", calls_words(),
           if (identical(RETRIEVAL_MODE, "agent")) paste0(" (the number varies: ", question_steps(), ")"),
           "; each chat message uses one, or two when its reply must be asked for again.",
           if (!is.na(CALLS_PER_WINDOW)) paste0(" The limit is ", CALLS_PER_WINDOW, " calls in ", CALLS_WINDOW_HOURS, " hours.")),
    if (is.null(r)) "No question has been asked yet: the answer appears on Ask once the analyst presses Approve under R's summary of the question."
    else if (!is.null(r$error)) paste("The last question could not be answered:", r$error)
    else answer_facts(r),
    if (!is.null(rd$text))
      paste0("The report reader's advice on a report the analyst uploaded (the report's own text is not given):\n",
             stringr::str_trunc(rd$text, FACTS_READER_CHARS))),
    collapse = "\n\n")
}

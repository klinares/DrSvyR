# tool_survai.R: what belongs to the tool as a whole: its name, its Start here text and its one
#   Methodology page. Its one page is mod_tool_ui() (R/tool_estimator.R). APP_TOOL is an id: it names
#   www/<tool>.css and the class that scopes it. Function definitions and constants only.

APP_TOOL <- "survai"
APP_TAB <- "Surv_ExpeRt"

# ---- Start here ------------------------------------------------------------------------------------
START_WHAT <- paste(
  "Surv_ExpeRt is a survey methodology assistant in one chat. Ask a question, with no file, and it answers from a library,",
  "with formulas and code. Or choose a survey file and say what you want to estimate: it proposes the design, you approve it,",
  "and the tool computes means and proportions with an honest margin of error. Every statistic is verified. Use either on its",
  "own, in any order.")
START_STEPS_TEXT <- c(
  "Paste your API key; without one you can still fill in an estimate by hand, marked 'Not reviewed'.",
  "To ask a question, type it in the chat; no file is needed.",
  "To get estimates, choose the data file, say in the chat what you want to estimate, check the summary and press Approve.")

# ---- Methodology ------------------------------------------------------------------------------------------------

# The page text is www/methodology.md; {{LIBRARY_TABLE}} in it becomes the counts table below, and the
#   figure markers their pictures. Its sections fill the shared page's cards; "intro" is the text
#   before the first heading. The estimates' own limits are method_limits() (R/tool_estimator.R).
METHODOLOGY_MD <- "www/methodology.md"
METHOD_CARDS <- list(
  what = c("intro", "How it was built", "How the assistants work together", "What is in the library", "How an answer is produced"),
  addresses = "The sources of error",
  tested = "How it was tested",
  more = c("What it does for you", "How it keeps answers accurate", "Advice", "Limits"))
METHOD_TITLES <- c(what = "What this tool is", addresses = "The sources of error", tested = "How it was tested", more = "")

# The library's sources in plain words, in the order shown; a source not listed shows its own name.
SOURCE_LABELS <- c(jpsm = "Notes, worked examples and readings", practools = "Textbook on sample design and weighting",
                   tidysurvey = "Open books on survey analysis and sampling", sampling = "Open books on survey analysis and sampling",
                   training = "Training material", added = "Papers and documents added later")

# The same words by the kind of document (doc_type), for a library whose documents all have one source.
KIND_LABELS <- c(lecture = SOURCE_LABELS[["jpsm"]], assignment = SOURCE_LABELS[["jpsm"]], lab = SOURCE_LABELS[["jpsm"]],
                 textbook = SOURCE_LABELS[["practools"]], book = SOURCE_LABELS[["tidysurvey"]],
                 slides = SOURCE_LABELS[["training"]], reading = SOURCE_LABELS[["added"]])

# Documents, passages, formulas and code examples per kind of document, counted from the store's tables.
kind_counts <- function(con) {
  t = con$t
  kind = function(doc_id) t$docs$doc_type[match(doc_id, t$docs$id)]
  count = function(x) as.numeric(tabulate(match(x, names(KIND_LABELS)), length(KIND_LABELS)))
  tibble(source = names(KIND_LABELS), Documents = count(t$docs$doc_type), Passages = count(kind(t$passages$doc_id)),
         Formulas = count(kind(t$formulas$doc_id)), `Code examples` = count(kind(t$code$doc_id[t$code$usable]))) |>
    filter(Documents > 0)
}

# By source where the library names several; by kind of document where it names one (or none).
library_table <- function(con) {
  by_kind = inherits(con, "memory_store") && "doc_type" %in% names(con$t$docs) && n_distinct(con$t$docs$source) <= 1L &&
    all(con$t$docs$doc_type %in% names(KIND_LABELS))
  labels = if (by_kind) KIND_LABELS else SOURCE_LABELS
  (if (by_kind) kind_counts(con) else library_counts(con)) |>
    mutate(` ` = coalesce(unname(labels[source]), source)) |>
    group_by(` `) |> summarise(across(c(Documents, Passages, Formulas, `Code examples`), sum)) |>
    arrange(match(` `, unique(SOURCE_LABELS)))
}

# A data frame as a markdown table, numbers with thousands separators.
md_table_of <- function(d) {
  cells = map(d, function(x) if (is.numeric(x)) format(x, big.mark = ",", trim = TRUE) else as.character(x))
  rows = pmap_chr(cells, function(...) paste0("| ", paste(c(...), collapse = " | "), " |"))
  paste(c(paste0("| ", paste(names(d), collapse = " | "), " |"), paste0("|", strrep("---|", ncol(d))), rows), collapse = "
")
}

# A card's text: its sections, each under its heading unless it is the text before the first heading
#   or has the card's own title.
method_card_text <- function(sections, text, title = "")
  paste(map_chr(sections, function(n) {
    body = text[[n]] %||% ""
    if (!n %in% c("intro", title)) paste0("### ", n, "\n\n", body) else body
  }), collapse = "\n\n")

methodology_ui <- function(id) {
  ns = NS(id)
  method_ui(uiOutput(ns("what")), uiOutput(ns("addresses")), uiOutput(ns("tested")),
            more = tagList(uiOutput(ns("more")), tags$h3(class = "h5 mt-3", "Limits of the estimates"), method_limits()),
            what_heading = METHOD_TITLES[["what"]], addresses_heading = METHOD_TITLES[["addresses"]],
            tested_heading = METHOD_TITLES[["tested"]])
}

methodology_server <- function(id, con) {
  moduleServer(id, function(input, output, session) {
    # The library is read only when the page is shown.
    iwalk(METHOD_CARDS, function(sections, card) output[[card]] = renderUI({
      text = str_replace(read_md(METHODOLOGY_MD), fixed("{{LIBRARY_TABLE}}"), md_table_of(library_table(con)))
      md_page(method_card_text(sections, md_sections(with_figures(text)), METHOD_TITLES[[card]]))
    }))
  })
}

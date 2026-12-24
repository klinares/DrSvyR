# tool_survai.R: what belongs to the combined tool as a whole: its name, its Start here text, its one
#   page with the two sub-tabs (ExpeRt, R/tool_expert.R; EstimatoR, R/tool_estimator.R) and its one
#   Methodology page. APP_TOOL is an id: it names www/<tool>.css and the class that scopes it.
#   Function definitions and constants only.

APP_TOOL <- "survai"
APP_TAB <- "Surv_AI"
# The one file that draws a chat of its own (tests/contract.R, rule 9).
APP_OWN_CHAT <- "tool_expert.R"

# ---- Start here ------------------------------------------------------------------------------------
START_WHAT <- paste(
  "Surv_AI is a survey methodologist you can work with. ExpeRt answers questions on sampling, weighting,",
  "variance, nonresponse and questionnaires, with formulas and R code, and advises on your survey. EstimatoR",
  "computes means and proportions from your file with a margin of error that respects the sample design: R",
  "checks every answer and computes every number, and a faculty agent reviews the design and the results.")
START_STEPS_TEXT <- c(
  "Paste your API key; without one you can still fill in EstimatoR by hand, and its results are marked 'Not reviewed'.",
  "On ExpeRt, type a question or describe your survey, and upload its technical report if you want a summary.",
  "On EstimatoR, give the file, the question and the design, press Approve under each of R's summaries, and read the margin of error first.")

# ---- the tool's page ------------------------------------------------------------------------------
# ExpeRt and EstimatoR as sub-tabs. The ids are those of the two modules.
mod_survai_ui <- function(expert, estimator) {
  tool_tab(APP_TOOL,
    bslib::navset_underline(
      id = "survai_part",
      bslib::nav_panel("ExpeRt", mod_expert_ui(expert)),
      bslib::nav_panel("EstimatoR", mod_tool_ui(estimator))))
}

# ---- uploads ----------------------------------------------------------------------------------------
# Whether an upload is one file of a type the box takes. Any other is removed unread: the accept
#   attribute alone does not stop one.
upload_taken <- function(upload, types) {
  ok = length(upload$name) == 1L && tolower(tools::file_ext(upload$name)) %in% types
  if (!ok) unlink(upload$datapath)
  ok
}

# ---- Methodology ------------------------------------------------------------------------------------------------

# The page text is www/methodology.md; {{LIBRARY_TABLE}} in it becomes the counts table below, and the
#   figure markers their pictures. Its sections fill the shared page's cards; "intro" is the text
#   before the first heading. EstimatoR's own limits are method_limits() (R/tool_estimator.R).
METHODOLOGY_MD <- "www/methodology.md"
METHOD_CARDS <- list(
  what = c("intro", "How it was built", "What is in the library", "How an answer is produced"),
  addresses = "The sources of error",
  tested = "How it was tested",
  more = c("What it does for you", "How it keeps answers accurate", "Advice", "Limits"))
METHOD_TITLES <- c(what = "What this tool is", addresses = "The sources of error", tested = "How it was tested", more = "")

# The library's sources in plain words, in the order shown; a source not listed shows its own name.
SOURCE_LABELS <- c(jpsm = "Notes, worked examples and readings", practools = "Textbook on sample design and weighting",
                   tidysurvey = "Open books on survey analysis and sampling", sampling = "Open books on survey analysis and sampling",
                   training = "Training material", added = "Papers and documents added later")

library_table <- function(con) library_counts(con) |>
  mutate(` ` = coalesce(unname(SOURCE_LABELS[source]), source)) |>
  group_by(` `) |> summarise(across(c(Documents, Passages, Formulas, `Code examples`), sum)) |>
  arrange(match(` `, unique(SOURCE_LABELS)))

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
            more = tagList(uiOutput(ns("more")), tags$h3(class = "h5 mt-3", "Limits of EstimatoR"), method_limits()),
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

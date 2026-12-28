# tool_template.R: the template's own tab, what R computes, the facts the chat
#   is given, and the text of the Methodology page. A tool owns this file:
#   replace it with its own. Its layout may differ; the analyst's own material
#   (an own_box field) stays on the tab, every other field is behind
#   hand_route(), and Approve is always the shared chat's (chat.R). Function
#   definitions and constants only.

# ---- what R computes ----------------------------------------------------------------

# The weighted count, from applied fields only (field_value()). NULL until the
#   weight is confirmed and the analyst's Approve holds (approval_holds()).
weighted_count <- function(state) {
  d = chosen_data(state)
  w = field_value(state, "weight")
  if (is.null(d) || is.null(w) || !approval_holds(state, APP_FIELDS, "all")) return(NULL)
  list(file = field_value(state, "data"), rows = nrow(d), weight = w, total = sum(d[[w]]))
}

# ---- what the chat is given -------------------------------------------------------------

# The open card's facts, as R writes them: the file's columns with their type,
#   missing values and distinct values, and for a number how many are zero or
#   negative. Counts and names only: never a row.
tool_facts <- function(state) {
  d = state$files[[field_slot(state, "data")$value %||% ""]]
  cols = if (is.null(d)) "No file chosen yet." else paste(purrr::imap_chr(d, function(x, nm) {
    ck = weight_checks(x)
    paste0("- ", nm, ": ", if (ck$numeric) "number" else "text", ", ", ck$missing, " missing, ",
           length(unique(x)), " distinct values",
           if (ck$numeric) paste0(", ", ck$not_positive, " zero or negative") else "")
  }), collapse = "\n")
  r = weighted_count(state)
  paste(c(paste("Files available:", paste(names(state$files), collapse = ", ")),
          if (!is.null(d)) paste0("The file under the data field has ", nrow(d), " rows and these columns:"), cols,
          if (!is.null(r)) paste0("Result: ", r$rows, " rows; the weights in ", r$weight, " sum to ",
                                  format(round(r$total, 1), nsmall = 1), ".")), collapse = "\n")
}

# ---- the tab ---------------------------------------------------------------------------

mod_tool_ui <- function(id) {
  ns <- NS(id)
  tool_tab(APP_TOOL,
    div(class = "ws-strip",
        tags$span("The chat interviews you and fills the fields; the tool shows them in the chat for your Approve."),
        div(class = "ms-auto", downloadButton(ns("report"), "Download report", class = "btn-sm btn-success"))),
    uiOutput(ns("cards")))
}

mod_tool_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    fns = NS("fields")
    observeEvent(input$upload, {
      d = tryCatch(utils::read.csv(input$upload$datapath, stringsAsFactors = FALSE), error = function(e) NULL)
      if (is.null(d)) return(showNotification("That file could not be read as CSV.", type = "warning"))
      files = state$files
      files[[input$upload$name]] = d
      state$files <- files
    })
    card_fields = function(card) purrr::keep(APP_FIELDS, function(f) identical(f$card, card))
    output$cards <- renderUI({
      r = weighted_count(state)
      if (!is.null(r)) results_shown(state)
      tagList(
        # The data file is the analyst's own choice: its box stays on the tab.
        app_card(APP_CARDS[["data"]], "Which file to work with.",
                 tagList(fileInput(session$ns("upload"), "Upload a CSV (optional)", accept = ".csv", width = "100%"),
                         purrr::map(card_fields("data"), field_ui, ns = fns, state = state)),
                 card_state("data", APP_FIELDS, state)),
        hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = tagList(
          app_card(APP_CARDS[["context"]], "What the survey is.",
                   purrr::map(card_fields("context"), field_ui, ns = fns, state = state),
                   card_state("context", APP_FIELDS, state)),
          app_card(APP_CARDS[["weight"]],
                   if (is.null(field_value(state, "data"))) "Waits for the data file." else "Which column is the survey weight.",
                   purrr::map(card_fields("weight"), function(f)
                     field_ui(fns, f, state, evidence = weight_evidence(field_slot(state, "weight")$value, state))),
                   card_state("weight", APP_FIELDS, state)))),
        app_card(APP_CARDS[["result"]],
                 if (is.null(r)) "Waits for your Approve, in the chat." else paste0("Weighted count: ", format(round(r$total, 1), nsmall = 1)),
                 if (!is.null(r)) result_body(r),
                 if (is.null(r)) "waiting" else "open"))
    })
    output$report <- downloadHandler(
      filename = function() "report.html",
      content = function(file) template_report(file, state))
  })
}

# The report, as a dashboard (the shared report_html() with tabs): a summary page of tiles,
#   what was found and a brief on each part, then a tab for the result, the decisions and
#   the limits. A new tool writes its own tiles and briefs from what it computed; a tile
#   reports a number as the tool prints it elsewhere and never says good or poor.
TEMPLATE_TABS <- list(Summary = "Summary", Result = "The result", `Method and decisions` = "Decision log", Limits = "Limits")

template_report <- function(file, state) {
  r = weighted_count(state)
  n_log = nrow(log_table(state$log))
  total = if (!is.null(r)) format(round(r$total, 1), nsmall = 1)
  summary = tagList(
    dash_tiles(list(
      dash_tile("Rows in the file", if (is.null(r)) "Not computed" else format(r$rows, big.mark = ","), r$file),
      dash_tile("Weighted count", total %||% "Not computed", if (!is.null(r)) paste("The sum of", r$weight)),
      dash_tile("Values set", n_log, "Each is in the decision log."))),
    dash_found("What was found", if (is.null(r)) tags$p("Not computed: the values were not approved.") else result_body(r)),
    dash_briefs(list(
      dash_brief("The result", if (is.null(r)) "Nothing was computed." else paste0("The weighted count is ", total, "."), "Result"),
      dash_brief("Decisions", paste0("Values set: ", n_log, ". Who proposed each, and whether the analyst confirmed it."), "Method and decisions"),
      dash_brief("Limits", "What this result does not show.", "Limits"))))
  report_html(file, paste(APP_TAB, "report"),
              list(list(title = "Summary", body = summary),
                   list(title = "The result",
                        body = if (is.null(r)) tags$p("Not computed: the values were not approved.") else result_body(r))),
              state$log, METHOD_LIMITS, tabs = TEMPLATE_TABS)
}

result_body <- function(r)
  tags$p(class = "template-result", "The weights in ", tags$code(r$weight), " of ", r$file, " sum to ",
         tags$strong(format(round(r$total, 1), nsmall = 1)), " over ", r$rows, " rows.")

# What the template adds to R's summary (mod_chat_server(summary_extra =)): what R
#   found in the data box, in place of the file's name, and R's checks of the
#   weight, as words.
template_summary <- function(state, stage) {
  d = chosen_data(state)
  w = field_slot(state, "weight")$value
  x = if (!is.null(d) && !is.null(w)) d[[w]]
  c(if (!is.null(d)) c(data = paste0(field_value(state, "data"), ", ", nrow(d), " rows and ", ncol(d), " columns")),
    if (!is.null(x)) local({
      ck = weight_checks(x)
      paste0("the weight ", w, " is ", if (ck$numeric) "numeric" else "not numeric", ", with ", ck$missing, " missing and ",
             ck$not_positive, " zero or negative values. Another column could be the weight: check the codebook.")
    }))
}

# The template's step after the analyst's Approve (mod_chat_server(approved =)): R's line.
template_approved <- function(stage, state) "Approved. The weighted count is on the Weighted count tab."

# R's checks beside a proposed weight, so the analyst approves with them in view.
weight_evidence <- function(value, state) {
  x = chosen_data(state)[[value %||% ""]]
  if (is.null(x)) return(NULL)
  ck = weight_checks(x)
  tags$ul(class = "small mb-2",
          tags$li("Numeric: ", if (ck$numeric) "yes" else "no"),
          tags$li("Missing values: ", ck$missing),
          tags$li("Zero or negative: ", ck$not_positive),
          tags$li("Another column could be the weight: check the codebook before you approve."))
}

# ---- Methodology ------------------------------------------------------------------------

# Placeholders, so a new tool writes its own; the limits also go into the report.
METHOD_LIMITS <- tags$p("The limits: what the tool does not address and what has not been tested.")

method_page <- function() method_ui(
  what_heading = "Heading: what the tool is",
  addresses_heading = "Heading: the sources of error it addresses",
  tested_heading = "Heading: how it was tested",
  what = tags$p("What the tool is, in one short paragraph, and where its method is written up."),
  addresses = tagList(tags$p("Which sources of error in the total survey error framework the tool addresses ",
                             "(on the measurement side or the representation side), and which it does not."),
                      METHOD_LIMITS),
  tested = tags$p("What the smoke test and the contract test check, what was checked against a live model, ",
                  "and what has not been tested."))

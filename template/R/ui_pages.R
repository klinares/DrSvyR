# ui_pages.R: the tool's own pages, as placeholders to replace. Start here, Data,
#   the chat docked on the right, the Analysis page whose cards become the report,
#   and the content of the Methodology page. Function definitions and constants
#   only.

# ---- Start here ---------------------------------------------------------------

# key is the key box (mod_key_ui()), at the top beside a few lines on the tool.
#   Keep this page short: the method goes on Methodology, and what a result
#   means is a question for the chat.
start_page <- function(key = NULL)
  tagList(
    bslib::layout_columns(
      col_widths = c(7, 5),
      bslib::card(bslib::card_header("What this tool does"),
                  tags$p("One short paragraph: the problem, what the tool does about it, ",
                         "and what the analyst leaves with.")),
      key),
    bslib::layout_columns(
      col_widths = c(7, 5),
      bslib::card(bslib::card_header("Using the tool"),
                  tags$ol(tags$li(tags$strong("Data."), " Bring a file."),
                          tags$li(tags$strong("Analysis."), " Ask, and keep what answers the question."),
                          tags$li(tags$strong("Download."), " The report is the one download."))),
      bslib::card(bslib::card_header("Who decides what"),
                  tags$ul(tags$li(tags$strong("You"), " make every decision."),
                          tags$li(tags$strong("R"), " computes every number."),
                          tags$li(tags$strong("The chat"), " explains and drafts; it decides nothing.")))))

# ---- Data ---------------------------------------------------------------------

mod_data_ui <- function(id) {
  ns <- NS(id)
  tagList(tags$h4("Data"),
          fileInput(ns("file"), "A data file", width = "100%"),
          uiOutput(ns("summary")))
}

mod_data_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    observeEvent(input$file, { state$data <- input$file$name })
    output$summary <- renderUI(if (!is.null(state$data)) tags$p("Read: ", tags$code(state$data)))
  })
}

# ---- the chat, docked on the right of every page -----------------------------

mod_chat_ui <- function(id) {
  ns <- NS(id)
  div(class = "ws-chat",
      tags$strong(class = "ws-chat-title", "Ask"),
      tags$p(class = "small text-muted mt-1", "Say what the chat may and may not do."),
      uiOutput(ns("log")),
      textAreaInput(ns("msg"), NULL, rows = 2, width = "100%", placeholder = "Ask a question"),
      actionButton(ns("send"), "Send", class = "btn-sm btn-primary"))
}

# No model is called here. A message becomes a card on the Analysis page, to show
#   the path from the chat to the report; replace with the tool's own chat.
mod_chat_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    log <- reactiveVal(list())
    observeEvent(input$send, {
      msg = trimws(input$msg %||% "")
      req(nzchar(msg))
      log(c(log(), list(msg)))
      state$cards <- c(state$cards, list(list(title = msg, body = "What R computed for this question goes here.")))
      updateTextAreaInput(session, "msg", value = "")
    })
    output$log <- renderUI(purrr::map(log(), function(m) div(class = "ws-msg you", m)))
  })
}

# ---- Analysis: its cards are the report --------------------------------------
# A placeholder for the tool's own analysis page. Figures on it are PNGs: use
#   hover_plot() and hover_tip() (ui_shell.R) for a chart that answers the pointer.

mod_analysis_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "ws-strip",
        tags$span("The cards here, in order, are what the report holds."),
        div(class = "ms-auto", downloadButton(ns("report"), "Download report", class = "btn-sm btn-success"))),
    bslib::card(class = "mb-3", bslib::card_header("A sample chart: point at a dot"),
                hover_plot(ns("demo"), "300px")),
    uiOutput(ns("cards")))
}

mod_analysis_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    # A PNG that answers the pointer. Replace with the tool's own figures.
    demo <- reactive(
      ggplot2::ggplot(datasets::mtcars, ggplot2::aes(wt, mpg)) +
        ggplot2::geom_point(size = 2.8, colour = APP_PLOT_ACCENT) +
        ggplot2::labs(x = "Weight (1,000 lb)", y = "Miles per gallon") +
        ggplot2::theme_minimal(base_size = 11) + app_plot_theme())
    output$demo <- renderPlot(demo(), bg = APP_PLOT_BG, res = 96)
    output$demo_tip <- renderUI(hover_tip(input$demo_hover, demo()$data, function(r)
      sprintf("%.1f miles per gallon at %.2f thousand lb", r$mpg, r$wt)))

    output$cards <- renderUI({
      if (!length(state$cards))
        return(tags$p(class = "text-muted", "Nothing here yet. Ask a question in the chat on the right."))
      purrr::map(state$cards, function(cd)
        bslib::card(class = "mb-3", bslib::card_header(cd$title), tags$p(cd$body)))
    })
    output$report <- downloadHandler(
      filename = function() "report.html",
      content = function(file) report_html(file, APP_CLASSIFICATION, "Report", state$cards))
  })
}

# The report: one HTML file, the classification above and below everything.
report_html <- function(file, classification, title, cards) {
  mark = tags$div(style = paste("background:#b40404; color:#fff; text-align:center; font-weight:700;",
                                "letter-spacing:0.08em; padding:4px 0; font-size:12px;"), classification)
  htmltools::save_html(tags$html(
    tags$head(tags$meta(charset = "utf-8"), tags$title(title)),
    tags$body(style = "font-family: system-ui, 'Segoe UI', Arial, sans-serif; margin:0;",
              mark,
              tags$main(style = "max-width: 860px; margin: 2rem auto; padding: 0 1rem;",
                        tags$h1(title),
                        purrr::map(cards, function(cd) tagList(tags$h2(cd$title), tags$p(cd$body)))),
              mark)), file)
}

# ---- Methodology: always the last page ----------------------------------------

method_page <- function() method_ui(
  what_heading = "Heading: what the tool is",
  addresses_heading = "Heading: the source or sources of error it addresses",
  tested_heading = "Heading: how it was tested",
  what = tags$p("What the tool is, in one short paragraph, and where its method is written up."),
  addresses = tags$p("Which source of error in the total survey error framework the tool addresses ",
                     "(on the measurement side or the representation side), and which it does not."),
  tested = tags$p("What the smoke test checks, what was checked by hand or against a live model, ",
                  "and what has not been tested."))

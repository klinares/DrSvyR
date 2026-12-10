# ui_shell.R: the DrSvyR app shell, the same file in every tool that uses it.
#   The classification banner, then one bar: office logo, the tool's name, its
#   pages as horizontal tabs and a Source code button. One theme, Cobalt Next
#   Minimal, with no light/dark switch.
#   The chat, where a tool has one, is docked on the right of every page and
#   folds away. The last page is always Methodology, built by method_ui().
#   Styling is www/drsvyr.css. Nothing here names a tool: the name, tagline,
#   pages and chat are arguments. Function definitions and constants only.

# System fonts only, so nothing is fetched from the internet when the theme is
#   compiled or the page is opened.
APP_FONTS <- c("system-ui", "Segoe UI", "Roboto", "Helvetica Neue", "Arial", "sans-serif")

# Cobalt Next Minimal: the colours its theme file names. www/drsvyr.css holds
#   the rest of the palette.
app_theme <- function()
  bslib::bs_theme(version = 5, preset = "shiny",
                  bg = "#0f1c23", fg = "#d8dee9", primary = "#5a9bcf",
                  success = "#99c794", info = "#5fb3b3", warning = "#fac863",
                  danger = "#ed6f7d",
                  base_font = do.call(bslib::font_collection, as.list(APP_FONTS)),
                  heading_font = do.call(bslib::font_collection, as.list(APP_FONTS)))

# The office logo named in app.R, from www/logo/; a dashed box until it exists.
office_logo <- function(file, office = "") {
  logo = if (file.exists(file.path("www", "logo", file)))
    tags$img(src = file.path("logo", file), alt = "Office logo", class = "app-logo")
  else
    tags$div(class = "app-logo app-logo-empty", "Office logo")
  tags$div(class = "d-inline-flex align-items-center gap-2", logo,
           if (nzchar(office)) tags$span(class = "fw-semibold", office))
}

# The whole page. pages is a list of bslib::nav_panel(); chat is the UI docked
#   on the right, or NULL for a tool without one. bslib::page_navbar() has no
#   place above its bar, so the banner is the first thing in the page.
app_shell <- function(name, tagline, classification, logo, office, source_url,
                      pages, chat = NULL, id = "stage") {
  title = tags$span(class = "d-inline-flex align-items-center gap-3",
                    office_logo(logo, office),
                    tags$span(class = "d-inline-flex flex-column lh-sm",
                              tags$span(class = "app-name", name),
                              tags$span(class = "app-tagline d-none d-xxl-inline", tagline)))
  bar = c(pages, list(
    bslib::nav_spacer(),
    bslib::nav_item(tags$a("Source code", href = source_url, target = "_blank",
                           rel = "noopener", class = "btn btn-outline-secondary btn-sm"))))
  side = if (!is.null(chat))
    bslib::sidebar(chat, position = "right", width = 380, id = "app_chat", class = "app-chat")
  tagList(
    tags$head(tags$link(rel = "stylesheet", href = "drsvyr.css")),
    tags$div(class = "app-banner", classification),
    shiny::useBusyIndicators(spinners = FALSE, pulse = TRUE, fade = FALSE),
    rlang::exec(bslib::page_navbar, !!!bar, title = title, id = id, window_title = name,
                theme = app_theme(), sidebar = side, fillable = FALSE))
}

# The Methodology page, the last page of every tool: what the tool is, which
#   source of error in the total survey error framework it addresses, and how
#   it was tested. Each argument is the content of one card; more is anything
#   the tool adds below them.
method_ui <- function(what, addresses, tested, more = NULL)
  tags$div(class = "app-method",
    bslib::card(bslib::card_header("What this tool is"), what),
    bslib::layout_columns(
      col_widths = c(6, 6),
      bslib::card(bslib::card_header("The source of error it addresses"), addresses),
      bslib::card(bslib::card_header("How it was tested"), tested)),
    more)

# ---- one line of status --------------------------------------------------------
# state is "ok", "bad" or "wait"; a coloured dot and the sentence beside it.
status_line <- function(state, ...)
  tags$div(class = paste("app-status", state), tags$span(...))

# ---- a chart that answers the pointer -----------------------------------------
# Every figure is a PNG. hover_plot() is plotOutput() with hover on, in a frame
#   that caps its width so a chart never takes the screen; hover_tip() is the
#   small label drawn at the pointer for the nearest point. id is the output
#   id: the hover input is "<id>_hover" and the label's output is "<id>_tip".
hover_plot <- function(id, height = "320px")
  tags$div(class = "app-plot",
           plotOutput(id, height = height,
                      hover = hoverOpts(paste0(id, "_hover"), delay = 80, delayType = "throttle")),
           uiOutput(paste0(id, "_tip")))

# data is the data the ggplot was built from (its $data); label turns the one
#   nearest row into the text shown.
hover_tip <- function(hover, data, label, threshold = 14) {
  if (is.null(hover) || is.null(data)) return(NULL)
  row = tryCatch(shiny::nearPoints(as.data.frame(data), hover, threshold = threshold, maxpoints = 1),
                 error = function(e) NULL)
  if (!NROW(row)) return(NULL)
  tags$div(class = "app-tip",
           style = sprintf("left:%dpx; top:%dpx;", round(hover$coords_css$x) + 14L,
                           round(hover$coords_css$y) + 14L),
           label(row))
}

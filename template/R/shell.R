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
#   it was tested. what, addresses and tested are the content of the cards, the
#   *_heading arguments their headings; more is anything the tool adds below them.
method_ui <- function(what, addresses, tested, more = NULL, what_heading = "What this tool is",
                      addresses_heading = "The source of error it addresses", tested_heading = "How it was tested")
  tags$div(class = "app-method",
    bslib::card(bslib::card_header(what_heading), what),
    bslib::layout_columns(
      col_widths = c(6, 6),
      bslib::card(bslib::card_header(addresses_heading), addresses),
      bslib::card(bslib::card_header(tested_heading), tested)),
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

# ---- figures on screen ---------------------------------------------------

# On screen a figure is drawn in the theme: the card's own colour behind it,
#   light text, and colours chosen to read on dark. A report is paper, so the
#   same figure is drawn again on white for the file. Both are PNGs.
# The first three colours are the theme's own; the other five were picked, from
#   colours at least 3:1 against the panel, to keep the set apart under
#   colour-vision deficiency. Past eight they are interpolated, and neighbours
#   then sit closer together (the numbers are in the commit that added this).
APP_PLOT_BG    <- "#162934"
APP_PLOT_INK   <- "#d8dee9"
APP_PLOT_MUTED <- "#9fb0b8"
APP_PLOT_GRID  <- "#2b3f4a"
APP_PLOT_ACCENT <- "#5a9bcf"
APP_PLOT_COLOURS <- c("#5a9bcf", "#fac863", "#ed6f7d", "#ffffff",
                      "#9ef6b2", "#a1912b", "#2ecfad", "#c9e1ff")

app_plot_colours <- function(n) {
  if (n <= length(APP_PLOT_COLOURS)) return(APP_PLOT_COLOURS[seq_len(n)])
  grDevices::colorRampPalette(APP_PLOT_COLOURS)(n)
}

# Added after a figure's own theme: it changes colours and nothing else, so
#   sizes, margins and the legend's place stay as the figure set them.
app_plot_theme <- function() {
  ggplot2::theme(
    plot.background  = ggplot2::element_rect(fill = APP_PLOT_BG, colour = NA),
    panel.background = ggplot2::element_rect(fill = NA, colour = NA),
    legend.background = ggplot2::element_rect(fill = NA, colour = NA),
    legend.key       = ggplot2::element_rect(fill = NA, colour = NA),
    panel.grid.major = ggplot2::element_line(colour = APP_PLOT_GRID),
    panel.grid.minor = ggplot2::element_blank(),
    text         = ggplot2::element_text(colour = APP_PLOT_INK),
    axis.text    = ggplot2::element_text(colour = APP_PLOT_MUTED),
    axis.title   = ggplot2::element_text(colour = APP_PLOT_MUTED),
    strip.text   = ggplot2::element_text(colour = APP_PLOT_INK),
    legend.text  = ggplot2::element_text(colour = APP_PLOT_INK),
    legend.title = ggplot2::element_text(colour = APP_PLOT_INK),
    plot.caption = ggplot2::element_text(colour = APP_PLOT_MUTED))
}

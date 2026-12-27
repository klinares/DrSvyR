# shell.R: the DrSvyR shell. A shared file: the same bytes in template/ and in
#   every tool (tests/contract.R checks it), so change it in template/ and copy.
#   One bar: office logo, the tool's name, its
#   three pages as horizontal tabs and a Source code button. One theme, Cobalt
#   Next Minimal, with no light/dark switch. The chat is docked on the right of
#   every page. Start here (start_page()), the cards (app_card()) and
#   Methodology (method_ui()) are drawn here and nowhere else.
#   Styling is www/drsvyr.css; a tool's own styles are www/<tool>.css, scoped
#   under its own tab (tool_tab()). Function definitions and constants only.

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
#   An empty file name ("") shows no logo at all.
office_logo <- function(file, office = "") {
  logo = if (!nzchar(file %||% "")) NULL
  else if (file.exists(file.path("www", "logo", file)))
    tags$img(src = file.path("logo", file), alt = "Office logo", class = "app-logo")
  else
    tags$div(class = "app-logo app-logo-empty", "Office logo")
  tags$div(class = "d-inline-flex align-items-center gap-2", logo,
           if (nzchar(office)) tags$span(class = "fw-semibold", office))
}

# The whole page. pages is a list of three bslib::nav_panel(): Start here, the
#   tool's own tab, Methodology. chat is the UI docked on the right. tool is the
#   tool's folder name: www/<tool>.css is linked after the shared styling when
#   it exists. ai_label, when given, is the label of a copy open to anyone,
#   marked AI (www/drsvyr.css), drawn above the bar on every page:
#   bslib::page_navbar() has no place above its bar, so it is the first thing in
#   the page. chat_width, when given, is the docked chat's width in pixels.
app_shell <- function(name, tagline, logo, office, source_url,
                      pages, chat = NULL, id = "stage", tool = NULL, ai_label = NULL, chat_width = NULL) {
  title = tags$span(class = "d-inline-flex align-items-center gap-3",
                    office_logo(logo, office),
                    tags$span(class = "d-inline-flex flex-column lh-sm",
                              tags$span(class = "app-name", name),
                              tags$span(class = "app-tagline d-none d-xxl-inline", tagline)))
  # A tool with no public source gives source_url = NULL and has no button.
  bar = c(pages, if (!is.null(source_url)) list(
    bslib::nav_spacer(),
    bslib::nav_item(tags$a("Source code", href = source_url, target = "_blank",
                           rel = "noopener", class = "btn btn-outline-secondary btn-sm"))))
  side = if (!is.null(chat))
    bslib::sidebar(chat, position = "right", width = chat_width %||% 380, id = "app_chat", class = "app-chat")
  own_css = if (!is.null(tool) && file.exists(file.path("www", paste0(tool, ".css"))))
    tags$link(rel = "stylesheet", href = paste0(tool, ".css"))
  tagList(
    tags$head(tags$link(rel = "stylesheet", href = "drsvyr.css"), own_css),
    if (!is.null(ai_label) && nzchar(ai_label)) tags$div(class = "app-banner ai", role = "note", ai_label),
    shiny::useBusyIndicators(spinners = FALSE, pulse = TRUE, fade = FALSE),
    rlang::exec(bslib::page_navbar, !!!bar, title = title, id = id, window_title = name,
                theme = app_theme(), sidebar = side, fillable = FALSE))
}

# ---- Start here ------------------------------------------------------------------
# Four cards, the same headings, order and layout in every tool. The tool writes
#   two of them: what is a paragraph of at most START_WHAT_MAX_WORDS words, steps
#   is START_STEPS sentences. key is the key box (mod_key_ui()). Nothing else
#   goes on this page: the method is on Methodology, meaning is for the chat.
START_WHAT_MAX_WORDS <- 70L
START_STEPS <- 3L
START_HEADINGS <- c("What this tool does", "Your API key", "Using the tool", "Who decides what")

# The same words in every tool.
WHO_DECIDES <- list(
  c("The assistant", "interviews you, fills in the fields and explains what was found."),
  c("The tool", "computes every number, and every statistic is verified."),
  c("You", "confirm every decision that can change a result, and you can change any field by hand."))

start_page <- function(what, steps, key)
  tags$div(class = "app-start",
    bslib::layout_columns(
      col_widths = c(7, 5),
      bslib::card(bslib::card_header(START_HEADINGS[1]), tags$p(what)),
      key),
    bslib::layout_columns(
      col_widths = c(7, 5),
      bslib::card(bslib::card_header(START_HEADINGS[3]), tags$ol(purrr::map(steps, tags$li))),
      bslib::card(bslib::card_header(START_HEADINGS[4]),
                  tags$ul(purrr::map(WHO_DECIDES, function(w) tags$li(tags$strong(w[1]), " ", w[2]))))))

# The words in a tool's Start here texts, for the contract test's limits.
start_words <- function(x) length(strsplit(trimws(paste(x, collapse = " ")), "\\s+")[[1]])

# ---- the tool's own tab, and its cards ------------------------------------------------
# The tool's own tab sits inside tool_tab(), whose class scopes www/<tool>.css.
tool_tab <- function(tool, ...) tags$div(class = paste0("app-tool app-tool-", tool), ...)

# A card has a title, one summary line shown when it is closed, a body, and one
#   of five states:
#   waiting    an earlier card must be confirmed first (the body is not shown)
#   open       being filled
#   proposed   filled by the chat or the analyst; a gated field awaits Confirm
#   confirmed  decided, closed to its summary line (the body behind "Show")
#   stale      an earlier decision changed; what this card showed no longer holds
CARD_STATES <- c(waiting = "Waiting", open = "Open", proposed = "Awaiting confirm",
                 confirmed = "Confirmed", stale = "Stale")

app_card <- function(title, summary, body, state = "open") {
  stopifnot("state must be one of the five card states" = state %in% names(CARD_STATES))
  head = bslib::card_header(class = "d-flex align-items-center gap-2",
                            tags$span(title),
                            tags$span(class = paste("app-state ms-auto", state), CARD_STATES[[state]]))
  inner = switch(state,
    waiting = tags$p(class = "text-muted small mb-0", summary),
    confirmed = tagList(tags$p(class = "small mb-1", summary),
                        tags$details(class = "app-card-more", tags$summary("Show"), body)),
    stale = tagList(tags$p(class = "small text-warning mb-2",
                           "An earlier decision changed, so what this card showed no longer holds."), body),
    tagList(if (nzchar(summary)) tags$p(class = "small text-muted mb-2", summary), body))
  bslib::card(class = paste("app-card mb-3", state), head, inner)
}

# ---- Methodology ---------------------------------------------------------------------
# The last page of every tool: what the tool is, the sources of error in the
#   total survey error framework it addresses and does not, how it was tested
#   and what was not. what, addresses and tested are the content of the cards,
#   the *_heading arguments their headings; more is anything below them.
method_ui <- function(what, addresses, tested, more = NULL, what_heading = "What this tool is",
                      addresses_heading = "The sources of error it addresses", tested_heading = "How it was tested")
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
#   then sit closer together.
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

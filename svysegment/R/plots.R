# plots.R for DrSvyR
# Figures and the theme they share.

# Merged from:
#   plots.R

# ---- theme -------------------------------------------------------------

# Every plot function here draws on white, which is what the report saves. On
#   screen the same plot goes through screen_figure() first, which redraws it
#   in the app's one theme: same data, same marks, same sizes, other colours.
#   Nothing is recorded about which is in use, so there is no setting for one
#   analyst's session to leave behind for another's. Every figure is a PNG:
#   renderPlot() in the app, plot_data_uri() in the report.

# Three inks, all measured against white: WISE_INK 11.6:1 for names and
#   legends, WISE_MUTED 5.0:1 for tick labels, axis titles and captions, and a
#   grid light enough to sit behind the marks.

# Requires: ggplot2, dplyr, purrr, tibble, tidyr

WISE_INK   <- "#2b323c"
WISE_MUTED <- "#666e7a"
WISE_GRID  <- "#e3e6ea"


# ---- making text fit inside a figure ------------------------------------

# ggplot clips. A facet strip label wider than its panel is cut off mid-word, a
#   horizontal legend wider than the device is cropped at both ends, and a
#   caption longer than the device is cut off at the right. None of the three
#   wraps and none of them shrinks, and all three were happening in the
#   report: segment names truncated above every panel, a five-entry legend
#   showing three entries, a caption ending mid-sentence.

# There is no way to ask ggplot how wide a panel will be before it is drawn, so
#   this predicts it from the width the report renders at. The constants were
#   measured off the rendered PNGs at 150 dpi rather than guessed: an axis
#   label runs about 0.090 inches per character at 11pt, a bold strip label
#   about 0.068 at the reduced size these figures use. They are deliberately
#   generous -- a strip wrapped one word early costs a line, a strip wrapped one
#   word late loses the word.
FIG_WIDTH_IN    <- 6.4    # what the report renders at; the Word copy is 6.0
FIG_Y_CHAR_IN   <- 0.090
FIG_STRIP_CHAR_IN <- 0.068
# Legend entries were measured from the built plot (ggplotGrob guide-box width,
#   wise_theme(), one row of n equal labels) and fit exactly by
#   0.10 + n * (0.434 + c * chars): c is 0.100 for a run of "n", 0.088 for
#   "Group 1 (31%)" and 0.076 for mixed-case segment names. 0.090 sits at the
#   label the app always draws; a usable width of width - 0.4 is the margin.
FIG_KEY_IN      <- 0.434  # one legend key plus the gap after it
FIG_LEGEND_CHAR_IN <- 0.090

# Characters that fit across one facet panel, given what the y axis is
#   spending on its own labels.
panel_wrap <- function(y_labels, ncol, width = FIG_WIDTH_IN) {
  y_in = if (!length(y_labels)) 0 else
    max(nchar(unlist(strsplit(as.character(y_labels), "\n")))) * FIG_Y_CHAR_IN
  # Five per cent held back. Without it the widest case lands within a
  #   thirtieth of an inch of the panel edge, and a strip that wraps one word
  #   early costs a line while one that wraps one word late loses the word.
  usable = 0.95 * max(1.2, width - y_in - 0.60)
  chars = floor((usable / max(1L, as.integer(ncol))) / FIG_STRIP_CHAR_IN)
  as.integer(max(10L, min(40L, chars)))
}

# Rows a horizontal legend needs. One row is what ggplot does and one row is
#   what it clips.
# A wrapped legend is a grid, so every column is as wide as its widest label:
#   the count per row comes from the longest label, not from the total length
#   of all of them, which under-counted once labels carried "(31%)". No cap on
#   rows: a taller legend squeezes the panel, a capped one drops entries.
legend_rows <- function(labels, width = FIG_WIDTH_IN) {
  n = length(labels)
  if (!n) return(1L)
  entry = FIG_KEY_IN + max(nchar(as.character(labels))) * FIG_LEGEND_CHAR_IN
  per_row = max(1L, floor((width - 0.4) / entry))
  as.integer(ceiling(n / per_row))
}

# A caption is one text element and ggplot draws it on one line however long it
#   is, so anything past the device edge is simply gone. Every caption in this
#   file and the three others goes through here.
FIG_CAPTION_CHARS <- 78L

fig_caption <- function(...)
  stringr::str_wrap(paste(...), width = FIG_CAPTION_CHARS)

# How many lines a set of labels takes once wrapped, which is what a figure's
#   height has to make room for.
wrap_lines <- function(labels, width) {
  if (!length(labels)) return(1L)
  as.integer(max(vapply(
    strsplit(stringr::str_wrap(as.character(labels), width), "\n"),
    length, integer(1))))
}

# Base size 11: the app draws at 96 dpi and the report at 6.4 inches, and at
#   either a larger size took the room the marks need, clipped the y title and
#   let the legend fill half the figure.
wise_theme <- function(base_size = 11) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.background   = element_rect(fill = "white", colour = NA),
      panel.background  = element_rect(fill = NA, colour = NA),
      legend.background = element_rect(fill = NA, colour = NA),
      legend.key        = element_rect(fill = NA, colour = NA),

      # Both directions by default. Half these figures are horizontal -- the
      #   domain estimates, the profiles, the discrimination plot -- and on
      #   those the x gridlines are the ones you read a value against.
      #   Blanking them removed the reference lines from exactly the plots
      #   that need them. Categorical-x plots blank them in wise_rotate_x().
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(colour = WISE_GRID, linewidth = 0.45),
      axis.ticks = element_blank(),

      text       = element_text(colour = WISE_INK),
      axis.text  = element_text(colour = WISE_MUTED, size = rel(0.95)),
      axis.title = element_text(colour = WISE_MUTED, size = rel(0.95)),
      axis.title.x = element_text(margin = margin(t = 8)),
      axis.title.y = element_text(margin = margin(r = 8)),
      strip.text = element_text(face = "bold", size = rel(1.0),
                                colour = WISE_INK,
                                margin = margin(b = 6, t = 2)),

      plot.title  = element_blank(),
      plot.margin = margin(10, 16, 10, 10),

      # Above the panel and starting at the figure's left edge, where a reader
      #   meets it before the marks it explains.
      legend.position = "top",
      legend.justification = "left",
      legend.location = "plot",
      legend.margin = margin(0, 0, 2, 0),
      legend.key.size = unit(0.9, "lines"),
      legend.text  = element_text(size = rel(0.95), colour = WISE_INK),
      legend.title = element_text(face = "bold", size = rel(0.95)),

      plot.caption = element_text(hjust = 0, size = rel(0.85),
                                  colour = WISE_MUTED, lineheight = 1.15,
                                  margin = margin(t = 10)),
      plot.caption.position = "plot")
}

# Unordered groups -- segments, estimators, measures -- take MetBrewer's
#   Demuth. Up to ten segments must stay apart under colour-vision deficiency,
#   and trimmed viridis did not: its last greens blur together. Measured as
#   the smallest CIELAB distance between any two colours, worst of normal,
#   deutan, protan and tritan vision: viridis 5.8 at ten groups, Demuth 9.7,
#   and Demuth is ahead at every size from two up.
# Demuth's pale yellow and light grey are dropped: as thin lines on white
#   they were hard to see (contrast with white as low as 1.6:1). Without them
#   the lowest contrast is 2.5 to 4.0 for three to ten groups, and the
#   colour-blind separation stays at 8.2 or more (9.7 with them, at ten).
# The remaining eight are interpolated, as the full palette was.
# Ordered response categories stay on viridis (plot_item_stack() in
#   engine.R), which separates them better than any MetBrewer palette did.
WISE_GROUP_COLOURS <- setdiff(MetBrewer::MetPalettes$Demuth[[1]], c("#f7c267", "#b9b9b8"))

wise_group_colours <- function(n) grDevices::colorRampPalette(WISE_GROUP_COLOURS)(n)

wise_colour <- function(...)
  ggplot2::discrete_scale("colour", palette = wise_group_colours, ...)
wise_fill <- function(...)
  ggplot2::discrete_scale("fill", palette = wise_group_colours, ...)

# One accent for single-series figures, from viridis's trimmed middle.
wise_accent <- function() viridis::viridis(1, begin = 0.35)

# The same figure for the screen. Scales that use the group colours are given
#   the theme's colours in their place (a copy of the scale, so its name,
#   labels and order are kept and the report's plot is untouched), then the
#   theme's colours go over the figure's own. Marks drawn in one fixed colour
#   take theirs as an argument: see plot_sizes(), plot_assignment_quality()
#   and plot_discrimination(). Ordered answer categories stay on viridis.
screen_figure <- function(g) {
  swap = purrr::keep(c("colour", "fill"), function(a) {
    s = g$scales$get_scales(a)
    !is.null(s) && identical(s$palette(3), wise_group_colours(3))
  })
  purrr::reduce(swap, function(p, a)
    suppressMessages(p + ggplot2::ggproto(NULL, p$scales$get_scales(a),
                                          palette = app_plot_colours)),
    .init = g) +
    app_plot_theme()
}

# Rotated tick labels clip against the panel edge unless the plot is given room
#   for them. Applied wherever the x axis carries item names -- which is also
#   where a vertical gridline per item is clutter rather than a reference.
wise_rotate_x <- function(angle = 45)
  theme(axis.text.x = element_text(angle = angle, hjust = 1, vjust = 1),
        panel.grid.major.x = element_blank(),
        plot.margin = margin(10, 16, 12, 10))


# ---- the factor diagram -------------------------------------------------

plot_discrimination <- function(disc, rail = "#c9ced6") {
  disc |>
    mutate(item = factor(item, levels = rev(item))) |>
    pivot_longer(c(discrimination, range), names_to = "measure",
                 values_to = "value") |>
    mutate(measure = recode(measure,
                            discrimination = "Separates the groups",
                            range = "Spread across the scale")) |>
    ggplot(aes(value, item, colour = measure)) +
    geom_line(aes(group = item), colour = rail, linewidth = 1.4) +
    geom_point(size = 3.2) +
    scale_x_continuous(limits = c(0, 1)) +
    wise_colour(name = NULL) +
    labs(x = NULL, y = NULL,
         caption = fig_caption(
           "Both are bounded at 0 and 1. An item low on both is carrying",
           "little; one high on a single measure is worth reading, not",
           "dropping.")) +
    wise_theme()
}

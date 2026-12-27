# plots.R for DrSvyR
# The theme every figure shares, then the four figures of the working cards:
#   eigenvalues, loadings, group means and the model drawn out as a path diagram. Each draws what the engine returned
#   and computes nothing.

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
#   report: names truncated above every panel, a five-entry legend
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
#   "Group 1 (31%)" and 0.076 for mixed-case names. 0.090 sits at the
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
#   of all of them, which under-counts when labels differ in length. No cap on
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

# width is the figure's, in inches: a narrower one has room for fewer characters.
fig_caption <- function(..., width = FIG_WIDTH_IN)
  stringr::str_wrap(paste(...), width = max(20L, floor(FIG_CAPTION_CHARS * min(1.2, width / FIG_WIDTH_IN))))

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
      #   loadings, the group means -- and on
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

# Unordered groups -- estimators, kinds of loading -- take MetBrewer's
#   Demuth. Up to ten groups must stay apart under colour-vision deficiency,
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

# The same figure for the screen. Scales that use the group colours are given
#   the theme's colours in their place (a copy of the scale, so its name,
#   labels and order are kept and the report's plot is untouched), then the
#   theme's colours go over the figure's own. Every mark below takes its colour
#   from such a scale. Ordered answer categories stay on viridis.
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


# ---- the figures --------------------------------------------------------

# Eigenvalues with their replicate intervals, against the line random answers
#   of the same amount of information give.
SCREE_SERIES <- c("The answers, with 95% intervals", "Random answers (upper end)")

plot_scree <- function(search, width = FIG_WIDTH_IN) {
  e = mutate(search$eigen, series = factor(SCREE_SERIES[1], SCREE_SERIES))
  rd = filter(e, is.finite(random_95)) |>
    transmute(factor, eigenvalue = random_95, series = factor(SCREE_SERIES[2], SCREE_SERIES))
  ggplot(e, aes(factor, eigenvalue, colour = series)) +
    geom_line(data = rd, linetype = "dashed", linewidth = 0.8) +
    geom_line(linewidth = 0.5, alpha = 0.5) +
    geom_linerange(data = function(d) filter(d, is.finite(lo), is.finite(hi)),
                   aes(ymin = lo, ymax = hi), linewidth = 0.9) +
    geom_point(size = 2.8) +
    scale_x_continuous(breaks = e$factor) +
    wise_colour(name = NULL, limits = SCREE_SERIES) +
    guides(colour = guide_legend(nrow = legend_rows(SCREE_SERIES, width))) +
    labs(x = "Factor", y = "Eigenvalue",
         caption = fig_caption("A factor whose whole interval is above the dashed line explains more",
                               "than random answers would.", width = width)) +
    wise_theme() +
    theme(panel.grid.major.x = element_blank())
}

# Loadings. One panel per factor the items belong to; a general factor's
#   loadings sit beside the item's own, in another colour. A loading the data
#   do not determine has no point and no bar, only the words.
LOADING_SERIES <- c(factor = "On its factor", general = "On the general factor",
                    specific = "On its narrower factor", cross_loading = "Second loading")
LOADING_ALONE <- "General factor only"

# rows is loading_rows(), with the panel and the label each one is drawn under.
loading_panels <- function(rows, labels = NULL) {
  home = rows |> filter(role %in% c("factor", "specific")) |> distinct(item, .keep_all = TRUE)
  p = if_else(rows$role == "general",
              factor_label(home$factor[match(rows$item, home$item)], labels), factor_label(rows$factor, labels))
  lv = c(unique(factor_label(home$factor, labels)), LOADING_ALONE)
  rows |>
    mutate(panel = coalesce(p, LOADING_ALONE), panel = factor(panel, intersect(lv, panel)),
           item = factor(item, rev(unique(item))),
           series = factor(unname(LOADING_SERIES[role]), intersect(LOADING_SERIES, LOADING_SERIES[role])))
}

# Bars, each with its interval as a line across the bar's end. ink is the colour of
#   those lines and of the words: the screen's own on screen.
plot_loadings <- function(rows, labels = NULL, width = FIG_WIDTH_IN, ink = WISE_INK) {
  d = loading_panels(rows, labels)
  # A loading the data do not determine keeps its place among the bars, with no length.
  d = mutate(d, loading = if_else(undetermined, 0, loading))
  series = levels(d$series)
  dodge = position_dodge(width = 0.72)
  ggplot(d, aes(loading, item, fill = series, group = series)) +
    geom_col(width = if (length(series) > 1) 0.68 else 0.55, position = dodge, orientation = "y") +
    geom_linerange(data = function(x) filter(x, !undetermined, is.finite(lo), is.finite(hi)), aes(xmin = lo, xmax = hi),
                   orientation = "y", linewidth = 0.7, colour = ink, position = dodge) +
    geom_vline(xintercept = 0, colour = WISE_MUTED, linewidth = 0.4) +
    geom_text(data = filter(d, undetermined), aes(x = 0.03, label = "not determined"), hjust = 0, colour = ink,
              size = 3, fontface = "italic", position = dodge, show.legend = FALSE) +
    facet_grid(panel ~ ., scales = "free_y", space = "free_y", drop = FALSE,
               labeller = label_wrap_gen(width = 16)) +
    expand_limits(x = c(0, 1)) +
    wise_fill(name = NULL, limits = series) +
    guides(fill = if (length(series) > 1) guide_legend(nrow = legend_rows(series, width)) else "none") +
    labs(x = "Loading", y = NULL,
         caption = fig_caption(if (all(is.na(rows$lo))) "This model has no intervals." else "The line across the end of each bar is its 95 percent interval.",
                               "The nearer to 1, the more closely the item follows the factor.", width = width)) +
    wise_theme() +
    theme(strip.text.y = element_text(angle = 0, hjust = 0, margin = margin(l = 8)), panel.spacing.y = unit(0.8, "lines"),
          panel.grid.major.y = element_blank())
}

# Inches: room for every item, twice over where each has two loadings.
plot_loadings_height <- function(rows) {
  n = n_distinct(rows$item)
  each = if (any(rows$role == "general")) 0.42 else 0.28
  max(3.4, min(11, 1.5 + n * each + 0.15 * n_distinct(rows$factor)))
}

# Group means on each factor, by estimator. Latent is the headline: larger, and
#   first in every group. dom is a comparison's own frame; a mean the data do
#   not determine has no point and no bar. zero is what 0 stands for (zero_words()).
MEANS_Y_WRAP <- 18L
MEANS_ESTIMATORS <- c("Latent", "Design-based", "Unweighted")

means_facet_cols <- function(n) min(2L, max(1L, as.integer(n)))

plot_group_means <- function(dom, labels = NULL, level_order = NULL, width = FIG_WIDTH_IN,
                             estimator_label = "Design-based", zero = "population average") {
  # Not called est: dom has a column of that name.
  shown_as = replace(MEANS_ESTIMATORS, 2, estimator_label)
  ord = level_order %||% unique(dom$level)
  y_lab = str_wrap(ord[ord %in% dom$level], MEANS_Y_WRAP)
  d = mutate(dom,
    panel = factor(factor_label(factor, labels), unique(factor_label(factor, labels))),
    level = factor(str_wrap(level, MEANS_Y_WRAP), rev(y_lab)),
    series = factor(shown_as[match(estimator, MEANS_ESTIMATORS)], rev(shown_as)))
  ncol = means_facet_cols(nlevels(d$panel))
  dodge = position_dodge(width = 0.65)
  ggplot(filter(d, !undetermined), aes(est, level, colour = series, group = series)) +
    geom_vline(xintercept = 0, colour = WISE_MUTED, linewidth = 0.4) +
    geom_errorbar(aes(xmin = lo, xmax = hi), orientation = "y", width = 0.3, linewidth = 0.7, position = dodge) +
    geom_point(aes(size = series), position = dodge) +
    geom_text(data = filter(d, undetermined), aes(x = 0, label = "not determined"), size = 2.8,
              fontface = "italic", position = dodge, show.legend = FALSE) +
    facet_wrap(~ panel, ncol = ncol, drop = FALSE,
               labeller = label_wrap_gen(width = panel_wrap(y_lab, ncol, width))) +
    scale_y_discrete(drop = FALSE) +
    scale_size_manual(values = set_names(c(3.6, 2, 2), shown_as), guide = "none") +
    wise_colour(name = NULL, limits = shown_as) +
    guides(colour = guide_legend(nrow = legend_rows(shown_as, width))) +
    labs(x = paste0("Distance from the ", zero, ", in standard deviations"), y = NULL,
         caption = fig_caption("Bars are 95 percent intervals. Read the latent means; the other two show what",
                               "the survey design and the scoring do to them.", width = width)) +
    wise_theme() +
    theme(panel.spacing.x = unit(2, "lines"))
}

plot_group_means_height <- function(dom, labels = NULL, width = FIG_WIDTH_IN) {
  f = unique(dom$factor)
  lv = unique(dom$level)
  ncol = means_facet_cols(length(f))
  strip = wrap_lines(factor_label(f, labels), panel_wrap(str_wrap(lv, MEANS_Y_WRAP), ncol, width))
  h = ceiling(length(f) / ncol) * (length(lv) * (0.34 + 0.12 * wrap_lines(lv, MEANS_Y_WRAP)) + 0.45 + 0.26 * strip) + 1.3
  max(3.0, min(11, h))
}

# ---- the model drawn out ----------------------------------------------------

# The fitted model as a path diagram: a node for each factor, a label for each item
#   and a line for each loading, thicker and darker the stronger it is, with the
#   loading written on it. Correlated factors are joined by an arc that carries their
#   correlation. A second-order model has its general factor to the left of the
#   others, joined to each by its loading on it. A bifactor model has the general
#   factor on the left and the narrower factors on the right, the items between.
#   A loading the data do not determine is a thin dashed line with the words on it.
# rows is loading_rows(); links and second are correlation_rows() and
#   second_order_rows(), NULL for a model with no intervals. ink, muted, paper and
#   node are the colours of the words, the arcs, the page and the nodes.
DIAGRAM_GAP <- 0.7      # extra room between one factor's items and the next's

diagram_layout <- function(rows, spec, labels = NULL) {
  bif = identical(spec$type, "bifactor")
  gen = if (spec$type %in% c("second_order", "bifactor")) spec$general
  fac = names(spec$factors)
  home = rows |> filter(role %in% c("factor", "specific")) |> distinct(item, .keep_all = TRUE)
  x_fac = if (bif) 0.93 else if (!is.null(gen)) 0.33 else 0.24
  x_item = if (bif) 0.50 else x_fac + 0.34
  items = distinct(rows, item, question) |>
    mutate(home = home$factor[match(item, home$item)], block = coalesce(match(home, fac), length(fac) + 1L)) |>
    arrange(block) |>
    mutate(y = -(row_number() + DIAGRAM_GAP * (dplyr::dense_rank(block) - 1)),
           text = str_trunc(if_else(is.na(question) | !nzchar(question), item, paste(item, question)), if (bif) 27L else 42L))
  nodes = items |> filter(!is.na(home)) |> group_by(factor = home) |> summarise(y = mean(y), .groups = "drop") |>
    mutate(x = x_fac)
  general = if (!is.null(gen)) tibble(factor = gen, x = if (bif) 0.07 else 0.06,
                                      y = if (bif) mean(items$y) else mean(nodes$y))
  list(items = items, nodes = bind_rows(nodes, general) |> mutate(label = str_wrap(factor_label(factor, labels), 13)),
       bif = bif, gen = gen, x_fac = x_fac, x_item = x_item)
}

plot_diagram <- function(rows, spec, links = NULL, second = NULL, labels = NULL, width = FIG_WIDTH_IN,
                         ink = WISE_INK, muted = WISE_MUTED, paper = "white", node = "#eef0f3") {
  lay = diagram_layout(rows, spec, labels)
  items = lay$items; nodes = lay$nodes; bif = lay$bif; gen = lay$gen
  at = function(f, what) nodes[[what]][match(f, nodes$factor)]
  # Where each loading's line starts and ends. A second-order model's general loadings
  #   on the items are worked out from the others and are not paths of their own.
  pad = 0.035
  edges = rows |>
    filter(!(role == "general" & !bif)) |>
    mutate(y = items$y[match(item, items$item)], ny = at(factor, "y"), nx = at(factor, "x"),
           left = nx < lay$x_item,
           x0 = nx + if_else(left, pad, -pad),
           x1 = if (bif) lay$x_item + if_else(left, -0.16, 0.16) else lay$x_item - 0.02,
           strength = if_else(undetermined, 0, pmin(1, abs(loading))),
           written = if_else(undetermined, "not determined", sprintf("%.2f", loading)),
           series = factor(factor_label(factor, labels), unique(factor_label(c(gen, names(spec$factors)), labels))),
           kind = factor(if_else(undetermined | role == "cross_loading", "other", "own"), c("own", "other")))
  # The general factor's loadings on the others, in a second-order model.
  upper = if (!is.null(gen) && !bif) tibble(factor = names(spec$factors)) |>
    mutate(est = second$estimate[match(factor, second$factor)] %||% NA_real_,
           und = coalesce(second$undetermined[match(factor, second$factor)] %||% NA, FALSE),
           x0 = at(gen, "x") + pad, y0 = at(gen, "y"), x1 = at(factor, "x") - pad, y1 = at(factor, "y"),
           strength = if_else(und | is.na(est), 0, pmin(1, abs(est))),
           written = if_else(und, "not determined", if_else(is.na(est), "", sprintf("%.2f", est))))
  # The correlations between factors, as half ellipses to the left of the nodes: the
  #   further apart two factors are, the further out their arc runs.
  cors = if (NROW(links)) filter(links, kind == "factor_correlation", a %in% nodes$factor, b %in% nodes$factor)
  arcs = if (NROW(cors)) {
    span = max(abs(at(cors$a, "y") - at(cors$b, "y")))
    cors |> mutate(pair = row_number(), ya = at(a, "y"), yb = at(b, "y"),
                   reach = 0.035 + 0.13 * abs(ya - yb) / span,
                   written = if_else(undetermined, "not determined", sprintf("%.2f", estimate)))
  }
  arc_path = if (NROW(arcs)) pmap(arcs[c("pair", "ya", "yb", "reach")], function(pair, ya, yb, reach) {
    t = seq(-pi / 2, pi / 2, length.out = 40)
    tibble(pair = pair, x = lay$x_fac - pad - reach * cos(t), y = (ya + yb) / 2 + abs(ya - yb) / 2 * sin(t))
  }) |> list_rbind()
  shown = levels(droplevels(edges$series))
  words = c(
    "Each line is a loading, written on it: the thicker and darker the line, the more closely the item follows the factor.",
    if (NROW(arcs)) "The arcs are the correlations between factors.",
    if (NROW(upper)) "The lines from the general factor are each factor's loading on it.",
    if (any(edges$role == "cross_loading")) "A dashed line is an item's second loading.",
    if (any(grepl("~~", spec$free %||% character(0), fixed = TRUE))) "Links freed between two items are in the tables, not drawn.")
  ggplot(edges) +
    geom_curve(aes(x = x0, y = ny, xend = x1, yend = y, linewidth = strength, alpha = strength, colour = series, linetype = kind),
               curvature = 0.08, lineend = "round") +
    (if (NROW(upper)) geom_segment(data = upper, aes(x = x0, y = y0, xend = x1, yend = y1, linewidth = strength, alpha = strength),
                                   colour = muted, lineend = "round")) +
    (if (NROW(upper)) geom_label(data = upper, aes(x = (x0 + x1) / 2, y = (y0 + y1) / 2, label = written), size = 2.9, colour = ink,
                                 fill = paper, linewidth = 0, label.padding = unit(1.5, "pt"))) +
    (if (NROW(arcs)) geom_path(data = arc_path, aes(x, y, group = pair), colour = muted, linewidth = 0.45)) +
    (if (NROW(arcs)) geom_label(data = arcs, aes(x = lay$x_fac - pad - reach, y = (ya + yb) / 2, label = written), size = 2.9,
                                colour = ink, fill = paper, linewidth = 0, label.padding = unit(1.5, "pt"))) +
    geom_label(aes(x = x0 + (x1 - x0) * 0.62, y = ny + (y - ny) * 0.62, label = written, colour = series), size = 2.7,
               fill = paper, linewidth = 0, label.padding = unit(1.2, "pt"), show.legend = FALSE) +
    geom_text(data = items, aes(x = lay$x_item, y = y, label = text), hjust = if (bif) 0.5 else 0, size = 3.1, colour = ink) +
    geom_label(data = nodes, aes(x = x, y = y, label = label), size = 3.1, fontface = "bold", colour = ink, fill = node,
               label.r = unit(8, "pt"), label.padding = unit(6, "pt"), lineheight = 0.9) +
    scale_linewidth(range = c(0.3, 2.4), limits = c(0, 1), guide = "none") +
    scale_alpha(range = c(0.35, 0.95), limits = c(0, 1), guide = "none") +
    scale_linetype_manual(values = c(own = "solid", other = "dashed"), guide = "none") +
    wise_colour(name = NULL, limits = shown, guide = "none") +
    scale_x_continuous(limits = c(if (NROW(arcs)) -0.02 else 0, if (bif) 1.0 else 1.12), expand = expansion(0.01)) +
    scale_y_continuous(expand = expansion(add = 0.7)) +
    labs(x = NULL, y = NULL, caption = fig_caption(paste(words, collapse = " "), width = width)) +
    wise_theme() +
    diagram_void()
}

# The diagram has no axes and no grid. Added again after the screen's theme, which
#   would bring them back.
diagram_void <- function()
  theme(axis.text = element_blank(), axis.title = element_blank(), panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(), legend.position = "none")

plot_diagram_height <- function(rows) {
  n = n_distinct(rows$item)
  max(3.4, min(11, 1.3 + 0.36 * n + 0.25 * n_distinct(rows$factor)))
}

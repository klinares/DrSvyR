# ui_workspace.R for DrSvyR
# The four working cards on the Measurement tab -- structure, model, names,
#   compare groups -- below the status strip, each waiting until the one
#   before it is decided. Each decision is a field (R/fields_svymeasurement.R);
#   what an applied one does is in R/apply_svymeasurement.R, and what the chat is told
#   about these cards is meas_card_facts(). The chat fills the fields and the tool
#   shows them for the analyst's Approve; a card's own inputs are drawn only on
#   the hand route (meas_hand_open()), and its results always.
# The cards print what R/model.R and R/results.R return. Nothing is computed here,
#   and a number with an interval is printed from its shown text, which says
#   "not determined" where the data do not settle it.

#   1. The structure editor, as plain functions
#   2. What each card shows, as plain functions of the state
#   3. The page

# ---- 1. the structure editor ---------------------------------------------------
# The editor holds a specification (the engine's, manager/DESIGN.md section 3.1) and
#   draws it as boxes: a name for each factor, and for each item the factor it is
#   on. Factors are numbered in the boxes, so renaming one moves no item. The
#   checks are the field's own (check_model()).

# Where the editor starts: everything on one factor, which favours no structure.
blank_spec <- function(items) list(type = "one", factors = list(f1 = items))

# f1, f2 ...: the first key not in use.
free_key <- function(taken) {
  k = paste0("f", seq_len(length(taken) + 1L))
  setdiff(k, taken)[1]
}

add_factor <- function(spec) {
  spec$factors = c(spec$factors, set_names(list(character(0)), free_key(c(names(spec$factors), spec$general))))
  spec
}

# Removing the last factor leaves its items for the analyst to place.
drop_factor <- function(spec) {
  gone = utils::tail(names(spec$factors), 1L)
  spec$factors = utils::head(spec$factors, -1L)
  fr = parse_free(spec$free)
  spec$free = fr$text[!(fr$op %in% "=~" & fr$lhs %in% gone)]
  spec
}

# The same factors as another type. One factor takes every item; a type that needs
#   more factors than there are gets empty ones to fill. several is the layout the boxes had
#   before they were set to one factor: leaving one factor brings it back, names and all.
retype_spec <- function(spec, type, items, several = NULL) {
  if (spec$type == "one" && type != "one" && !is.null(several) && setequal(intersect(unlist(several$factors), items), unlist(several$factors))) {
    was = parse_free(several$free)
    now = parse_free(spec$free)
    several$free = c(now$text[now$op %in% "~~"], was$text[was$op %in% "=~"])
    spec = several
  }
  spec$type = type
  fr = parse_free(spec$free)
  if (type == "one") {
    spec$factors = set_names(list(items), names(spec$factors)[1])
    spec$free = fr$text[fr$op %in% "~~"]
  }
  spec$general = if (type %in% c("second_order", "bifactor"))
    spec$general %||% setdiff(c("general", "g", "overall"), c(names(spec$factors), items))[1]
  short = c(one = 1L, correlated = 2L, second_order = 3L, bifactor = 2L)[[type]] - length(spec$factors)
  reduce(seq_len(max(0L, short)), function(s, i) add_factor(s), .init = spec)
}

# A second loading is held as "2=~b3", factor by number.
cross_choices <- function(spec, items) {
  k = seq_along(spec$factors)
  g = tidyr::expand_grid(item = items, k = k)
  set_names(paste0(g$k, "=~", g$item), paste0(g$item, " also on factor ", g$k))
}
pair_choices <- function(items) {
  p = t(utils::combn(items, 2))
  set_names(paste(p[, 1], "~~", p[, 2]), paste(p[, 1], "and", p[, 2]))
}

spec_cross <- function(spec) {
  fr = filter(parse_free(spec$free), op %in% "=~")
  paste0(match(fr$lhs, names(spec$factors)), "=~", fr$rhs, recycle0 = TRUE)
}
# The freed pairs as pair_choices() writes them, whichever way round they were given.
spec_pairs <- function(spec, items) {
  fr = filter(parse_free(spec$free), op %in% "~~")
  first = match(fr$lhs, items) <= match(fr$rhs, items)
  paste(if_else(first, fr$lhs, fr$rhs), "~~", if_else(first, fr$rhs, fr$lhs), recycle0 = TRUE)
}

# The boxes. ns is the module's namespace; ks the counts with a usable
#   exploratory solution to start from.
structure_editor <- function(ns, spec, items, dictionary, ks = integer(0)) {
  one = spec$type == "one"
  k = length(spec$factors)
  on = map_int(items, function(it) detect_index(spec$factors, function(f) it %in% f))
  blank = if (spec$type == "bifactor") "General factor only" else "Choose"
  where = set_names(c("", seq_len(k)), c(blank, paste0(seq_len(k), ": ", names(spec$factors))))
  words = c(one = "Every item is on this factor.",
            correlated = "Each item is on one factor, and the factors may go together.",
            second_order = "Each item is on one factor, and the factors are all parts of the general one. At least three factors.",
            bifactor = paste("Every item is on the general factor, and may also be on one narrower factor. With only two narrower",
                             "factors, give one of them four items or leave an item on the general factor only."))
  tags$div(class = "meas-editor",
    if (length(ks)) tags$div(class = "d-flex gap-2 align-items-end flex-wrap mb-2",
      selectInput(ns("ed_start"), "Start from what the search found", selectize = FALSE, width = "260px",
                  selected = if (k %in% ks) k,
                  choices = set_names(ks, paste0(ks, if_else(ks == 1, " factor", " factors")))),
      actionButton(ns("ed_use_start"), "Fill the boxes", class = "btn-sm mb-3")),
    radioButtons(ns("ed_type"), "How the factors relate", choices = set_names(names(CFA_TYPES), CFA_TYPES),
                 selected = spec$type, inline = TRUE),
    tags$p(class = "small text-muted", words[[spec$type]]),
    if (has_general(spec)) textInput(ns("ed_general"), "Short name of the general factor", value = spec$general, width = "260px"),
    tags$div(class = "d-flex gap-2 align-items-end flex-wrap", imap(names(spec$factors), function(nm, i)
      textInput(ns(paste0("ed_key_", i)), paste("Factor", i), value = nm, width = "160px"))),
    tags$p(class = "small text-muted", "One word each: letters, digits and underscores, starting with a letter. The names a reader sees come on card 3."),
    if (!one) tagList(
      tags$div(class = "mb-2", actionButton(ns("ed_add"), "Add a factor", class = "btn-sm"),
               if (k > 2) actionButton(ns("ed_drop"), "Remove the last factor", class = "btn-sm")),
      tags$table(class = "table table-sm meas-items",
        tags$thead(tags$tr(tags$th("Item"), tags$th("Question"), tags$th("Factor"))),
        tags$tbody(imap(items, function(it, j) tags$tr(
          tags$td(it), tags$td(question_of(it, dictionary)),
          tags$td(selectInput(ns(paste0("ed_item_", j)), NULL, where, selected = if (on[j] > 0) on[j] else "",
                              selectize = FALSE, width = "180px"))))))),
    tags$details(open = if (length(spec$free)) NA, class = "ws-ev mb-2", tags$summary("Links beyond the factors (optional)"),
      tags$p(class = "small text-muted", "Add one only for a reason in the questions, such as two with nearly the same wording. ",
             "Each makes the model fit better, whatever it means."),
      selectizeInput(ns("ed_pairs"), "Pairs of items alike for a reason of their own", choices = pair_choices(items),
                     selected = spec_pairs(spec, items), multiple = TRUE, width = "100%"),
      if (!one) selectizeInput(ns("ed_cross"), "Items that also load on a second factor", choices = cross_choices(spec, items),
                               selected = spec_cross(spec), multiple = TRUE, width = "100%")))
}

# What the boxes say, as a specification. get(id) is an input's value; spec is the
#   one the boxes were drawn from, whose type and number of factors they have. A
#   box the page has not sent yet keeps the drawn value.
editor_spec <- function(get, spec, items) {
  k = length(spec$factors)
  keys = map_chr(seq_len(k), function(i) trimws(get(paste0("ed_key_", i)) %||% names(spec$factors)[i]))
  at = map_chr(seq_along(items), function(j) {
    was = detect_index(spec$factors, function(f) items[j] %in% f)
    as.character(get(paste0("ed_item_", j)) %||% if (was > 0) was else "")
  })
  factors = if (spec$type == "one") list(items) else map(seq_len(k), function(i) items[at == i])
  cross = if (spec$type != "one") get("ed_cross")
  pairs = get("ed_pairs")
  i = as.integer(sub("=~.*$", "", cross))
  free = c(pairs, paste(keys[i], "=~", sub("^[0-9]+=~", "", cross), recycle0 = TRUE))
  c(list(type = spec$type, factors = set_names(factors, keys)),
    if (has_general(spec)) list(general = trimws(get("ed_general") %||% spec$general)),
    if (length(free)) list(free = free))
}

# ---- 2. what each card shows ------------------------------------------------------
# Each takes the state (or slots of it) and returns tags. tests/pages_check.R draws
#   the same ones.

# The layout of a card: chart left, findings and decision right, then what needs the
#   whole width, and the evidence underneath behind a disclosure.
ws_card <- function(note, chart, findings, evidence, wide = NULL)
  tagList(note,
          # Side by side only where the page beside the chat has room for both.
          bslib::layout_columns(col_widths = bslib::breakpoints(sm = 12, xxl = c(7, 5)), fill = FALSE, chart, findings),
          wide,
          if (!is.null(evidence)) ws_section("Show the evidence", evidence))

ws_section <- function(title, ..., open = FALSE)
  tags$details(class = "ws-ev", open = if (open) NA, tags$summary(title), ...)

# A missing cell is blank, not NA.
ws_table <- function(df) div(class = "table-responsive",
  HTML(knitr::kable(mutate(df, across(where(anyNA), function(x) coalesce(as.character(x), ""))), format = "html", digits = 3, table.attr = "class='table table-sm'")))
# Pieces of plain text are joined first: as separate children of a tag, each starts on a new
#   line of the page's source, which a browser shows as a space before a comma or a full stop.
ws_small <- function(...) {
  x = list(...)
  tags$p(class = "small text-muted", if (every(x, function(p) is.null(p) || is.character(p) && !inherits(p, "html"))) paste(unlist(x), collapse = "") else x)
}
ws_list <- function(x) if (length(x)) tags$ul(class = "small", map(x, tags$li))

# Counts and indices of a table as text, so a missing one is blank and not NA.
ws_index <- function(df, digits = 3) mutate(df, across(where(is.double), function(x)
  if_else(is.finite(x), formatC(x, format = "f", digits = digits), "")))

# Card 1, right: what the search says.
structure_findings <- function(state) {
  s = state$search
  if (is.null(s)) return(tagList(help_box("search"),
    ws_small("The search starts when you press Approve under the summary of the survey, in the chat.")))
  tagList(tags$h6("What the search found"), ws_list(search_sentences(s)),
          if (length(mw <- merged_words(state$analysis$merged)))
            tagList(tags$h6("Answers counted together"), ws_list(mw)),
          help_box("search"))
}

# Card 1, full width: the solutions side by side.
structure_solutions <- function(state) {
  s = state$search
  if (is.null(s)) return(NULL)
  tagList(tags$h6("Exploratory solutions, one for each number of factors"),
          local({
            t = solution_rows(s)
            said = if ("Note" %in% names(t)) filter(t, nzchar(coalesce(Note, "")))
            tagList(ws_table(ws_index(mutate(select(t, -any_of("Note")), Factors = as.integer(Factors)))),
                    # Under the table: a column of sentences would push the numbers off the page.
                    if (NROW(said)) ws_list(paste0(said$Factors, if_else(said$Factors == 1, " factor: ", " factors: "), said$Note)))
          }),
          ws_small("Every item may load on every factor here. The fit indices nearly always improve as factors are added, so they ",
                   "cannot choose the number. An impossible solution usually means more factors than the items support."))
}

structure_evidence <- function(state) {
  if (is.null(state$search)) return(NULL)
  tagList(structure_exploratory(state),
          tags$h6("The settings of this analysis"), ws_table(config_summary(state, state$cfg)))
}

# The loadings of every exploratory solution, and the structures fitted. The report's too.
structure_exploratory <- function(state) {
  s = state$search
  dict = state$analysis$dictionary
  tagList(
    map(sort(unique(s$loadings$k)), function(k) {
      r = if (NROW(s$correlations)) filter(s$correlations, k == !!k)
      tagList(tags$h6(if (k == 1) "One factor" else paste(k, "factors")), ws_table(exploratory_rows(s, k, dict)),
              if (NROW(r)) ws_small("The factors' correlations: ",
                                    paste0(r$a, " with ", r$b, " ", sprintf("%.2f", r$r), collapse = "; "), "."))
    }),
    ws_small(sprintf(paste("Point estimates, with no intervals. An item loads nowhere when no loading reaches %.2f, cross-loads when",
                           "more than one does, and has low communality when less than %.2f of its variation is explained.",
                           "These lines are conventions of this tool."), CFA_SALIENT, CFA_LOW_H2)),
    if (NROW(state$specs_tried)) tagList(tags$h6("Structures fitted so far"),
      ws_table(transmute(state$specs_tried, Structure = structure, Items = items,
                         Result = case_when(!converged ~ "no solution", !coalesce(identified, TRUE) ~ "not settled by the data", !admissible ~ "impossible", TRUE ~ "fitted"),
                         CFI = cfi, RMSEA = rmsea, SRMR = srmr) |> ws_index())))
}

# A proposed structure in words, with what to know about it.
structure_words <- function(v, items) {
  spec = spec_parts(v)$spec
  tagList(tags$p(class = "small", spec_words(spec)), ws_list(spec_notes(spec, items)))
}

# Card 2, above everything: whether the model can be used, and what to be careful of.
model_top <- function(state) {
  if (is.null(state$model)) return(NULL)
  ck = state$model_check
  cau = model_cautions(state$model, state$measure, ck, state$analysis$merged, factor_labels(state))
  tagList(
    tags$p(tags$strong("Fitted: "), spec_words(state$spec, factor_labels(state))),
    if (!ck$ok) warn_box(tags$strong(paste0("This model cannot be accepted, because ", unacceptable_words(ck), ".")),
                         tags$ul(class = "mb-1", map(c(ck$problems, ck$notes), tags$li)),
                         "It has no intervals. Choose another structure on card 1, or remove an item.")
    else if (length(cau)) warn_box(tags$strong("Read with care"), tags$ul(class = "mb-0", map(cau, tags$li))))
}

model_fit <- function(state) {
  ck = state$model_check
  tagList(tags$h6("How well it fits"), ws_list(fit_sentences(state$model, state$measure, ck)),
          ws_table(select(fit_rows(ck), Measure, Value)))
}

# Card 2, full width: one section for each kind of evidence.
model_sections <- function(state) {
  m = state$model; ms = state$measure; ck = state$model_check
  if (is.null(m)) return(NULL)
  dict = state$analysis$dictionary
  labs = factor_labels(state)
  fl = function(x) factor_label(x, labs)
  L = loading_rows(m, ms, dict)
  tagList(
    ws_section("Loadings", open = TRUE, help_box("diagnostics"),
      ws_table(transmute(L, Factor = fl(factor), Item = item, Question = question,
                         `Loading, with its 95% interval` = paste0(shown, if_else(flagged & !undetermined, " *", "")),
                         Kind = c(factor = "", general = "general", specific = "narrower factor", cross_loading = "second loading")[role])),
      if (any(L$flagged & !L$undetermined)) ws_small("* The estimate is at the end of its range, so its interval may run past what is possible."),
      if (m$spec$type == "second_order") ws_small("The general loadings are what reaches each item from the general factor, through its own factor.")),
    if (!is.null(ms)) model_relations(m, ms, dict, fl),
    ws_section("Fit in detail", ws_table(fit_rows(ck)), ws_small(basis_words(ck))),
    if (!is.null(ms)) model_reliability(ms, m$spec, fl, labs),
    if (!is.null(ms)) model_leftover(ms, design_misses(ck$design_kind)$test),
    if (NROW(ck$mi)) ws_section("What could be added to the model",
      ws_small("A ranking of the links that would improve the fit most, with no cut-off. ", design_misses(ck$design_kind)$ranking, ", and ",
               "something always comes first. Add one only when the questions give a reason."),
      ws_table(suggestion_rows(ck, labs))),
    ws_section("The same factors as other structures", help_box("siblings"),
      ws_table(sibling_rows(ck) |> select(-Note) |> mutate(Current = if_else(Current, "this model", ""),
                                          across(c(Parameters, `Degrees of freedom`), as.integer)) |> ws_index()),
      local({ s = filter(sibling_rows(ck), nzchar(Note)); if (nrow(s)) ws_list(paste0(s$Structure, ": ", s$Note)) })),
    ws_section("The items in order", ws_small("From the item the factors explain most to the one they explain least. Something has to be last."),
      ws_table(item_rows(m, ms, dict) |> transmute(Rank = rank, Item = item, Question = question, Explained = explained_shown,
        `Main loading` = loading_shown, `Pairs left over` = pairs_left_over))),
    if (!is.null(ms)) ws_section("How the intervals were made", help_box("measurement_variance"), ws_table(replicate_rows(ms))))
}

# Correlations of the factors, second-order loadings, and the split of each item's loading.
model_relations <- function(m, ms, dict, fl) {
  cr = correlation_rows(ms)
  so = second_order_rows(ms)
  sl = schmid_leiman_rows(ms, m$spec)
  fc = filter(cr, kind == "factor_correlation")
  rc = filter(cr, kind == "residual_correlation")
  if (!nrow(cr) && !nrow(so)) return(NULL)
  ws_section("How the factors relate", open = TRUE,
    if (nrow(fc)) tagList(ws_table(transmute(fc, Factor = fl(a), With = fl(b), Correlation = shown)),
      ws_small("A correlation close to 1 means the two factors are hard to tell apart as separate things.")),
    if (nrow(so)) tagList(ws_table(transmute(so, Factor = fl(factor), `Loading on the general factor` = shown)),
      ws_small("How closely each factor follows ", fl(so$general[1]), ".")),
    if (!is.null(sl)) tagList(tags$h6("Each item's loading, split in two"),
      ws_table(transmute(sl, Factor = fl(factor), Item = item, Question = question_of(item, dict),
                         `From the general factor` = general, `From its own factor beyond it` = specific))),
    if (nrow(rc)) tagList(tags$h6("Pairs of items linked beyond their factors"),
      ws_table(transmute(rc, Item = a, With = b, Correlation = shown))))
}

MEASURE_NAMES <- c(omega = "omega", omega_h = "omega hierarchical", omega_hs = "omega hierarchical subscale", ecv = "ECV",
                   puc = "PUC", h = "H")

model_reliability <- function(ms, spec, fl, labels = NULL) ws_section("Reliability", open = TRUE,
  ws_table(transmute(reliability_rows(ms), `What it says` = what, For = if_else(score == "total", "All items", fl(score)),
                     `Value, with its 95% interval` = shown, `Known as` = unname(MEASURE_NAMES[measure]))),
  ws_small("For scores made by adding up the answers, from 0 to 1. ",
           if (has_general(spec)) paste("When most of the total score reflects the general factor, report the total. A narrower factor's",
                                        "own score is worth reporting only when enough of it is left beyond the general factor.")),
  if (NROW(ms$reversed)) ws_small(reversed_words(ms$reversed, spec, labels)))

# The pairs the model misses, tested ones that clear the adjustment first.
LEFTOVER_SHOWN <- 12L
model_leftover <- function(ms, test = "the survey's design") {
  r = residual_rows(ms)
  top = slice_head(arrange(r, desc(clear)), n = max(LEFTOVER_SHOWN, sum(r$clear)))
  ws_section("What is left over between items",
    ws_table(transmute(top, Item = item_a, With = item_b,
      `Left over` = if_else(is.finite(lo) & is.finite(hi), paste0(signed2(left_over), " [", signed2(lo), ", ", signed2(hi), "]"), signed2(left_over)),
      `p (adjusted)` = p_words(p_adj), `More or less alike than the model says` = if_else(clear, "yes", ""))),
    if (nrow(top) < nrow(r)) ws_small("The ", nrow(top), " largest of ", nrow(r), " pairs."),
    ws_small("The correlation the model does not account for. Each is tested with ", test, ", and the tests are adjusted ",
             "for the number of pairs. Even a clear one may be too small to matter: read its size."))
}

# Card 3: the items a factor's name has to describe.
name_loadings <- function(L, f) {
  x = arrange(filter(L, factor == f), desc(abs(loading)))
  tags$ul(class = "small", map(seq_len(nrow(x)), function(i)
    tags$li(tags$strong(x$item[i]), paste0(" ", x$question[i], ": ", x$shown[i]))))
}

names_evidence <- function(state) {
  if (is.null(state$coverage)) return(NULL)
  tagList(tags$h6("Who the results rest on"), help_box("coverage"),
          ws_table(transmute(state$coverage, Respondents = group, Interviews = format(n, big.mark = ","), `%` = percent,
                             `Weighted %` = weighted_percent)),
          help_box("scores"))
}

# Card 4: one comparison, read from its entry in state$domains.
MEAS_NO_INVARIANCE <- paste("Whether each question works the same way in every group was not tested. A difference below may be",
                            "about how a group understands a question rather than about what it measures.")

comparison_pairs <- function(e, labs) {
  # An impossible or unsettled model with the groups in it tests nothing: to say that no
  #   difference was found would be a finding it has not made.
  if (!isTRUE(e$latent$admissible))
    return(tagList(tags$h6("Pairs of groups"), tags$p(class = "small", not_tested_words(e))))
  p = pair_table(e, labs)
  hit = filter(p, Resolved == "yes")
  tagList(tags$h6("Pairs found to differ"),
    if (!nrow(hit)) tags$p(class = "small", "None. The data do not tell any two of these groups apart, which is not the same as saying they are alike.")
    else tagList(ws_table(transmute(hit, Factor, Higher, Lower = if_else(Higher == `Group A`, `Group B`, `Group A`),
                                    Difference = sub("^[+-]", "", Difference), `p (adjusted)`)),
                 ws_small("Differences between latent means, in standard deviations. ", nrow(p), if (nrow(p) == 1) " pair was" else " pairs were",
                          " tested, and the tests are adjusted for that. A pair not listed is one the data do not tell apart.")))
}

comparison_evidence <- function(e, labs, dict, dw) ws_section("Show the evidence", comparison_tables(e, labs, dict, dw))

comparison_tables <- function(e, labs, dict, dw) tagList(
  tags$h6("Group means, three ways"),
  ws_table(group_mean_rows(e, labs, dw$estimator_label)),
  ws_small("0 is the ", zero_words(e), " and 1 is one standard deviation ", if (isTRUE(e$centred_on_compared)) "among them" else "in the population",
           ". Unweighted and ", dw$estimator_label,
           " are averages of the respondents' scores, which are pulled toward the average, so they understate differences."),
  tags$h6(if (isTRUE(e$latent$admissible)) "Every pair tested" else "Every pair, none of them tested"), ws_table(select(pair_table(e, labs), -Higher)),
  tags$h6("The strongest item, on the questionnaire's own scale"),
  ws_table(anchor_rows(e, labs, dict)),
  ws_small("A check against the questionnaire: the average answer to the item that follows each factor most closely."),
  tags$h6("The groups"), ws_table(marginal_table(e$marg, e$dom$variable[1])), ws_table(recode_table(e)))

# The fitted model as a path diagram. on_screen: in the page's colours; FALSE draws it
#   on white, for the report. names: the analyst's names for variables (report_names()).
model_diagram <- function(state, on_screen = TRUE, names = NULL) {
  if (is.null(state$model)) return(NULL)
  L = rename_rows(loading_rows(state$model, state$measure, state$analysis$dictionary), names)
  ms = state$measure
  draw = function(...) plot_diagram(L, state$spec, if (!is.null(ms)) correlation_rows(ms), if (!is.null(ms)) second_order_rows(ms),
                                    factor_labels(state), ...)
  g = if (on_screen) screen_figure(draw(ink = APP_PLOT_INK, muted = APP_PLOT_MUTED, paper = APP_PLOT_BG, node = APP_PLOT_GRID)) + diagram_void()
      else draw()
  tags$img(style = "max-width:100%;", alt = "The model as a diagram: each factor, its items and the loadings between them",
           src = plot_data_uri(g, FIG_WIDTH_IN, plot_diagram_height(L), bg = if (on_screen) APP_PLOT_BG else "white"))
}

# on_screen: the figure in the page's colours; FALSE draws it on white, for the report.
comparison_body <- function(state, v, on_screen = TRUE) {
  e = state$domains[[v]]
  labs = factor_labels(state)
  dw = cfg_design_words(state)
  cau = comparison_cautions(e, labs)
  g = plot_group_means(e$dom, labs, e$levels, estimator_label = dw$estimator_label, zero = zero_words(e))
  tagList(
    tags$p(class = "small", tags$em("Hypothesis: "), e$hypothesis),
    tags$img(style = "max-width:100%;", alt = paste("Group means by", e$label), src = plot_data_uri(
      if (on_screen) screen_figure(g) else g,
      FIG_WIDTH_IN, plot_group_means_height(e$dom, labs), bg = if (on_screen) APP_PLOT_BG else "white")),
    if (length(cau)) warn_box(tags$strong("Read with care"), tags$ul(class = "mb-0", map(cau, tags$li))),
    comparison_pairs(e, labs))
}

groups_evidence <- function(state) {
  if (!length(state$domains)) return(NULL)
  dw = cfg_design_words(state)
  ratio = design_width_ratio(domain_rows(state, "dom"))
  tagList(help_box("domains", dw), help_box("resolved", dw), help_box("invariance"), help_box("estimator_gap", dw),
          if (is.finite(ratio)) tags$p(class = "small", sprintf(
            "Across the group means of the scores, %s intervals are typically %.2f times as wide as unweighted ones.", dw$estimator, ratio)),
          ws_small(n_verb(state$domains_examined %||% 0L, "comparison", "comparisons"), " made this session, including any removed."))
}

# Beside a reading written before something it rests on changed (reading_outdated()): the
#   names or the survey details, because a changed comparison takes its reading with it.
READING_OLD <- "Written before the factor names or the survey details changed, so it may not match them."

# Every paragraph a model drafted for the report, with the evidence it was
#   drafted from: the summary, what it does not answer, and each comparison's
#   reading.
prose_items <- function(state) {
  item = function(key, heading, text, evidence)
    if (nzchar(text %||% "")) list(list(key = key, heading = heading, text = text, evidence = evidence))
  doms = imap(state$domain_reads %||% list(), function(r, v) c(
    item(paste0(v, "|finding"), aux_heading(state, v), r$finding, r$evidence),
    item(paste0(v, "|caution"), paste0(aux_heading(state, v), ": what the design changed"), r$caution, r$evidence)))
  c(item("summary", "Summary", state$report_summary, state$report_evidence),
    item("not_answered", "What this does not answer", state$report_not_answered, state$report_evidence),
    unlist(unname(imap(REPORT_BRIEFS, function(title, k)
      item(paste0("brief_", k), paste0("Brief on the first page: ", title), state$report_briefs[[k]], state$report_evidence))), recursive = FALSE),
    unlist(unname(doms), recursive = FALSE))
}

# A recode's before and after, beside its proposal.
recode_evidence <- function(d, map) {
  after = filter(d$values, !nonresponse) |>
    mutate(Becomes = coalesce(unname(map[value]), MEAS_EXCLUDED))
  # A variable cut into bands: one row for each band, with the values it takes as ranges.
  if (d$cut)
    after = summarise(group_by(mutate(after, Becomes = factor(Becomes, unique(Becomes))), Becomes),
                      value = paste(value_ranges(value, d$values$value), collapse = ", "), n = sum(n), weighted = sum(weighted)) |>
      mutate(Becomes = as.character(Becomes))
  ns_n = sum(d$values$n[d$values$nonresponse])
  tagList(
    tags$h6("Before and after"),
    ws_table(transmute(after, Value = value, Interviews = n, `Weighted share` = sprintf("%.1f%%", 100 * weighted), Becomes)),
    if (ns_n > 0) ws_small("Nonresponse values become ", NOT_STATED, " (", n_interviews(ns_n), "). It is shown but not tested."),
    if (anyNA(map)) ws_small("Excluded respondents stay in the design, carried as missing on this variable."))
}

domain_values_table <- function(d) div(style = "max-height: 240px; overflow-y: auto;", ws_table(transmute(d$values,
  Value = value, Interviews = n, `Weighted share` = sprintf("%.1f%%", 100 * weighted),
  Nonresponse = if_else(nonresponse, "yes", ""))))

# The cut points and bands of a map that cuts a variable, for its boxes: a map the chat
#   proposed has none of its own. NULL when its groups are not runs of neighbouring values.
cut_boxes <- function(map, values) {
  code = values$code[match(names(map), values$value)]
  if (anyNA(map) || anyNA(code)) return(NULL)
  r = rle(unname(map[order(code)]))
  if (anyDuplicated(r$values)) return(NULL)
  ends = sort(code)[cumsum(r$lengths)]
  list(breaks = paste(c("-Inf", utils::head(ends, -1L), "Inf"), collapse = ", "), bands = paste(r$values, collapse = ", "))
}

# What a chat draft is for: "name:trust" is list(what = "name", factor = "trust"). The
#   factor is matched to the model's, whatever its capitals; NA when there is none.
draft_target <- function(target, factors = character(0)) {
  t = trimws(as.character(target %||% "")[1])
  key = if (grepl(":", t, fixed = TRUE)) trimws(sub("^[^:]*:", "", t)) else ""
  list(what = tolower(trimws(sub(":.*$", "", t))), factor = factors[match(tolower(key), tolower(factors))])
}
DRAFT_COLUMNS <- c(name = "Label", description = "Description", high = "High_end")
DRAFT_WORDS <- c(name = "Name of", description = "Description of", high = "What a high position means on")

# ---- 3. the page ------------------------------------------------------------------

mod_workspace_ui <- function(id) {
  ns <- NS(id)
  tagList(
    # A click on a card makes it the chat's open card; the chat's point
    #   scrolls to a card, opens its details and marks the rows that start
    #   with the given text.
    tags$script(HTML(paste0("Shiny.addCustomMessageHandler('ws-open', function(m) {
      var c = document.getElementById('meas-card-' + m.card);
      if (!c) return;
      c.querySelectorAll('details').forEach(function(d) { d.open = true; });
      c.scrollIntoView({behavior: 'smooth', block: 'start'});
      document.querySelectorAll('.ws-mark').forEach(function(e) { e.classList.remove('ws-mark'); });
      if (m.row) c.querySelectorAll('tr, li').forEach(function(e) {
        if (e.textContent.trim().toLowerCase().indexOf(m.row.toLowerCase()) === 0) e.classList.add('ws-mark'); });
    });
    // A factor renamed in its box is renamed in every item's menu as it is typed.
    document.addEventListener('input', function(ev) {
      var k = /ed_key_([0-9]+)$/.exec(ev.target.id || '');
      if (!k) return;
      document.querySelectorAll('.meas-items option[value=\"' + k[1] + '\"]').forEach(function(o) {
        o.textContent = k[1] + ': ' + ev.target.value; });
    });
    document.addEventListener('mousedown', function(ev) {
      var c = ev.target.closest('.meas-card');
      if (c) Shiny.setInputValue('", ns("cards"), "', c.dataset.card);
    });"))),
    uiOutput(ns("gate")),
    div(class = "ws-strip",
        uiOutput(ns("strip"), inline = TRUE),
        div(class = "ms-auto", uiOutput(ns("download_before"), inline = TRUE), uiOutput(ns("download"), inline = TRUE))),
    uiOutput(ns("item_names_ui")),
    # Under each card, what it showed before a start over, marked stale, until a new
    #   result replaces it (state$before_restart, R/interview_svymeasurement.R).
    div(class = "ws-cards", map(names(WS_CARD_OF), function(card)
      meas_card_div(card, uiOutput(ns(paste0("card_ui_", WS_CARD_OF[[card]]))),
                    uiOutput(ns(paste0("before_", WS_CARD_OF[[card]])))))))
}

# Each card's body: the outputs the server fills.
ws_card_body <- function(ns, k) switch(k,
  c1 = ws_card(uiOutput(ns("note_c1")), hover_plot(ns("scree"), "340px"), uiOutput(ns("search_ui")),
               uiOutput(ns("search_ev")), wide = tagList(uiOutput(ns("solutions_ui")), uiOutput(ns("structure_ui")))),
  c2 = ws_card(tagList(uiOutput(ns("note_c2")), uiOutput(ns("model_top"))), uiOutput(ns("loadings_box")),
               tagList(uiOutput(ns("fit_ui")), uiOutput(ns("items_ui"))), NULL,
               wide = tagList(uiOutput(ns("diagram_box")), uiOutput(ns("model_sections")))),
  c3 = ws_card(uiOutput(ns("note_c3")), uiOutput(ns("names_plot_box")),
               tagList(uiOutput(ns("names_draft_ui")), uiOutput(ns("names_ui")), uiOutput(ns("class_ui"))), uiOutput(ns("names_ev"))),
  # One below the other: a comparison's figure and tables need the whole width.
  c4 = tags$div(uiOutput(ns("note_c4")), uiOutput(ns("add_ui")), uiOutput(ns("recode_ui")), uiOutput(ns("dom_list")),
               uiOutput(ns("reading_draft_ui")), ws_section("Show the evidence", uiOutput(ns("dom_ev")))))

# A working card's state, from its fields: waiting until its first field's
#   needs are applied; then the shared card_state() over the fields that can
#   be filled. Card 4 adds comparisons one after another, so it stays open.
meas_card_state <- function(state, card) {
  fs = keep(APP_FIELDS, function(f) identical(f$card, card))
  if (!field_needs_met(fs[[1]], state)) return("waiting")
  s = card_state(card, keep(APP_FIELDS, function(f) field_needs_met(f, state)), state)
  if (identical(card, "groups") && identical(s, "confirmed")) "open" else s
}

mod_workspace_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    fns <- NS(SETUP_FIELDS_NS)
    fld <- function(id) field_by_id(APP_FIELDS, id)
    calls0 <- .llm_state$calls   # the counter is per process; this session's share
    keyed <- reactive({ state$key_ok; llm_key_available() })
    # What the boxes for one field depend on. They are drawn again when this changes and not
    #   when another field does, which would empty what is typed in them and not yet used.
    box_key <- function(id, also = function() NULL) settled(function() list(
      slot = field_slot(state, id), stale = field_stale(fld(id), state), met = field_needs_met(fld(id), state),
      hand = meas_hand_open(state), also = also()))
    notify <- function(p) if (length(p)) showNotification(paste(p, collapse = " "), type = "warning", duration = 12)

    output$gate <- renderUI({
      if (is.null(state$cfg))
        tags$p(class = "text-muted", "Approve the design and the battery first, under the summary in the chat; the four cards follow.")
    })

    # ---- cards ----------------------------------------------------------------

    decided <- reactive(c(c1 = !is.null(state$model), c2 = isTRUE(state$items_decided),
                          c3 = !is.null(state$scored), c4 = length(state$domains) > 0))

    # A card that was emptied says so until it can be worked on again: the first two until
    #   they hold a new result, the last two until the step before them is done again.
    refilled <- reactive(c(c1 = !is.null(state$search), c2 = !is.null(state$model),
                           c3 = isTRUE(state$items_decided), c4 = !is.null(state$scored)))

    summary_of <- function(i) {
      d = decided(); k = names(d)[i]
      what = if (i > 1 && !d[[i - 1]]) paste("Waiting on step", i - 1)
      else switch(k,
        c1 = if (d[[1]]) paste0(CFA_TYPES[[state$spec$type]], ": ", paste(names(state$spec$factors), collapse = ", "), ".")
             else if (!is.null(state$search)) "The search has run; choose a structure." else "The search has not run yet.",
        c2 = if (d[[2]]) paste0("Accepted, with ", length(state$cfg$items), " items.")
             else if (isTRUE(state$model_check$ok)) "Accept the model, or remove items."
             else paste0("Cannot be accepted, because ", unacceptable_words(state$model_check), ": choose another structure, or remove an item."),
        c3 = if (d[[3]]) paste0(paste(state$labels$Label, collapse = ", "), ".",
                                if (is.null(field_value(state, "classification"))) " The report's classification is still needed, below the names.")
             else "Name the factors.",
        c4 = if (d[[4]]) paste0(length(state$domains), " compared.") else "Add a variable to compare groups by.")
      cleared = state$ws_cleared[[k]]
      if (!is.null(cleared) && !refilled()[[k]]) paste0(what, " (cleared: ", cleared, ")") else what
    }

    # Redrawn only when the card's state or summary line changes: a redraw
    #   recreates the outputs inside it.
    iwalk(WS_CARD_OF, function(k, card) {
      i = match(card, names(WS_CARD_OF))
      key = settled(function() list(state = meas_card_state(state, card), summary = summary_of(i)))
      output[[paste0("card_ui_", k)]] <- renderUI({
        x = key()
        req(x)
        app_card(MEAS_CARDS[[card]], x$summary, if (x$state != "waiting") ws_card_body(ns, k), x$state)
      })
    })

    # ---- what the cards showed before a start over ---------------------------------
    # Display text only (meas_before_restart()): no computing reads it. A card's stale
    #   panel goes once the card shows a result of its own again.
    replaced <- reactive(c(c1 = !is.null(state$search), c2 = !is.null(state$model),
                           c3 = !is.null(state$scored), c4 = length(state$domains) > 0))
    walk(unname(WS_CARD_OF), function(k) output[[paste0("before_", k)]] <- renderUI({
      b = state$before_restart
      h = b$cards[[k]]
      if (is.null(h) || replaced()[[k]]) return(NULL)
      div(class = "meas-before mb-3",
          warn_box(tags$strong("Stale. "), paste0(MEAS_BEFORE_LINE, " (", b$time, ")")),
          HTML(h))
    }))

    walk(unname(WS_CARD_OF), function(k) output[[paste0("note_", k)]] <- renderUI({
      why = state$ws_cleared[[k]]
      if (!is.null(why) && !refilled()[[k]])
        warn_box(tags$strong("Cleared."), paste0(" This card was emptied because ", why, "."))
    }))

    # ---- the chat's open card, its points and its drafts ------------------------
    # The chat is the shared one, docked on the right (R/chat.R). Its facts are
    #   tool_facts(), for the card last clicked or pointed to.

    observeEvent(input$cards, state$open_card <- input$cards)
    observeEvent(input$doms, state$open_domain <- intersect(input$doms[1], names(state$domains)), ignoreNULL = FALSE)

    observeEvent(state$chat_last, {
      rep = state$chat_last
      if (identical(rep$type, "point"))
        session$sendCustomMessage("ws-open", list(card = as.character(rep$card)[1],
                                                 row = as.character(rep$row %||% "")[1]))
    })

    # A draft for a name, a description, a high end or a reading waits on its card for the
    #   analyst to accept or edit. Accepting puts it in the boxes (a name) or
    #   the reading; nothing is applied until the analyst does that.
    handled <- reactiveVal(NULL)
    draft_now <- reactive({
      rep = state$chat_last
      if (!identical(rep$type, "draft") || identical(rep, handled())) return(NULL)
      t = draft_target(rep$target, if (!is.null(state$spec)) spec_factors(state$spec) else character(0))
      ok = (t$what %in% names(DRAFT_COLUMNS) && !is.na(t$factor) && isTRUE(state$items_decided)) ||
        (t$what == "reading" && length(state$open_domain) > 0)
      if (ok) c(rep, list(t = t, domain = state$open_domain))
    })
    editing <- reactiveVal(FALSE)
    draft_box <- function(dr) div(class = "meas-draft mb-2",
      tags$strong(if (dr$t$what == "reading") paste("Reading of", aux_label(state, dr$domain))
                  else paste(DRAFT_WORDS[[dr$t$what]], dr$t$factor), " (drafted by the chat)"),
      if (editing()) textAreaInput(ns("draft_value"), NULL, dr$value, rows = 3, width = "100%")
      else tags$p(class = "mb-1", dr$value),
      actionButton(ns("draft_accept"), "Accept", class = "btn-sm btn-success"),
      if (!editing()) actionButton(ns("draft_edit"), "Edit", class = "btn-sm"),
      actionButton(ns("draft_drop"), "Dismiss", class = "btn-sm"))
    output$names_draft_ui <- renderUI({ dr = draft_now(); req(dr, dr$t$what != "reading"); draft_box(dr) })
    output$reading_draft_ui <- renderUI({ dr = draft_now(); req(dr, dr$t$what == "reading"); draft_box(dr) })
    observeEvent(input$draft_edit, editing(TRUE))
    observeEvent(input$draft_drop, { handled(state$chat_last); editing(FALSE) })

    observeEvent(input$draft_accept, {
      dr = draft_now()
      req(dr)
      val = trimws(if (editing()) input$draft_value %||% dr$value else dr$value)
      if (dr$t$what == "reading") {
        req(dr$domain %in% names(state$domains))
        reads = state$domain_reads %||% list()
        reads[[dr$domain]] = list(finding = val, caution = reads[[dr$domain]]$caution %||% "",
                                  evidence = paste(chat_system_prompt(), tool_facts(state)), drafted = val,
                                  key = reading_key(state, dr$domain))
        state$domain_reads <- reads
        state$prose_reviewed <- list_modify(state$prose_reviewed %||% list(), !!paste0(dr$domain, "|finding") := FALSE)
      } else place_name_draft(dr, val)
      log_decision(if (dr$t$what == "reading") "recodes" else "labels",
                   paste0("Chat draft accepted (", dr$target, ")"),
                   decision = paste0(if (editing()) "Edited by the analyst: " else "Unchanged: ", val))
      handled(state$chat_last); editing(FALSE)
    })

    # The boxes get val; the draft on record keeps the chat's own words, so an edit counts
    #   as one when the names are settled.
    place_name_draft <- function(dr, val) {
      put = function(tab, x) { tab[[DRAFT_COLUMNS[[dr$t$what]]]][match(dr$t$factor, tab$factor)] = x; tab }
      boxes(put(names_boxes(), val))
      state$names_draft <- list(labels = put(state$names_draft$labels %||% names_blank(), trimws(dr$value)),
                                source = state$names_draft$source %||% "drafted")
    }

    # A name, a description or a high end drafted for an empty box goes straight into it,
    #   so a second draft never replaces a first one still waiting: the boxes are drafts
    #   until Accept the names. A box that already holds words is not overwritten; that
    #   draft waits above the boxes for Accept, Edit or Dismiss.
    observeEvent(draft_now(), {
      dr = draft_now()
      if (dr$t$what == "reading") return()
      b = names_boxes()
      held = b[[DRAFT_COLUMNS[[dr$t$what]]]][match(dr$t$factor, b$factor)]
      if (nzchar(trimws(held %||% ""))) return()
      place_name_draft(dr, trimws(dr$value))
      log_decision("labels", paste0("Chat draft placed in its empty box (", dr$target, ")"),
                   decision = paste0("Unchanged: ", trimws(dr$value)))
      handled(state$chat_last); editing(FALSE)
    })

    # ---- status strip -------------------------------------------------------

    strip_degf <- reactive(design_degf(state$design_dat))   # not rebuilt on every tick
    output$strip <- renderUI({
      req(state$cfg, state$item_frame, state$analysis)
      invalidateLater(4000)
      dw = cfg_design_words(state)
      item = function(k, v) tags$span(tags$strong(k), " ", v, class = "me-3")
      tagList(
        item("File", fs::path_file(state$data_file %||% "")),
        item("Respondents", paste(meas_n(sum(state$analysis$keep)), "in the analysis")),
        item("Design", paste0(dw$name, ", ", n_psus(state$design_dat), " ",
                              dw$units, ", ", strip_degf(), " degrees of freedom, ", dw$estimator)),
        item("Model calls", paste(.llm_state$calls - calls0, "this session")))
    })

    # The report waits for the names' Approve, which holds only while every earlier one
    #   does. A comparison half added does not hold it back (meas_report_ready()).
    report_ok <- reactive(meas_report_ready(state))
    # Kept for a start over, which runs after the approvals are gone (meas_before_restart()).
    observe(state$meas_report_ok <- report_ok())

    # The report from before a start over, as it was built then: a separate file, marked
    #   at its top as earlier and no longer current.
    output$download_before <- renderUI(
      if (!is.null(state$before_restart$report))
        downloadButton(ns("report_before"), "Earlier report (before the restart)", class = "btn-sm btn-outline-secondary me-2"))
    output$report_before <- downloadHandler(
      filename = function() paste0("svymeasurement_earlier_", format(Sys.Date(), "%Y%m%d"), ".html"),
      content = function(file) {
        req(state$before_restart$report)
        fs::file_copy(state$before_restart$report, file, overwrite = TRUE)
      }, contentType = "text/html")
    output$download <- renderUI(
      actionButton(ns("review"), "Download report", class = paste(
        "btn-sm", if (report_ok()) "btn-success" else "btn-secondary disabled")))

    # The analyst's names for the variables, used in the report in place of the file's
    #   (report_names()). The screen keeps the file's names. Drawn again only when the
    #   battery changes, so typing is not lost.
    output$item_names_ui <- renderUI({
      req(state$cfg, state$analysis)
      items = state$cfg$items
      dict = state$analysis$dictionary
      isolate({
        nm = unlist(state$item_names)
        ws_section("Names for the variables in the report",
          ws_small("The report can call each variable something a reader will know, in its text, tables, figures and saved files. ",
                   "Leave a box as it is to keep the name in the survey file. The screen keeps the file's names, and the report ",
                   "lists each new name beside the file's."),
          tags$table(class = "table table-sm", tags$tbody(imap(items, function(it, i) tags$tr(
            tags$td(it), tags$td(class = "small", question_of(it, dict)),
            tags$td(textInput(ns(paste0("item_name_", i)), NULL, value = coalesce(unname(nm[it]) %||% NA_character_, it), width = "100%")))))),
          actionButton(ns("use_item_names"), "Use these names", class = "btn-sm"),
          uiOutput(ns("item_names_note"), inline = TRUE))
      })
    })
    output$item_names_note <- renderUI({
      n = length(report_names(state)); state$item_names
      tags$span(class = "small text-muted ms-2", if (n) paste(n, if (n == 1) "variable is" else "variables are", "renamed in the report.")
                else "No variable is renamed.")
    })
    observeEvent(input$use_item_names, {
      req(state$cfg)
      items = state$cfg$items
      typed = set_names(map_chr(seq_along(items), function(i) trimws(input[[paste0("item_name_", i)]] %||% "")), items)
      why = check_item_names(typed, items)
      if (!is.null(why)) return(showNotification(why, type = "warning", duration = 12))
      new = typed[nzchar(typed) & typed != items]
      state$item_names <- new
      log_decision("labels", "Variables renamed for the report",
                   if (length(new)) paste0(names(new), " is called ", new, collapse = "; ") else "Every variable keeps its name in the file.")
      showNotification(if (length(new)) paste(length(new), if (length(new) == 1) "variable is" else "variables are", "renamed in the report.")
                       else "Every variable keeps its name in the file.", duration = 6)
    })

    # The one thing that leaves the session. Download opens a review of every
    #   paragraph a model drafted: with a key, any comparison not read yet is read
    #   and the summary written first, then each paragraph is shown, editable, and
    #   number-checked when saved. What the analyst has not confirmed is marked in the
    #   report. The summary is written again when the request it was written from would
    #   now be another one (summary_outdated()); until then an out-of-date one is taken out,
    #   and an out-of-date reading has to be reviewed again.
    draft_prose <- function() {
      if (summary_outdated(state)) clear_summary(state)
      old = keep(names(state$domain_reads), function(v) reading_outdated(state, v))
      if (length(old)) state$prose_reviewed <- list_assign(state$prose_reviewed %||% list(),
        !!!set_names(rep(list(FALSE), 2 * length(old)), c(paste0(old, "|finding"), paste0(old, "|caution"))))
      if (!keyed()) return()
      unread = setdiff(names(state$domains), names(state$domain_reads))
      if (length(unread)) withProgress(message = "Reading the comparisons", value = 0.2, walk(unread, read_one))
      # Comparisons made and none read: the readings failed, and a summary would have nothing of them.
      if (length(state$domains) && !length(state$domain_reads)) return()
      if (!is.null(state$report_summary) && !summary_outdated(state)) return()
      prompt = prompt_report_summary(state)
      s = try(withProgress(message = "Writing the summary", value = 0.6,
                           llm_write(prompt, SUMMARY_FIELDS, max_tokens = SUMMARY_MAX_TOKENS)), silent = TRUE)
      if (wise_failed(s, "Summary skipped: ")) return()
      state$report_summary <- s$summary
      state$report_not_answered <- s$not_answered
      state$report_briefs <- set_names(map(names(REPORT_BRIEFS), function(k) s[[paste0("brief_", k)]] %||% ""), names(REPORT_BRIEFS))
      state$report_evidence <- paste(ai_reflexes_prompt(), prompt)
      state$report_summary_for <- summary_key(state)
      state$prose_reviewed <- list_modify(state$prose_reviewed %||% list(), summary = FALSE, not_answered = FALSE,
                                          !!!set_names(rep(list(FALSE), length(REPORT_BRIEFS)), paste0("brief_", names(REPORT_BRIEFS))))
    }

    prose_checks <- reactiveVal(NULL)

    observeEvent(input$review, {
      req(state$scored, report_ok())
      draft_prose()
      items = prose_items(state)
      old = keep(names(state$domain_reads), function(v) reading_outdated(state, v))
      prose_checks(NULL)
      adding = state$domain_draft$variable
      showModal(modalDialog(
        title = if (length(items)) "Review the drafted text" else "Download the report", size = "l", easyClose = TRUE,
        if (!length(items))
          tags$p("Nothing in this report was drafted by AI, so there is nothing to review.")
        else tagList(
          tags$p(class = "small", "Each paragraph was drafted by AI. Edit it if it needs it ",
                 "and tick Reviewed. The tool checks every number in it against the figures it ",
                 "was drafted from. A paragraph not reviewed, or whose numbers fail, is ",
                 "marked \u201cdrafted by AI, not reviewed\u201d in the report."),
          if (length(old)) warn_box("Written before the factor names or the survey details changed, so it may not match them: ",
                                    paste0(paste(map_chr(old, function(v) aux_label(state, v)), collapse = ", "), "."),
                                    "Edit it here, or write it again on card 4."),
          imap(items, function(it, i) div(class = "border-top pt-2",
            tags$h6(it$heading),
            textAreaInput(ns(paste0("prose_", i)), NULL, it$text, rows = 4, width = "100%"),
            checkboxInput(ns(paste0("ok_", i)), "Reviewed", isTRUE(state$prose_reviewed[[it$key]])))),
          uiOutput(ns("prose_out"))),
        if (!is.null(adding)) tags$p(class = "small", "The comparison by ", adding, " is not finished, so it is not in this report."),
        footer = tagList(modalButton("Close"),
                         if (length(items)) actionButton(ns("check_prose"), "Save and check"),
                         downloadButton(ns("report"), "Download report", class = "btn-success"))))
    })

    # The edits are saved into state; reviewed only if ticked and every number
    #   is in the figures. Returns the problems found.
    save_prose <- function() {
      items = prose_items(state)
      rev = state$prose_reviewed %||% list()
      probs = imap(items, function(it, i) {
        txt = input[[paste0("prose_", i)]] %||% it$text
        bad = unknown_numbers(txt, it$evidence %||% "")
        set_prose(it$key, txt)
        rev[[it$key]] <<- isTRUE(input[[paste0("ok_", i)]]) && !length(bad)
        if (length(bad)) paste0(it$heading, ": not in the figures it was drafted from: ", paste(bad, collapse = ", "))
      })
      state$prose_reviewed <- rev
      # A reading the analyst has now reviewed is confirmed against today's names and details.
      walk(keep(names(state$domain_reads), function(v) isTRUE(rev[[paste0(v, "|finding")]]) && reading_outdated(state, v)),
           function(v) { reads = state$domain_reads; reads[[v]]$key = reading_key(state, v); state$domain_reads <- reads })
      unlist(probs)
    }

    set_prose <- function(key, txt) {
      if (key == "summary") return(state$report_summary <- txt)
      if (key == "not_answered") return(state$report_not_answered <- txt)
      if (startsWith(key, "brief_")) {
        briefs = state$report_briefs %||% list()
        briefs[[sub("^brief_", "", key)]] = txt
        return(state$report_briefs <- briefs)
      }
      v = sub("[|].*$", "", key)
      reads = state$domain_reads
      reads[[v]][[sub("^.*[|]", "", key)]] = txt
      state$domain_reads <- reads
    }

    observeEvent(input$check_prose, prose_checks(list(save_prose())))

    output$prose_out <- renderUI({
      r = prose_checks()
      req(r)
      if (!length(r[[1]])) tags$p(class = "text-success", "Saved. Every number is in the figures.")
      else warn_box(tags$strong("Saved, but these are not marked reviewed:"), tags$ul(map(r[[1]], tags$li)))
    })

    output$report <- downloadHandler(
      filename = function() paste0("svymeasurement_", fs::path_ext_remove(fs::path_file(
        state$data_file %||% "survey")), "_", format(Sys.Date(), "%Y%m%d"), ".html"),
      content = function(file) {
        req(state$scored, report_ok())
        save_prose()
        path = build_report_html(state, current_prose(state, "report_summary"), current_prose(state, "report_not_answered"), meas_classification(state))
        if (!is.null(state$before_restart$report))
          meas_mark_report(path, paste0("An earlier report, from before you started over (", state$before_restart$time,
                                        "), is a separate download beside this one: Earlier report, on the strip."))
        n_rev = sum(unlist(state$prose_reviewed %||% list()))
        log_decision("labels", "Report downloaded",
                     decision = paste0(n_verb(length(state$domains), "comparison", "comparisons"), " in the report; ",
                                       n_verb(length(prose_items(state)), "drafted paragraph", "drafted paragraphs"), ", ",
                                       n_rev, " reviewed by the analyst."))
        fs::file_copy(path, file, overwrite = TRUE)
      }, contentType = "text/html")

    # A chart and the label at the pointer: g(width) is the ggplot for a figure that many
    #   inches wide (its caption and legend wrap to it), label turns
    #   the nearest row of its data into text. Every chart is a PNG, drawn in
    #   the app's theme (screen_figure()); the report draws its own on white.
    hover_chart <- function(name, g, label) {
      # Read first: inside screen_figure()'s map(), a figure that waits would be an error.
      wide = reactive({
        w = session$clientData[[paste0("output_", ns(name), "_width")]]
        if (is.null(w) || w <= 0) FIG_WIDTH_IN else w / 96
      })
      drawn = reactive(g(wide()))
      output[[name]] <- renderPlot({ p = drawn(); screen_figure(p) }, bg = APP_PLOT_BG, res = 96)
      output[[paste0(name, "_tip")]] <- renderUI(
        hover_tip(input[[paste0(name, "_hover")]], drawn()$data, label))
    }
    loading_label <- function(r) paste0(r$item, " (", r$question, "), ", tolower(as.character(r$series)), ": ", r$shown)

    # ---- card 1: structure ---------------------------------------------------
    # The search starts on the survey's Approve, in the chat (meas_approved()). The
    #   structure is proposed by the chat or from the boxes here, and fitted by
    #   the structure's Approve.

    hover_chart("scree", function(w) { req(state$search); results_shown(state); plot_scree(state$search, w) }, function(r)
      sprintf("Factor %d: %.2f [%.2f, %.2f]; random answers %s", as.integer(r$factor), r$eigenvalue, r$lo, r$hi,
              if (is.finite(r$random_95)) sprintf("%.2f", r$random_95) else "not available"))
    output$search_ui <- renderUI({ req(state$cfg); structure_findings(state) })
    output$solutions_ui <- renderUI({ req(state$search); structure_solutions(state) })
    output$search_ev <- renderUI({ req(state$search, state$cfg); structure_evidence(state) })

    # The boxes: the specification they were drawn from, and a count that makes every
    #   filling a new one, so the same structure filled twice still redraws them.
    #   several is the layout with more than one factor, kept while the boxes are set to one.
    ed <- reactiveVal(list(spec = NULL, n = 0L, several = NULL))
    ed_fill <- function(spec, several = NULL) ed(list(spec = spec, n = isolate(ed()$n) + 1L, several = several))
    ed_now <- function() ed()$spec %||% blank_spec(state$cfg$items)
    ed_read <- function() editor_spec(function(id) input[[id]], ed_now(), state$cfg$items)
    ed_failed <- reactiveVal(NULL)

    # A structure set anywhere (the chat, or here) fills the boxes; a new search empties them.
    observeEvent(field_slot(state, "model")$value, {
      ed_failed(NULL)
      spec = spec_parts(field_slot(state, "model")$value)$spec
      ed_fill(spec, if (spec$type == "one") ed()$several)
    })
    observeEvent(state$search_key, if (is.null(field_slot(state, "model")$value)) { ed_failed(NULL); ed_fill(NULL) },
                 ignoreNULL = FALSE, ignoreInit = TRUE)

    observeEvent(input$ed_use_start, {
      req(state$search, input$ed_start)
      s = wise_try(suggest_spec(state$search, as.integer(input$ed_start)), "Starting from this solution")
      if (wise_failed(s)) return()
      if (!is.null(attr(s, "note"))) showNotification(attr(s, "note"), duration = 12)
      ed_failed(NULL)
      ed_fill(s)
    })
    observeEvent(input$ed_type, {
      req(state$cfg)
      if (identical(input$ed_type, ed_now()$type)) return()
      now = ed_read()
      ed_failed(NULL)
      ed_fill(retype_spec(now, input$ed_type, state$cfg$items, ed()$several),
              if (input$ed_type == "one") now)
    }, ignoreInit = TRUE)
    # A refusal is of the boxes as they were: it goes once one of them is changed. Before
    #   ed_check's own observer, so a change and a press that arrive together end in the new answer.
    observeEvent(lapply(c("ed_general", "ed_pairs", "ed_cross", paste0("ed_key_", seq_len(MEAS_MAX_K)),
                          paste0("ed_item_", seq_along(state$cfg$items))), function(id) input[[id]]),
                 if (length(ed_failed())) ed_failed(NULL), ignoreInit = TRUE, priority = 1)
    observeEvent(input$ed_add, { req(state$cfg); ed_fill(add_factor(ed_read())) })
    observeEvent(input$ed_drop, { req(state$cfg, length(ed_now()$factors) > 2); ed_fill(drop_factor(ed_read())) })
    observeEvent(input$ed_check, {
      req(state$search)
      ed_failed(field_set(state, APP_FIELDS, "model", spec_value(ed_read()), by = "analyst"))
    })
    output$ed_failed <- renderUI(if (length(ed_failed()))
      warn_box(tags$strong("This structure was refused:"), tags$ul(class = "mb-0", map(ed_failed(), tags$li))))

    structure_key <- settled(function() list(hand = meas_hand_open(state), search = state$search_key, items = state$cfg$items,
                                             slot = field_slot(state, "model"), boxes = ed()))
    output$structure_ui <- renderUI({
      k = structure_key()
      req(k, k$search, k$items)
      isolate({
        v = k$slot$value
        if (!k$hand) return(tagList(tags$h6("The structure"),
          if (is.null(v)) ws_small("None yet. The chat proposes one with you; to set it yourself, choose Fill in by hand above the cards.")
          else structure_words(v, k$items)))
        sol = solution_rows(state$search)
        tagList(tags$h6("The structure"),
          meas_field_ui(fns, fld("model"), state,
            evidence = if (identical(k$slot$status, "proposed")) structure_words(v, k$items),
            control = tagList(
              help_box("structure_choice"),
              structure_editor(ns, ed_now(), k$items, state$analysis$dictionary, sol$Factors[sol$Solution == "found"]),
              uiOutput(ns("ed_failed")),
              if (identical(k$slot$status, "confirmed")) ws_small(MEAS_WITHDRAW_NOTE),
              actionButton(ns("ed_check"), "Check and propose this structure", class = "btn-primary mb-2"))))
      })
    })

    # ---- card 2: model ------------------------------------------------------
    # keep_items: every item accepts the model; fewer, with a reason, is the one
    #   return to the search.

    model_loadings <- reactive({
      req(state$model)
      loading_rows(state$model, state$measure, state$analysis$dictionary)
    })
    # A chart whose height follows the number of items.
    loadings_box <- function(name) renderUI(
      hover_plot(ns(name), paste0(round(96 * plot_loadings_height(model_loadings())), "px")))
    output$loadings_box <- loadings_box("loadings")
    hover_chart("loadings", function(w) plot_loadings(model_loadings(), factor_labels(state), w, ink = APP_PLOT_INK), loading_label)

    output$model_top <- renderUI({ req(state$model); model_top(state) })
    output$fit_ui <- renderUI({ req(state$model); model_fit(state) })
    output$model_sections <- renderUI({ req(state$model); model_sections(state) })
    output$diagram_box <- renderUI({
      req(state$model)
      ws_section("The model as a diagram", open = TRUE, model_diagram(state))
    })

    items_key <- box_key("keep_items", function() list(!is.null(state$model), state$model_key, state$model_check$ok,
                                                       state$cfg$items, state$items_decided, iteration_count(state)))
    output$items_ui <- renderUI({
      req(items_key()$also[[1]])
      isolate({
        used = iteration_count(state)
        s = field_slot(state, "keep_items")
        items = state$cfg$items
        kept = if (!is.null(s$value)) as.character(unlist(s$value)) else items
        drop = setdiff(items, kept)
        ok = isTRUE(state$model_check$ok)
        if (!meas_hand_open(state))
          return(if (isTRUE(state$items_decided)) tags$p(class = "text-success", "Accepted, with ", length(items), " items."))
        tagList(tags$hr(), meas_field_ui(fns, fld("keep_items"), state,
          evidence = if (identical(s$status, "proposed"))
            tags$p(class = "small", if (length(drop))
              paste0("Removes ", paste(drop, collapse = ", "), " and rebuilds the battery: the search, the ",
                     "structure and everything after it are cleared, and you begin again on card 1.")
              else "Keeps every item: the model is accepted and the names come next."),
          control = tagList(
            help_box("refit"),
            if (ok) actionButton(ns("keep"), "Keep every item and accept the model", class = "btn-primary mb-3"),
            if (used < MEAS_MAX_DROPS) tagList(
              checkboxGroupInput(ns("keep_items"), "Items to keep", choices = items, selected = kept, inline = TRUE),
              textInput(ns("why"), "Why remove the others (one line, logged)",
                        value = format_value(field_value(state, "drop_reason")), width = "100%"),
              actionButton(ns("refit"), "Remove the unticked items"))
            else ws_small("The one round of removal has been used."))))
      })
    })

    observeEvent(input$refit, {
      req(state$model, iteration_count(state) < MEAS_MAX_DROPS)
      drop = setdiff(state$cfg$items, input$keep_items)
      why = trimws(input$why %||% "")
      if (!length(drop) || !nzchar(why))
        return(showNotification("Untick at least one item and give a one-line reason.", type = "warning"))
      p = field_set(state, APP_FIELDS, "drop_reason", why, by = "analyst")
      if (!length(p)) p = field_set(state, APP_FIELDS, "keep_items", input$keep_items, by = "analyst")
      notify(p)
    })

    observeEvent(input$keep, {
      req(state$model)
      notify(field_set(state, APP_FIELDS, "keep_items", state$cfg$items, by = "analyst"))
    })

    # ---- card 3: names ------------------------------------------------------
    # The boxes hold a draft (drafted, saved, or a chat draft accepted) or the names
    #   applied; Accept the names sets the names field, which is applied at once
    #   and scores the respondents the first time. state$names_draft is the draft as
    #   it was written, which apply_names() compares with what is accepted.

    boxes <- reactiveVal(NULL)
    names_blank <- function() {
      f = spec_factors(state$spec)
      tibble(factor = f, Label = "", Description = "", High_end = "")
    }

    # Names saved for this model come back into the boxes. Edited ones are the
    #   analyst's; the others are still drafts.
    observeEvent(state$model_key, {
      boxes(NULL)
      if (is.null(state$model_key)) return()
      state$names_draft <- NULL
      saved = try(read_labels(state$model_key, spec_factors(state$spec)), silent = TRUE)
      if (inherits(saved, "try-error") || is.null(saved)) return()
      lab = select(saved, factor, Label, Description, High_end)
      mine = isTRUE(as.logical(saved$analyst_edited[1]))
      state$names_draft <- list(labels = lab, source = if (mine) "analyst" else "saved")
      boxes(lab)
    }, ignoreNULL = FALSE, ignoreInit = TRUE)
    observeEvent(state$labels, boxes(state$labels))

    # What the boxes hold now: typed edits, else what filled them.
    names_boxes <- function() {
      base = boxes() %||% names_blank()
      cur = function(id, col) map_chr(seq_len(nrow(base)), function(i) trimws(input[[paste0(id, i)]] %||% base[[col]][i]))
      mutate(base, Label = cur("lab_", "Label"), Description = cur("desc_", "Description"), High_end = cur("high_", "High_end"))
    }
    # The names in the boxes by factor key, for the chart: the key where there is none.
    box_labels <- reactive({
      b = boxes() %||% names_blank()
      set_names(if_else(nzchar(b$Label), b$Label, b$factor), b$factor)
    })

    output$names_plot_box <- loadings_box("names_plot")
    hover_chart("names_plot", function(w) plot_loadings(model_loadings(), box_labels(), w, ink = APP_PLOT_INK), loading_label)

    names_key <- box_key("names", function() list(isTRUE(state$items_decided) && !is.null(state$measure), state$model_key, keyed()))
    output$names_ui <- renderUI({
      req(names_key()$also[[1]])
      boxes()
      isolate({
        lab = boxes() %||% names_blank()
        L = model_loadings()
        # The names are the analyst's own words (an own box): their boxes are always on the card,
        #   filled with the chat's drafts, and Accept the names sets them.
        meas_field_ui(fns, fld("names"), state, control = tagList(
          help_box("labels"),
          if (keyed()) actionButton(ns("draft"), "Draft the names", class = "mb-2"),
          map(seq_len(nrow(lab)), function(i) div(class = "border-top pt-2",
            tags$h6(lab$factor[i]),
            textInput(ns(paste0("lab_", i)), "Name", value = lab$Label[i], width = "100%"),
            textAreaInput(ns(paste0("desc_", i)), "Description", value = lab$Description[i], rows = 2, width = "100%"),
            textInput(ns(paste0("high_", i)), "What a high position means", value = lab$High_end[i], width = "100%"),
            name_loadings(L, lab$factor[i]))),
          help_box("labels_check"),
          actionButton(ns("accept"), "Accept the names", class = "btn-primary")))
      })
    })

    # The report's classification is asked for once the names are in, so its box is here. It
    #   starts with the office's marking: one press keeps it.
    class_key <- box_key("classification", function() isTRUE(state$items_decided) && !is.null(state$measure))
    output$class_ui <- renderUI({
      req(class_key()$also, class_key()$hand)
      isolate({
        f = fld("classification")
        v = field_slot(state, "classification")$value
        tagList(tags$hr(), if (is.null(v)) ws_small("Needed before the names can be approved and the report made."),
          meas_field_ui(fns, f, state, control = tagList(
            textInput(fns("in_classification"), f$label, value = format_value(v %||% APP_CLASSIFICATION), width = "100%"),
            actionButton(fns("use_classification"), "Use this value", class = "btn-sm mb-1"))))
      })
    })

    observeEvent(input$draft, {
      req(state$model, state$items_decided)
      res = wise_try(with_bar("Drafting the names", function(tick) draft_names(state, tick)), "Drafting the names")
      if (wise_failed(res)) return()
      state$names_draft <- list(labels = res, source = "drafted")
      boxes(res)
      write_labels(res, state$model_key, edited = FALSE, source = "drafted")
    })

    observeEvent(input$accept, {
      req(state$measure, state$items_decided)
      b = names_boxes()
      p = field_set(state, APP_FIELDS, "names", names_value(b), by = "analyst")
      notify(p)
      if (!length(p)) boxes(b)
    })

    output$names_ev <- renderUI({ req(state$coverage); names_evidence(state) })

    # ---- card 4: compare groups ---------------------------------------------
    # domain and hypothesis are set by Add; the recode is proposed from the
    #   boxes (or by the chat, or by Suggest), checked by the tool on the replicates,
    #   and applied by Approve, which adds the comparison to the list and empties
    #   the three fields for the next one.

    output$add_ui <- renderUI({
      req(state$scored, state$codebook)
      d = state$domain_draft
      # Shown however the variable was chosen: until a comparison is computed it can be let go.
      cancel = if (!is.null(field_value(state, "domain")))
        actionButton(ns("cancel_add"), "Cancel, and choose another variable", class = "btn-sm mb-2")
      if (!is.null(d))
        return(tagList(tags$p(class = "small", "Adding ", tags$strong(d$variable, .noWS = "after"), ". ", tags$em("Hypothesis: "), d$hypothesis), cancel))
      if (!meas_hand_open(state))
        return(if (!is.null(cancel)) cancel else ws_small("Name a variable to compare by in the chat, or choose Fill in by hand above the cards."))
      cb = filter(state$codebook, variable %in% field_choices(fld("domain"), state))
      tagList(
        selectizeInput(ns("var"), "Variable to compare by", width = "100%",
                       choices = set_names(c("", cb$variable), c("", paste0(cb$variable, " \u2014 ", coalesce(cb$label, "")))),
                       selected = field_slot(state, "domain")$value %||% "",
                       options = list(placeholder = "Choose a variable: type part of its name or label")),
        help_box("hypothesis"),
        textInput(ns("hyp"), "Hypothesis", value = format_value(field_slot(state, "hypothesis")$value), width = "100%"),
        actionButton(ns("add"), "Add"), cancel)
    })
    observeEvent(input$cancel_add, cancel_domain(state))

    observeEvent(input$add, {
      req(state$scored)
      if (!nzchar(input$var %||% "")) return(showNotification("Choose a variable first.", type = "warning"))
      hyp = trimws(input$hyp %||% "")
      if (!nzchar(hyp)) return(showNotification("Write the hypothesis first; it is logged.", type = "warning"))
      p = field_set(state, APP_FIELDS, "domain", input$var, by = "analyst")
      if (!length(p)) p = field_set(state, APP_FIELDS, "hypothesis", hyp, by = "analyst")
      notify(p)
    })

    # What the boxes say, as a recode field value.
    boxes_value <- function() {
      d = state$domain_draft
      sub = filter(d$values, !nonresponse)
      meta = list(.label = trimws(input$dom_label %||% d$label), .ordered = if (isTRUE(input$ordered)) "yes" else "no")
      if (d$cut) {
        # cut_problems() has passed them.
        m = cut_map(state$raw[[d$variable]], as.numeric(typed_list(input$breaks)), typed_list(input$bands), meas_na(state))
        return(c(as.list(m), meta))
      }
      # An excluded value is MEAS_EXCLUDED, never a blank box.
      c(set_names(map(seq_len(nrow(sub)), function(i)
          if (isTRUE(input[[paste0("excl_", i)]])) MEAS_EXCLUDED else input[[paste0("map_", i)]] %||% ""),
        sub$value), meta)
    }

    check_failed <- reactiveVal(NULL)
    # What the analyst typed when they last pressed Check: the boxes are drawn from it after
    #   a proposal, which holds each value's group but not the cut points it came from.
    recode_typed <- reactiveVal(NULL)
    recode_ids <- function(d) c("dom_label", "ordered", "breaks", "bands", paste0(rep(c("map_", "excl_"), each = nrow(d$values)), seq_len(nrow(d$values))))
    observeEvent(state$domain_draft, { check_failed(NULL); recode_typed(NULL) }, ignoreNULL = FALSE)
    # A refusal goes once a box is changed, as on card 1.
    observeEvent({ d = state$domain_draft; if (!is.null(d)) lapply(recode_ids(d), function(id) input[[id]]) },
                 if (length(check_failed())) check_failed(NULL), ignoreInit = TRUE, priority = 1)
    # An output of its own: a refusal must not redraw the boxes.
    output$recode_failed <- renderUI(if (length(check_failed()))
      warn_box(tags$strong("This recode was refused:"), tags$ul(class = "mb-0", map(check_failed(), tags$li))))

    recode_key <- box_key("recode", function() state$domain_draft)
    output$recode_ui <- renderUI({
      d = recode_key()$also
      req(d)
      isolate({
        s = field_slot(state, "recode")
        cur = if (!is.null(s$value)) recode_parts(s$value, d)
        sub = filter(d$values, !nonresponse)
        typed = if (!identical(s$by, "chat")) isolate(recode_typed())
        cuts = if (d$cut && !is.null(cur)) cut_boxes(cur$map, d$values)
        head = tagList(tags$hr(), tags$h6(d$variable, " \u2014 ", d$label), domain_values_table(d))
        if (!meas_hand_open(state)) return(head)
        meas_field_ui(fns, fld("recode"), state,
          evidence = if (identical(s$status, "proposed")) recode_evidence(d, cur$map),
          control = tagList(
            head,
            textInput(ns("dom_label"), "Name in the report",
                      value = typed$dom_label %||% if (nzchar(cur$label %||% "")) cur$label else d$label, width = "100%"),
            help_box("recode"),
            if (d$cut) tagList(
              help_box("recode_cut"),
              textInput(ns("breaks"), "Cut points", value = typed$breaks %||% cuts$breaks %||% "", placeholder = "-Inf, 29, 44, 59, Inf", width = "100%"),
              textInput(ns("bands"), "Band names, one fewer than the cut points", value = typed$bands %||% cuts$bands %||% "",
                        placeholder = "Under 30, 30 to 44, 45 to 59, 60 and over", width = "100%"))
            else tagList(
              checkboxInput(ns("ordered"), "The values are in order: merge only neighbours", typed$ordered %||% isTRUE(cur$ordered)),
              # A proposal that passed the checks fills the boxes.
              map(seq_len(nrow(sub)), function(i) {
                f = if (is.null(cur)) sub$value[i] else unname(cur$map[sub$value[i]])
                div(textInput(ns(paste0("map_", i)), sub$value[i], value = typed[[paste0("map_", i)]] %||% coalesce(f, sub$value[i]), width = "100%"),
                    checkboxInput(ns(paste0("excl_", i)), "Exclude from this comparison",
                                  typed[[paste0("excl_", i)]] %||% (!is.null(cur) && is.na(f))))
              }),
              if (keyed()) actionButton(ns("suggest"), "Suggest groupings")),
            uiOutput(ns("recode_failed")),
            actionButton(ns("check"), "Check and propose this recode", class = "btn-primary")))
      })
    })

    observeEvent(input$check, {
      d = state$domain_draft
      req(d)
      bad = if (d$cut) cut_problems(input$breaks, input$bands, d$values$code[!d$values$nonresponse])
      if (length(bad)) return(check_failed(bad))
      ids = recode_ids(d)
      recode_typed(compact(set_names(lapply(ids, function(id) input[[id]]), ids)))
      check_failed(field_set(state, APP_FIELDS, "recode", boxes_value(), by = "analyst"))
    })

    # One call, and if the map fails the checks, one more with the failures. A
    #   passing map is proposed for the analyst to approve, as the model's.
    observeEvent(input$suggest, {
      d = state$domain_draft
      req(d, !d$cut)
      sub = filter(d$values, !nonresponse)
      meta = list(.label = trimws(input$dom_label %||% d$label), .ordered = if (isTRUE(input$ordered)) "yes" else "no")
      ask = function(failures) {
        res = meas_llm_json(prompt_demo_grouping(d$variable, d$label, sub, state$context %||% "",
                                                 isTRUE(input$ordered), failures),
                            role = "pm", system_prompt = ai_persona(), validate = validate_fields("groups"))
        c(set_names(map(res$groups, function(g) as.character(g$group %||% "")),
                    map_chr(res$groups, function(g) as.character(g$source %||% ""))), meta)
      }
      res = try(withProgress(message = "Asking", value = 0.4, {
        m = ask(NULL)
        f = check_recode(m, state)
        if (length(f)) { m = ask(f); f = check_recode(m, state) }
        list(map = m, failed = f)
      }), silent = TRUE)
      if (wise_failed(res)) return()
      check_failed(res$failed)
      if (!length(res$failed)) notify(field_set(state, APP_FIELDS, "recode", res$map, by = "chat"))
    })

    read_one <- function(v) {
      res = try(read_domain(state, v), silent = TRUE)
      if (wise_failed(res, paste0(v, ": "))) return()
      reads = state$domain_reads %||% list()
      reads[[v]] = res
      state$domain_reads <- reads
      rev = state$prose_reviewed %||% list()
      rev[paste0(v, c("|finding", "|caution"))] = list(FALSE)
      state$prose_reviewed <- rev
    }
    observeEvent(input$read_dom, { req(input$read_dom %in% names(state$domains)); read_one(input$read_dom) })

    # Removing asks first: a comparison takes minutes to compute.
    observeEvent(input$remove_dom, {
      v = input$remove_dom
      req(v %in% names(state$domains))
      removing(v)
      showModal(modalDialog(title = "Remove this comparison?", easyClose = TRUE,
        tags$p("The comparison by ", tags$strong(aux_label(state, v)), if (is.null(state$domain_reads[[v]])) " leaves the card and the report." else " leaves the card and the report,",
               if (!is.null(state$domain_reads[[v]])) "with what was written about it.",
               "To see it again it has to be computed again, which takes minutes. The report still counts it among the comparisons made."),
        footer = tagList(modalButton("Keep it"), actionButton(ns("remove_yes"), "Remove", class = "btn-danger"))))
    })
    removing <- reactiveVal(NULL)
    observeEvent(input$remove_yes, {
      removeModal()
      v = removing()
      removing(NULL)
      req(v %in% names(state$domains))
      doms = state$domains
      doms[[v]] = NULL
      put_domains(state, doms)
      log_decision("recodes", paste0("Comparison removed: ", v), decision = "Removed by the analyst.")
    })

    # Buttons inside the rows set one input each, so no observer is made per row.
    row_button <- function(id, v, label, cls = "btn-sm btn-outline-secondary")
      tags$button(class = paste("btn me-2", cls), type = "button", label, onclick = sprintf(
        "Shiny.setInputValue('%s', '%s', {priority: 'event'})", ns(id), v))

    output$dom_list <- renderUI({
      req(state$scored)
      if (!length(state$domains))
        return(tags$p(class = "text-muted", "No groups compared yet."))
      dict = state$analysis$dictionary
      dw = cfg_design_words(state)
      was = intersect(isolate(state$open_domain), names(state$domains))
      tagList(tags$p(class = "small", MEAS_NO_INVARIANCE),
        do.call(bslib::accordion, c(list(id = ns("doms"), multiple = FALSE, open = if (length(was)) was else FALSE),
          unname(imap(state$domains, function(e, v) {
            r = state$domain_reads[[v]]
            old = reading_outdated(state, v)
            bslib::accordion_panel(aux_heading(state, v), value = v,
              comparison_body(state, v),
              if (!is.null(r)) advice_box(tags$p(r$finding),
                                          if (nzchar(r$caution %||% "")) tags$p(tags$strong("What the design changed: "), r$caution),
                                          if (old) tags$p(class = "small text-warning mb-0", READING_OLD)),
              if (keyed() && (is.null(r) || old)) row_button("read_dom", v, if (old) "Write it again" else "Read this"),
              row_button("remove_dom", v, "Remove", "btn-sm btn-outline-danger"),
              comparison_evidence(e, factor_labels(state), dict, dw))
          })))))
    })

    output$dom_ev <- renderUI({ req(length(state$domains) > 0); groups_evidence(state) })
  })
}

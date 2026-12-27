# model.R: the configuration, the rows the model is fitted on, the structure
#   search, the fitted model with its intervals, and the factor names.
#   Function definitions and constants only. The statistics are the engine's
#   (R/engine.R); what is here prepares its inputs, calls it, and turns what
#   it returns into the tables the cards and the chat read. No function here
#   reads or writes a field; R/apply_svymeasurement.R does that.

# ---- settings ----------------------------------------------------------------

# Properties of the method, recorded here so that what was fixed is visible
#   rather than buried in a function default.
MEAS_FIXED <- list(
  seed = 2026L,
  n_pa = 100L,          # random data sets behind the line eigenvalues are read against
  k_range = 1:4)        # factor counts explored unless the analyst says otherwise

# Beyond eight factors a survey battery rarely has the items to measure them.
MEAS_MAX_K <- 8L
# One return from card 2 to card 1 to drop items: an unbounded loop ends with
#   a battery selected to fit rather than one that measures.
MEAS_MAX_DROPS <- 1L
# Ordered categories are recommended when no item has more than this many.
MEAS_ORDINAL_MAX <- 7L

# Conventions of this tool, not statistical rules. An interval at least this
#   share of the range a quantity can take (loadings and correlations -1 to 1,
#   reliabilities 0 to 1) says the data do not determine it.
MEAS_WIDE <- 0.5
# The same for a group's mean, in population standard deviations.
MEAS_WIDE_GROUP <- 2

MEAS_SCALES <- c(ordinal = "Ordered categories", continuous = "Continuous")

recommend_scale <- function(cats)
  if (all(cats <= MEAS_ORDINAL_MAX)) "ordinal" else "continuous"

# The most factors p items can be explored for: beyond it an exploratory
#   solution has more unknowns than there are correlations.
max_explorable <- function(p) {
  k = seq_len(p)
  max(1L, k[(p - k)^2 - (p + k) >= 0])
}

explorable_range <- function(k_range, p) {
  k = k_range[k_range <= max_explorable(p)]
  if (length(k)) as.integer(k) else max_explorable(p)
}


# ---- the configuration ---------------------------------------------------------

# Everything decided before the search, as one object. k_range is the applied
#   field's, cut to what the number of items can support.
build_cfg <- function(state, k_range = NULL, scale = "ordinal") {
  fr = state$item_frame
  cfg = list(
    items = fr$items, cats = fr$cats,
    scale = scale, ordered = identical(scale, "ordinal"),
    strata = "strata", psu = "psu", weight = "wt", id = "id",
    design_kind = state$design_kind %||% "documented",
    design_quota = isTRUE(state$design_quota),
    na_codes = state$na_codes,
    complete_cases = fr$min_items >= length(fr$items),
    min_items = fr$min_items,
    seed = MEAS_FIXED$seed, n_pa = MEAS_FIXED$n_pa,
    k_range = explorable_range(k_range %||% MEAS_FIXED$k_range, length(fr$items)),
    survey_context = state$context %||% "",
    research_question = state$question %||% "",
    out_dir = wise_path("output"))
  fs::dir_create(cfg$out_dir)
  cfg
}

# The configuration read back, one row per decision, in the order they were made.
config_summary <- function(state, cfg) {
  fr = state$item_frame
  dw = design_words(cfg$design_kind, cfg$design_quota,
                    n_psus(state$design_dat), n_distinct(state$design_dat$strata))
  row = function(stage, decision, value)
    tibble(Stage = stage, Decision = decision, Value = as.character(value))
  n = format(sum(fr$in_analysis), big.mark = ",")

  bind_rows(
    row("Project", "Survey file", fs::path_file(state$data_file)),
    row("Project", "Respondents in file", format(nrow(state$raw), big.mark = ",")),
    list_rbind(imap(as.list(state$design_map), function(v, role)
      row("Design", DESIGN_ROLE_LABELS[[role]], v))),
    if (dw$strata) row("Design", "Strata / PSUs",
                       paste0(n_distinct(state$design_dat$strata), " / ", n_psus(state$design_dat))),
    row("Design", "How the sample was drawn",
        paste0(DESIGN_KINDS[[cfg$design_kind]],
               if (cfg$design_quota) "; selected by quota, not at random")),
    row("Design", "Variance", dw$method),
    row("Design", "Warnings accepted", sum(state$design_checks$status == "warn")),
    row("Items", "Battery", paste(fr$items, collapse = ", ")),
    row("Items", "Items", length(fr$items)),
    row("Items", "Answers treated as", MEAS_SCALES[[cfg$scale]]),
    row("Items", "Treated as missing", paste(cfg$na_codes, collapse = ", ")),
    row("Items", "Fitted on", paste0(n, " respondents (answered ",
      if (cfg$complete_cases) "every item)" else "at least one item)")),
    row("Model", "Factor counts explored", paste(range(cfg$k_range), collapse = " to ")),
    # A question written after the results are known is one chosen to fit them,
    #   so it is on the record here.
    row("Model", "Research question",
        if (nzchar(cfg$research_question)) cfg$research_question else "not set"),
    row("Fixed", "Random seed", cfg$seed),
    row("Fixed", "Random data sets compared with", cfg$n_pa))
}

# Deparsed rather than templated, so no field shape can be mis-rendered.
write_cfg <- function(cfg, path) {
  fields = imap_chr(cfg, function(v, nm)
    paste0("  ", nm, " = ", paste(deparse(v), collapse = "\n    ")))
  writeLines(c(
    "# cfg.R -- written by svymeasurement. Do not edit by hand.",
    "# The settings this analysis was run with.",
    paste0("# Written ", format(Sys.time(), "%Y-%m-%d %H:%M")), "",
    "cfg <- list(", paste(fields, collapse = ",\n"), ")"), path)
  invisible(path)
}


# ---- the rows the model is fitted on --------------------------------------------

# Everything the engine needs about the respondents, built once when the
#   configuration is written. The replicate design is built on the WHOLE file
#   and restricted with keep, never rebuilt on the rows in use.
#   Ordered items carry their category number (1 upwards), with categories too
#   thin for the replicates merged; continuous items carry the answers as the
#   questionnaire coded them.
prepare_analysis <- function(cfg, design_dat, item_frame) {
  items = cfg$items
  codes = item_frame$item_dat
  values = as_tibble(imap(as.list(codes[items]), function(x, it) item_frame$item_levels[[it]][x]))
  full = bind_cols(design_dat, if (cfg$ordered) codes[items] else values)
  rep_des = build_rep_design(full, cfg)$rep_des
  w = full[[cfg$weight]]
  keep = item_frame$in_analysis & !is.na(w) & w > 0
  dat = full[keep, , drop = FALSE]

  merged = NULL
  dictionary = item_frame$dictionary
  if (cfg$ordered) {
    col = collapse_sparse(dat, items, dat[[cfg$psu]], dat[[cfg$strata]])
    dat = col$dat
    merged = label_merged(col$merged, dictionary)
    attr(merged, "unit") = design_unit(cfg$design_kind)
    dictionary = merge_dictionary(dictionary, col$merged)
  }
  list(dat = dat, w = dat[[cfg$weight]], keep = keep, rep_des = rep_des, design_kind = cfg$design_kind,
       items = items, ordered = cfg$ordered,
       answers = values[keep, , drop = FALSE],
       merged = merged, dictionary = dictionary,
       replicates = ncol(weights(rep_des, type = "analysis")),
       degf = as.integer(degf(rep_des)))
}

# The categories that were merged, with the answers' own words beside the codes.
label_merged <- function(merged, dictionary) {
  if (!NROW(merged)) return(merged)
  words = function(it, codes) {
    r = dictionary$responses[[match(it, dictionary$item)]]
    paste(r[as.integer(strsplit(codes, "+", fixed = TRUE)[[1]])], collapse = " or ")
  }
  mutate(merged, answer = map2_chr(item, as.character(from), words),
         into_answers = map2_chr(item, into, words))
}

# The dictionary's answers have to line up with the categories fitted.
merge_dictionary <- function(dictionary, merged) {
  if (!NROW(merged)) return(dictionary)
  mutate(dictionary, responses = map2(item, responses, function(it, r) {
    g = filter(merged, item == it)
    if (!nrow(g)) return(r)
    group = replace(as.character(seq_along(r)), g$from, g$into)
    map_chr(unique(group), function(k) paste(r[group == k], collapse = " or "))
  }))
}

# The attribute unit is what the sample's units are called, as in design_words().
design_unit <- function(kind) design_words(kind %||% "documented", FALSE, 2L)$unit
merged_words <- function(merged) {
  if (!NROW(merged)) return(character(0))
  unit = attr(merged, "unit") %||% "sampling unit"
  one = distinct(merged, item, into_answers)
  paste0(one$item, ": ", one$into_answers, " were counted as one answer, because too few people, ",
         "or people in only one ", unit, ", chose one of them.")
}

# What a search or a fit rests on: the battery, how its answers are treated,
#   the design (its columns are in the data hashed, and the intervals and the
#   merging of categories depend on it), the seed, and the answers themselves.
#   what is the factor counts for a search, the specification for a fit.
analysis_key <- function(cfg, an, what) {
  cols = c(cfg$items, cfg$strata, cfg$psu, cfg$weight)
  digest::digest(list(
    what = what, scale = cfg$scale, kind = cfg$design_kind, seed = cfg$seed, n_pa = cfg$n_pa,
    keep = an$keep, data = digest::digest(map(as.list(an$dat[cols]), unclass))))
}
search_key_of <- function(cfg, an) analysis_key(cfg, an, list("search", as.integer(cfg$k_range)))
model_key_of <- function(cfg, an, spec) analysis_key(cfg, an, list("model", spec))


# ---- the structure search --------------------------------------------------------

# tick(done, total, detail) moves a progress bar.
run_structure_search <- function(cfg, an, tick = NULL) {
  bar = if (!is.null(tick)) function(step, detail) {
    at = suppressWarnings(as.numeric(strsplit(detail, " of ", fixed = TRUE)[[1]]))
    done = switch(step, eigenvalues = if (length(at) == 2) 0.7 * at[1] / at[2] else 0,
                  `random data` = 0.7, 0.9)
    tick(done, 1, trimws(paste(step, detail)))
  }
  search_structure(an$dat, an$w, cfg$items, an$rep_des, an$keep, k_range = cfg$k_range,
                   ordered = cfg$ordered, n_pa = cfg$n_pa, seed = cfg$seed, tick = bar)
}

# Card 1's table of exploratory solutions, one row per count.
solution_rows <- function(search) {
  need = c(cfi = NA_real_, rmsea = NA_real_, srmr = NA_real_)
  e = search$efa
  e[setdiff(names(need), names(e))] = NA_real_
  flags = if (NROW(search$loadings)) distinct(search$loadings, k, item, flag) |>
    group_by(k) |>
    summarise(nowhere = sum(flag %in% "loads nowhere"), cross = sum(flag %in% "cross-loads"),
              low = sum(flag %in% "low communality"), .groups = "drop")
  else tibble(k = integer(0), nowhere = integer(0), cross = integer(0), low = integer(0))
  left_join(e, flags, by = "k") |>
    transmute(Factors = k, Solution = case_when(!converged ~ "none", !admissible ~ "impossible", TRUE ~ "found"),
              CFI = cfi, RMSEA = rmsea, SRMR = srmr, `Load nowhere` = nowhere, `Cross-load` = cross,
              `Low communality` = low, Note = coalesce(note, ""))
}

# How many eigenvalues pass the line random data give, and how many with their whole interval.
eigen_sentence <- function(above, clear) {
  if (above == 0) return("No eigenvalue is larger than random data of the same effective size gives.")
  paste0(n_verb(above, "eigenvalue is", "eigenvalues are"), " larger than random data of the same effective size gives, ",
         if (above == 1) (if (clear >= 1) "and its whole interval is above that line."
                          else "but its interval reaches below that line.")
         else if (clear == 0) "but none has its whole interval above that line."
         else if (clear >= above) "and each has its whole interval above that line."
         else paste0("and ", n_verb(clear, "of them has its", "of them have their"), " whole interval above that line."))
}

# What the search says, in sentences. Facts, not a recommendation.
search_sentences <- function(search) c(
  eigen_sentence(search$n_above, search$n_clear),
  paste0("The answers of ", format(search$n, big.mark = ","), " respondents carry about as much information as ",
         format(round(search$n_eff), big.mark = ","), " drawn at random."),
  if (search$failed > 0) paste0(search$failed, " of ", search$replicates,
                                " replicates gave no eigenvalues and were left out of the intervals."))


# ---- a structure in words and as a field value ------------------------------------

# The model field's value is a flat map. Three entries start with a dot: .type,
#   .general (second-order and bifactor only) and .free (optional). Every other
#   entry is one factor and its items. It is flat because the field engine
#   compares values by their text, and a nested list's text loses which item
#   belongs to which factor.
spec_value <- function(spec) c(
  list(.type = spec$type), spec$factors,
  if (has_general(spec)) list(.general = spec$general),
  if (length(spec$free)) list(.free = spec$free))

# The value as the engine's specification, with what could not be read.
spec_parts <- function(value) {
  v = as.list(value)
  nm = names(v) %||% rep("", length(v))
  words = function(x, by) {
    x = trimws(unlist(strsplit(as.character(unlist(x)), by)))
    x[!is.na(x) & nzchar(x)]
  }
  one = function(k) if (length(x <- words(v[[k]], "[\r\n]+"))) x[1]
  meta = startsWith(nm, ".")
  odd = setdiff(nm[meta], c(".type", ".general", ".free"))
  type = one(".type") %||% ""
  spec = list(type = type, factors = map(v[!meta], function(x) words(x, "[,;[:space:]]+")))
  if (type %in% c("second_order", "bifactor")) spec$general = one(".general")
  free = words(v[[".free"]], "[,;\r\n]+")
  if (length(free)) spec$free = free
  nested = map_lgl(v, function(x) is.list(x) && any(lengths(x) > 1 | map_lgl(x, is.list)))
  list(spec = spec, problems = c(
    if (length(odd)) paste0("Not part of a structure: ", paste(odd, collapse = ", "), "."),
    if (any(nested)) paste0("Give each factor as its own entry, with the list of its items; this is nested: ",
                            paste(nm[nested], collapse = ", "), "."),
    if (!nzchar(type)) paste0("Say which structure it is in .type: ", paste(names(CFA_TYPES), collapse = ", "), ".")))
}

spec_words <- function(spec, labels = NULL) {
  f = names(spec$factors)
  paste0(CFA_TYPES[[spec$type]], ". ",
         paste0(factor_label(f, labels), ": ", map_chr(spec$factors, paste, collapse = ", "), collapse = "; "), ".",
         if (has_general(spec)) paste0(" General factor: ", factor_label(spec$general, labels), "."),
         if (length(spec$free)) paste0(" Also estimated: ", paste(free_words(spec$free, labels), collapse = "; "), "."))
}

# "b2 ~~ b3" and "trust =~ b4" for a reader.
free_words <- function(free, labels = NULL) {
  p = parse_free(free)
  case_when(p$op %in% "~~" ~ paste("the link between", p$lhs, "and", p$rhs, "beyond their factors"),
            p$op %in% "=~" ~ paste("a second loading of", p$rhs, "on", factor_label(p$lhs, labels)), TRUE ~ p$text)
}


# ---- the fitted model --------------------------------------------------------------

# The model, its intervals and what it is judged by. An impossible solution (or
#   one that did not converge, or one of many that fit equally well) is returned with its problems and no intervals:
#   it cannot be accepted, so the replicates are not spent on it. A bifactor model the answers settle only weakly, or
#   with a second solution, is a warning among the notes (weak_words()): it has its intervals and can be accepted.
# tick(done, total, detail) moves a progress bar.
fit_structure <- function(an, spec, tick = NULL) {
  tell = function(...) if (!is.null(tick)) tick(...)
  tell(0, 1, "the model")
  m = fit_cfa(an$dat, an$w, spec, an$items, an$ordered)
  adm = cfa_admissible(m)
  measure = if (adm$ok) measurement_se(m, an$dat, an$rep_des, an$keep, tick = function(r, n)
    tell(0.05 + 0.8 * r / n, 1, paste("replicate", r, "of", n)))
  siblings = compare_structures(an$dat, an$w, spec, an$items, an$ordered, tick = function(label)
    tell(0.9, 1, paste("for comparison:", tolower(label))))
  list(model = m, measure = measure,
       check = list(ok = adm$ok, problems = adm$problems, identified = adm$identified, design_kind = an$design_kind, notes = c(adm$cautions, spec_notes(spec, an$items)) %||% character(0),
                    fit = fit_table(m), siblings = siblings,
                    mi = if (m$converged) mi_table(m) else mi_table(list(fit = NULL))))
}

# Why a model cannot be accepted, after "because".
unacceptable_words <- function(check)
  if (isFALSE(check$identified)) "the data cannot settle it" else "its solution is not a possible one"

# quantities with what a table should print. undetermined: the interval covers
#   at least MEAS_WIDE of the values the quantity can take, or there is none.
#   shown is the only text a page or a prompt should print for it, so a number
#   the data do not pin down is never printed as if they did.
quantities_shown <- function(q) {
  mutate(q,
    undetermined = case_when(
      kind %in% c("fit", "residual") | measure %in% "puc" ~ FALSE,
      !is.finite(se) | !is.finite(lo) | !is.finite(hi) ~ TRUE,
      kind %in% c("reliability", "index", "communality") ~ pmin(hi, 1) - pmax(lo, 0) >= MEAS_WIDE,
      TRUE ~ pmin(hi, 1) - pmax(lo, -1) >= 2 * MEAS_WIDE),
    shown = case_when(undetermined ~ "not determined",
                      is.finite(lo) ~ sprintf("%.2f [%.2f, %.2f]", estimate, lo, hi),
                      TRUE ~ sprintf("%.2f", estimate)))
}

# One row per factor and item. A second-order model's general rows are the
#   loadings that reach the items through the first-order factors.
loading_rows <- function(m, measure = NULL, dictionary = NULL) {
  L = loading_table(m)
  out = if (is.null(measure))
    mutate(L, lo = NA_real_, hi = NA_real_, flagged = FALSE, undetermined = FALSE,
           shown = sprintf("%.2f (no interval)", loading))
  else {
    gen = if (has_general(m$spec)) m$spec$general else NA_character_
    q = quantities_shown(measure$quantities) |>
      filter(kind == "loading" | (kind == "schmid_leiman" & a %in% gen)) |>
      select(factor = a, item = b, lo, hi, flagged, undetermined, shown)
    left_join(L, q, by = c("factor", "item"))
  }
  mutate(out, question = question_of(item, dictionary))
}

question_of <- function(item, dictionary)
  if (is.null(dictionary)) item else coalesce(dictionary$question[match(item, dictionary$item)], item)

# The first-order factors' loadings on the general factor.
second_order_rows <- function(measure) quantities_shown(measure$quantities) |>
  filter(kind == "second_order") |>
  select(general = a, factor = b, estimate, lo, hi, undetermined, shown)

correlation_rows <- function(measure) quantities_shown(measure$quantities) |>
  filter(kind %in% c("factor_correlation", "residual_correlation")) |>
  select(kind, a, b, estimate, lo, hi, undetermined, shown)

MEASURE_WORDS <- c(
  omega = "Reliability of the summed score",
  omega_h = "Share of the total score that reflects the general factor",
  omega_hs = "Share of the factor's own score that reflects it beyond the general factor",
  ecv = "Share of what the factors explain that belongs to the general factor",
  puc = "Share of item pairs linked by the general factor alone",
  h = "How well its items define the factor, from 0 to 1")

reliability_rows <- function(measure) quantities_shown(measure$quantities) |>
  filter(kind %in% c("reliability", "index")) |>
  transmute(measure, what = unname(MEASURE_WORDS[measure]), score = a, estimate, lo, hi, undetermined, shown)

# What is left of each pair's correlation. clear: it differs from zero by the
#   survey's own replicates, after the adjustment for the number of pairs.
residual_rows <- function(measure)
  transmute(measure$residuals, item_a, item_b, left_over = resid, lo, hi, p_adj, clear = coalesce(p_adj < 0.05, FALSE))

# Card 2's items, ranked by how much of each the factors explain. A ranking,
#   not a verdict: something has to be last.
item_rows <- function(m, measure = NULL, dictionary = NULL) {
  L = loading_rows(m, measure, dictionary)
  main = if (m$spec$type == "bifactor") filter(L, factor == m$spec$general) else filter(L, role == "factor")
  h2 = cfa_theta(m)[paste0("h2:", m$items)]
  q = if (!is.null(measure)) quantities_shown(measure$quantities) |> filter(kind == "communality")
  pairs = if (!is.null(measure)) filter(residual_rows(measure), clear)
  tibble(item = m$items, explained = unname(h2),
         explained_shown = if (is.null(q)) sprintf("%.2f (no interval)", h2) else q$shown[match(m$items, q$a)],
         pairs_left_over = map_int(m$items, function(it) sum(c(pairs$item_a, pairs$item_b) == it))) |>
    left_join(select(main, item, factor, loading, loading_shown = shown), by = "item") |>
    arrange(desc(explained)) |>
    mutate(rank = row_number(), question = question_of(item, dictionary), .before = 1)
}

# The sibling structures side by side.
sibling_rows <- function(check) {
  s = check$siblings
  num = c("npar", "df", "cfi", "rmsea", "srmr")
  s[setdiff(num, names(s))] = NA_real_
  if (is.null(s$admissible)) s$admissible = NA
  if (is.null(s$identified)) s$identified = NA
  transmute(s, Structure = label, Current = current,
            Result = case_when(!fitted ~ "not fitted", !coalesce(converged, FALSE) ~ "no solution",
                               !coalesce(identified, TRUE) ~ "not settled by the data", !coalesce(admissible, FALSE) ~ "impossible", TRUE ~ "fitted"),
            Parameters = npar, `Degrees of freedom` = df, CFI = cfi, RMSEA = rmsea, SRMR = srmr,
            Note = coalesce(note, ""))
}

# One exploratory solution, an item per row and a column per factor. Point
#   estimates: the search puts no interval on a rotated loading.
exploratory_rows <- function(search, k, dictionary = NULL) {
  L = filter(search$loadings, k == !!k)
  wide = L |>
    transmute(item, factor, shown = sub("^-0.00$", "0.00", sprintf("%.2f", loading))) |>
    pivot_wider(names_from = factor, values_from = shown)
  once = distinct(L, item, .keep_all = TRUE)
  tibble(Item = search$items, Question = question_of(search$items, dictionary)) |>
    left_join(rename(wide, Item = item), by = "Item") |>
    mutate(Explained = sprintf("%.2f", once$h2[match(Item, once$item)]),
           Flag = coalesce(once$flag[match(Item, once$item)], ""))
}

# The fit table, a measure per row, with what each one says. basis_words() goes
#   under it.
fit_rows <- function(check) {
  f = check$fit
  num = function(x, d = 3) if_else(is.finite(x), formatC(x, format = "f", digits = d), "not available")
  exact = isTRUE(f$df == 0)
  index = function(x) if (exact) "says nothing here" else num(x)
  tibble(Measure = c("CFI", "TLI", "RMSEA", "SRMR", "Chi-square", "Degrees of freedom", "Parameters", "Respondents"),
         Value = c(index(f$cfi), index(f$tli), index(f$rmsea), index(f$srmr), num(f$chisq, 1),
                   num(f$df, 0), num(f$npar, 0), format(f$n, big.mark = ",")),
         Reading = c("Nearer 1 is closer to the answers", "As CFI, with a penalty for each parameter",
                     "Nearer 0 is closer; the misfit for each degree of freedom", "Nearer 0 is closer; the typical leftover correlation",
                     "Grows with the sample, so read it last", "Correlations left over to test the model with",
                     "What the model estimates", "Fitted on"))
}

basis_words <- function(check) paste0(
  "CFI, TLI, RMSEA and the chi-square are weighted, and corrected for ",
  if (identical(check$fit$basis, "scaled")) "answers that are ordered categories"
  else "answers that do not follow a bell curve",
  ". ", design_misses(check$design_kind)$basis, " The leftover correlations below are tested with ",
  design_misses(check$design_kind)$test, " and are the better guide.")

# A second-order model's items split in two: what reaches each item from the
#   general factor, and what is left of its own factor beyond it.
schmid_leiman_rows <- function(measure, spec) {
  q = filter(quantities_shown(measure$quantities), kind == "schmid_leiman")
  if (!nrow(q)) return(NULL)
  full_join(filter(q, a == spec$general) |> select(item = b, general = shown),
            filter(q, a != spec$general) |> select(factor = a, item = b, specific = shown), by = "item") |>
    select(factor, item, general, specific)
}

# What could be freed, in the engine's order. A ranking, so the index it is
#   ranked on is left out: a number beside it would be read against a cut-off.
suggestion_rows <- function(check, labels = NULL) check$mi |>
  transmute(Rank = row_number(), `What could be added` = capital_first(free_words(free, labels)),
            `Expected size` = sprintf("%+.2f", epc_std))

capital_first <- function(x) paste0(toupper(substr(x, 1, 1)), substring(x, 2))

# How the refits behind the intervals went.
replicate_rows <- function(measure) tibble(
  `The refits` = c("Refits, one for each replicate of the sample", "Gave no answer and were left out",
                   "Gave an impossible solution, and are kept", "Settled somewhere very different, and are kept",
                   "Farthest refit from the estimates, against the typical one", "Degrees of freedom of the design"),
  Count = c(measure$replicates, measure$failed, measure$inadmissible, measure$n_wild,
            if (is.finite(measure$travel_ratio)) sprintf("%.1f times", measure$travel_ratio) else "not available",
            measure$degf))

# spec_notes() ends some of its sentences with a list of factors by key: the
#   names in place of the keys. An item in such a list has no name and stays.
label_notes <- function(notes, labels = NULL) map_chr(notes, function(x) {
  p = str_match(x, "^(.*: )([^:]*)[.]$")
  if (is.na(p[1])) return(x)
  paste0(p[2], paste(factor_label(strsplit(p[3], ", ", fixed = TRUE)[[1]], labels), collapse = ", "), ".")
})

# What a reader has to be told about this fit, in sentences. Empty when there
#   is nothing to say. labels is factor_labels(state); without it a factor goes
#   by its key.
model_cautions <- function(m, measure, check, merged = NULL, labels = NULL) {
  notes = label_notes(check$notes, labels)
  if (!check$ok) return(c("This model cannot be accepted, and has no intervals.", check$problems, notes))
  fl = function(x) factor_label(x, labels)
  q = quantities_shown(measure$quantities)
  und = filter(q, undetermined, kind %in% c("loading", "second_order", "factor_correlation", "residual_correlation",
                                            "reliability", "index"))
  name = case_when(und$kind %in% c("loading", "second_order") ~ paste(fl(und$b), "on", fl(und$a)),
                   is.na(und$b) ~ paste0(MEASURE_WORDS[und$measure], " (", if_else(und$a %in% "total", "all items", fl(und$a)), ")"),
                   TRUE ~ paste(fl(und$a), "with", fl(und$b)))
  R = measure$replicates
  c(notes,
    if (nrow(und)) paste0("The data do not determine: ", paste(name, collapse = "; "),
                          ". Do not read a value into these."),
    if (measure$n_wild > 0) paste0("In ", measure$n_wild, " of ", R, " refits the model settled somewhere very ",
      "different, which happens when a factor is only weakly supported by the data. The intervals include it."),
    if (measure$failed > 0) paste0(measure$failed, " of ", R, " refits gave no answer and were left out",
      if (isTRUE(measure$warn_failed)) ", more than this tool is comfortable with: treat the intervals with caution." else "."),
    if (measure$inadmissible > 0) paste0(measure$inadmissible, " of ", R,
      " refits gave an impossible solution; they are kept in the intervals."),
    reversed_words(measure$reversed, m$spec, labels),
    merged_words(merged))
}

# Which items count in reverse in which summed score, and by what rule. reversed is
#   measurement_se()'s table of scores and items. NULL when there are none.
reversed_words <- function(reversed, spec, labels = NULL) {
  if (!NROW(reversed)) return(NULL)
  s = summarise(reversed, items = paste(item, collapse = ", "), .by = score)
  paste0("Counted in reverse when the answers are added up: ",
         paste0("in the score of ", if_else(s$score == "total", "all items", factor_label(s$score, labels)), ", ", s$items,
                collapse = "; "), ". ",
         "An item is reversed where it runs against what the score measures",
         if (any(s$score == "total")) {
           if (has_general(spec)) ", which for all items is the general factor"
           else if (length(spec$factors) > 1) ", and all of a factor's items where that factor runs against the others"
         }, ".")
}

# One row per structure fitted, for the record of how many were tried.
tried_row <- function(spec, check) mutate(
  select(check$fit, converged, admissible, identified, npar, df, cfi, rmsea, srmr),
  type = spec$type, structure = spec_words(spec), items = length(unique(unlist(spec$factors))), .before = 1)


# ---- how long it takes ---------------------------------------------------------------

# About how many seconds, from the demonstration survey on a machine doing other work too.
#   An idle one is faster. (See manager/DESIGN.md, section 6.)
search_seconds <- function(n_items, replicates, k_range) {
  pairs = n_items * (n_items - 1) / 2
  8 + length(k_range) + 0.0031 * replicates * pairs + 0.001 * MEAS_FIXED$n_pa * pairs
}
# gaps: continuous answers fitted with the missing ones left in, much slower.
model_seconds <- function(n_items, replicates, gaps = FALSE)
  8 + (if (gaps) 0.075 else 0.0085) * replicates * n_items * (n_items - 1) / 2
comparison_seconds <- function(state) {
  levels = length(unique(discard(recode_parts(field_slot(state, "recode")$value, list())$map, is.na)))
  # The groups share one model, so each further group adds little.
  (3 + state$analysis$replicates * 0.027 * length(state$cfg$items)^2) * (1 + 0.1 * max(0, levels - 2)) *
    (if (identical(state$spec$type, "second_order")) 2 else 1)
}


# ---- names ------------------------------------------------------------------------------

# A named vector, factor key to label, as the engine's tables and prompts take
#   it; the keys themselves until there are names.
factor_labels <- function(state) {
  f = if (!is.null(state$spec)) spec_factors(state$spec)
  set_names(coalesce(state$labels$Label[match(f, state$labels$factor)] %||% rep(NA_character_, length(f)), f), f)
}

# Names are drafts for the analyst. One call per factor: a joint prompt lets one
#   confusion corrupt two labels. Each draft is written as it arrives, under the
#   model's key, so a run that fails resumes instead of paying twice.
# tick(done, total, detail).
draft_names <- function(state, tick = NULL) {
  m = state$model
  loads = loading_table(m)
  if (!is.null(state$measure)) {
    # A loading the data do not determine is no basis for a name.
    ok = filter(loading_rows(m, state$measure), !undetermined)
    solid = semi_join(loads, ok, by = c("factor", "item"))
    loads = bind_rows(solid, filter(loads, !factor %in% solid$factor))
  }
  fac = spec_factors(m$spec)
  partial = wise_path("output", paste0("labels.partial.", substr(state$model_key, 1, 12), ".csv"))
  blank = tibble(factor = character(0), Label = character(0), Description = character(0), High_end = character(0))
  done = if (fs::file_exists(partial)) read_text_csv(partial) else blank

  out = list_rbind(imap(fac, function(f, i) {
    if (f %in% done$factor) return(filter(done, factor == f))
    if (!is.null(tick)) tick(i - 1, length(fac), f)
    obj = llm_write(prompt_factor_label(loads, f, state$analysis$dictionary, state$context, state$question),
                    c("label", "description", "high_end"), role = "worker")
    row = tibble(factor = f, Label = one_line(obj$label), Description = one_line(obj$description),
                 High_end = one_line(obj$high_end))
    done <<- bind_rows(done, row)
    readr::write_csv(done, partial)
    row
  }))
  out = resolve_collisions(out)
  if (fs::file_exists(partial)) fs::file_delete(partial)
  out
}

one_line <- function(x) str_squish(paste(as.character(unlist(x)), collapse = " "))

read_text_csv <- function(f) readr::read_csv(
  f, show_col_types = FALSE, col_types = readr::cols(.default = readr::col_character())) |>
  mutate(across(everything(), function(x) coalesce(x, "")))

# Neighbours are named without seeing each other, so two can get one name. The
#   closing call edits only those, and runs only when the mechanical check fires.
resolve_collisions <- function(labels) {
  if (!labels_collide(labels$Label)) return(labels)
  arr = meas_llm_json(prompt_harmonize(select(labels, factor, Label, Description)), role = "pm",
                      system_prompt = ai_reflexes_prompt(), pattern = "(?s)\\[.*\\]")
  new = list_rbind(map(arr, function(x) tibble(factor = one_line(x$factor), new = one_line(x$label))))
  if (!nrow(new)) return(labels)
  labels |>
    left_join(distinct(filter(new, nzchar(new)), factor, .keep_all = TRUE), by = "factor") |>
    mutate(Label = coalesce(new, Label)) |>
    select(-new)
}

# The names file, keyed to the model they were written for: names left from
#   another model would attach silently to factors they never described.
label_file <- function() wise_path("output", "labels.csv")

write_labels <- function(labels, key, edited = FALSE, source = "drafted") {
  labels |>
    mutate(model_key = key, analyst_edited = as.character(edited), source = source) |>
    readr::write_csv(label_file())
  invisible(label_file())
}

# The saved names for this model, or NULL when there are none for it.
read_labels <- function(key, factors) {
  f = label_file()
  if (!fs::file_exists(f)) return(NULL)
  lab = read_text_csv(f)
  if (!all(c("factor", "Label", "Description", "High_end", "model_key") %in% names(lab)) ||
      !identical(unique(lab$model_key), key) || !setequal(lab$factor, factors)) return(NULL)
  lab[match(factors, lab$factor), ]
}

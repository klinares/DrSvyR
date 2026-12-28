# engine.R for DrSvyR
# The estimation engine. Never edited per dataset; everything arrives as an
#   argument, and nothing here reads the analyst's configuration directly.

#   1. The raw-data plot
#   2. The replicate design and variance from it
#   3. The specification: checking it, describing it, writing it as a model
#   4. Fitting, and response categories too thin to survive the jackknife
#   5. What is estimated from a fit
#   6. The replicate pass
#   7. The structure search and the sibling structures
#   8. Scoring respondents and comparing groups
#   9. Prompts for naming the factors and reading a comparison

# The tool fits one family of models: a confirmatory factor analysis on complex
#   survey data, weighted, with every standard error coming from the survey's
#   own replicate design. lavaan does the estimation and is called as
#   lavaan::fn(), never attached. Two consequences of not attaching it: vcov()
#   and the other generics do not find its methods, and lavInspect() is the way
#   in to a fitted object.

# Its argument names changed from dots to underscores in 0.7 and both spellings
#   are accepted there, so the dotted ones are used: they work on either side.

`%||%` <- function(x, y) if (is.null(x)) y else x

# Conventions of this project, not figures from the literature.
CFA_MIN_CAT_N <- 5L        # fewest interviews in a response category
CFA_MIN_CAT_PSU <- 2L      # fewest sampling units holding a category
CFA_FAIL_WARN <- 0.05      # share of failed replicates worth a warning
CFA_COND_WARN <- 30        # condition number above which group means of the
                           #   factors in one model are hard to tell apart
CFA_SALIENT <- 0.40        # loading called salient in the exploratory tables
CFA_LOW_H2 <- 0.30         # communality called low there

# How close to a bound an estimate can be before its transform stops being
#   worth doing: at a bound there is no transformed standard error at all.
CFA_BOUND_TOL <- 1e-3

# The smallest singular value of the model's Jacobian, over the largest, below
#   which the parameters cannot be told apart (identification_ratio()). Models
#   with no unique solution come out near 1e-16, and those with one at 0.01 or
#   more, so the line is not a fine judgement.
CFA_IDENT_TOL <- 1e-3
# For a bifactor model, the line below which it is refused outright. Between the
#   two lines the answers settle it only weakly (a specific factor carries next
#   to nothing, or runs in proportion to the general one): it is fitted, given
#   its intervals and can be accepted, with a warning. Models with no unique
#   solution on any data come out near 1e-16, well below this.
CFA_IDENT_HARD <- 1e-8

CFA_TYPES <- c(one = "One factor", correlated = "Correlated factors",
               second_order = "Second-order (hierarchical)",
               bifactor = "Bifactor")


# ---- engine_01_plot ----------------------------------------------------

plot_item_stack <- function(df, items, title, show_missing = TRUE) {
  long = df |>
    select(all_of(items)) |>
    mutate(across(everything(), as.numeric)) |>
    pivot_longer(everything(), names_to = "item", values_to = "value")
  if (!show_missing) long = filter(long, !is.na(value))
  lev = as.character(sort(unique(long$value[!is.na(long$value)])))
  long |>
    mutate(value = factor(if_else(is.na(value), "Missing", as.character(value)),
                          levels = c(lev, if (show_missing) "Missing"))) |>
    count(item, value) |>
    ggplot(aes(item, n, fill = value)) +
    geom_col(position = "fill") +
    scale_fill_manual(name = "Response",
                      values = c(set_names(viridis::viridis(length(lev)), lev),
                                 Missing = "grey75")) +
    labs(x = NULL, y = "Proportion", title = title,
         # Wrapped inline rather than through the app's fig_caption(), which
         #   lives in plots.R -- this file is shared by copy with the reference
         #   workflow and must not depend on anything the app adds.
         caption = str_wrap(paste(
           "Unweighted: this is the achieved sample, not the population. The",
           "weighted picture is the one every estimate later in the workflow",
           "reports."), 78)) +
    wise_theme() +
    wise_rotate_x()
}


# ---- engine_02_design_variance -----------------------------------------

# Section 2 builds the replicate design and computes variance from it.
# One design, and every standard error in the workflow comes off it.
#______________________________________________________________________________

# Stratified jackknife design. 
# Singleton strata are a hard stop: they cannot take the n_h / (n_h - 1) 
#   replicate scaling, and survey.lonely.psu governs linearization rather 
#   than replicate construction, so continuing would  understate variance 
#   in the strata with least information.

# This is built on the WHOLE analysis frame, never on a case-excluded subset.
#   Physically subsetting the data and rebuilding is the conditional
#   subpopulation approach: it drops PSUs, changes n_h and therefore the
#   n_h / (n_h - 1) scaling, and changes the degrees of freedom, so the
#   interval is no longer the design variance of a domain in the sample that
#   was actually drawn. SURV701 states the rule directly -- subset the design,
#   not the data -- and names dropped PSUs and singleton SECUs as the failure
#   mode. Every consumer here takes the full design and passes a `keep` index;
#   see replicate_variance() and subset() for the two ways that is done.

# mse = TRUE, explicitly. survey's default is getOption("survey.replicates.mse"),
#   which is FALSE, and svrVar() then centres the replicate spread on the mean
#   of the replicates. replicate_variance() below centres on the full-sample
#   estimate, which is the JRR formula in SURV701. Left at the default the two
#   halves of this workflow would report standard errors from two different
#   estimators and the report would compare their widths as though they were
#   one.
build_rep_design <- function(dat, cfg) {
  lonely = dat |>
    distinct(.data[[cfg$strata]], .data[[cfg$psu]]) |>
    count(.data[[cfg$strata]], name = "n_psu") |>
    filter(n_psu < 2)

  # The strata are named in the message: print() would send them to the
  #   server log, where the analyst never sees them.
  if (nrow(lonely) > 0)
    stop(nrow(lonely), " stratum/strata contain a single PSU in the analysis ",
         "frame (", paste(lonely[[1]], collapse = ", "), "). A jackknife ",
         "needs at least two PSUs per stratum: collapse these in the survey ",
         "file, or check the stratum and PSU chosen on 2. Design.",
         call. = FALSE)

  des = svydesign(ids = reformulate(cfg$psu), strata = reformulate(cfg$strata),
                   weights = reformulate(cfg$weight), data = dat, nest = TRUE)
  list(des = des, rep_des = as.svrepdesign(des, type = "JKn", mse = TRUE))
}

# The replicate weights of the rows in use. keep is a logical index into the
#   rows of the FULL design. Restricting the replicate weights to those rows,
#   rather than rebuilding the design on them, keeps the replicate structure,
#   the scaling and the degrees of freedom of the sample that was drawn.
replicate_weights <- function(rep_des, keep = NULL) {
  Wm = weights(rep_des, type = "analysis")
  if (is.null(keep)) return(Wm)
  if (length(keep) != nrow(Wm))
    stop("The keep index has ", length(keep), " entries but the replicate ",
         "weights have ", nrow(Wm), " rows. It must index the full design ",
         "the replicate set was built on, not an already-subset frame.",
         call. = FALSE)
  Wm[keep, , drop = FALSE]
}

# V = scale * sum_r rscale_r (theta_r - theta_hat)(theta_r - theta_hat)', the
#   delete-one JRR form in SURV701, centred on the full-sample estimate.

# theta_fun(w, cold) returns the estimates under one weight vector. A replicate
#   has FAILED when it stops with an error, returns NULL, or returns anything
#   not finite. It is tried once more with cold = TRUE; if it fails again there
#   is no estimate, so it is left out and the variance is multiplied by
#   sum(rscales) / sum(rscales of the replicates in use). Leaving it in as a
#   zero deviation, or leaving it out without the factor, could only narrow the
#   interval.
# attr(x, "ok") = FALSE marks an estimate that exists but is inadmissible. That
#   replicate is kept and counted: it is a real estimate of a model that is
#   near its boundary, and that is what the spread should show.

# travel_ratio and n_wild are two numbers about the replicates' distance from
#   the full-sample estimate. A heavy right tail says one refit landed in a
#   different configuration; nothing is ever dropped on the strength of it.
# tick(r, R) is called after each replicate, for a progress bar.
replicate_variance <- function(rep_des, theta_fun, theta_hat, keep = NULL,
                               tick = NULL) {
  Wm = replicate_weights(rep_des, keep)
  has_cold = "cold" %in% names(formals(theta_fun))

  attempt = function(w, cold) {
    x = tryCatch(if (has_cold) theta_fun(w, cold = cold) else theta_fun(w),
                 error = function(e) structure(list(), msg = conditionMessage(e)))
    if (is.list(x) || is.null(x))
      return(list(x = NULL, msg = attr(x, "msg") %||% "no estimate was returned"))
    if (length(x) != length(theta_hat) || !all(is.finite(x)))
      return(list(x = NULL, msg = "some estimates were missing"))
    list(x = x, msg = NA_character_)
  }

  reps = map(seq_len(ncol(Wm)), function(r) {
    out = attempt(Wm[, r], FALSE)
    out$retried = is.null(out$x)
    if (out$retried && has_cold) out = c(attempt(Wm[, r], TRUE), retried = TRUE)
    if (!is.null(tick)) tick(r, ncol(Wm))
    out
  })

  usable = !map_lgl(reps, function(z) is.null(z$x))
  if (sum(usable) < 2)
    stop("The model could not be refitted in the replicates, so no interval ",
         "can be calculated. The first problem was: ",
         reps[[which(!usable)[1]]]$msg, call. = FALSE)

  Theta = do.call(rbind, map(reps[usable], function(z) as.numeric(z$x)))
  colnames(Theta) = names(theta_hat)
  rs = rep_des$rscales
  inflate = sum(rs) / sum(rs[usable])

  d = sweep(Theta, 2, as.numeric(theta_hat), "-")
  travel = sqrt(rowSums(d^2))
  mid = stats::median(travel)

  list(V = inflate * rep_des$scale * crossprod(d * sqrt(rs[usable])),
       replicates = ncol(Wm),
       failed = sum(!usable),
       failed_ids = which(!usable),
       fail_messages = unique(map_chr(reps[!usable], "msg")),
       retried = sum(map_lgl(reps, function(z) isTRUE(z$retried))),
       inadmissible = sum(map_lgl(reps[usable],
                                  function(z) isFALSE(attr(z$x, "ok")))),
       inflate = inflate,
       travel_ratio = if (mid > 0) max(travel) / mid else NA_real_,
       n_wild = if (mid > 0) sum(travel > 5 * mid) else 0L,
       Theta = Theta)
}

# Intervals on the scale each quantity lives on. "z" is Fisher's transform for
#   loadings and correlations, "logit" is for reliabilities and indices between
#   0 and 1, "plain" is symmetric. An estimate at or beyond its bound keeps the
#   plain interval and comes back flagged so a table can mark it.
theta_ci <- function(est, se, crit, scale = "plain") {
  scale = rep_len(scale, length(est))
  bad = !is.finite(est) | !is.finite(se)
  edge = !bad & ((scale == "z" & abs(est) >= 1 - CFA_BOUND_TOL) |
                 (scale == "logit" & (est <= CFA_BOUND_TOL |
                                      est >= 1 - CFA_BOUND_TOL)))
  use = if_else(bad | edge, "plain", scale)

  z = pmin(pmax(est, -1 + CFA_BOUND_TOL), 1 - CFA_BOUND_TOL)
  p = pmin(pmax(est, CFA_BOUND_TOL), 1 - CFA_BOUND_TOL)
  hz = crit * se / (1 - z^2)
  hp = crit * se / (p * (1 - p))
  tibble(
    lo = case_when(use == "z" ~ tanh(atanh(z) - hz),
                   use == "logit" ~ plogis(qlogis(p) - hp),
                   TRUE ~ est - crit * se),
    hi = case_when(use == "z" ~ tanh(atanh(z) + hz),
                   use == "logit" ~ plogis(qlogis(p) + hp),
                   TRUE ~ est + crit * se),
    flagged = edge)
}


# ---- engine_03_spec ----------------------------------------------------

# Section 3 is the specification. spec is a plain list:
#   list(type = "one" | "correlated" | "second_order" | "bifactor",
#        factors = list(name = c(items), ...),
#        general = "g",                     # second_order and bifactor only
#        free = c("a ~~ b", "f =~ item"))   # optional, only these two forms
# The chat may propose any part of it, so nothing in it reaches lavaan until
#   check_spec() has read it.
#______________________________________________________________________________

has_general <- function(spec) spec$type %in% c("second_order", "bifactor")

# Every factor the model has, in the order every table shows them.
spec_factors <- function(spec)
  c(if (identical(spec$type, "bifactor")) spec$general, names(spec$factors),
    if (identical(spec$type, "second_order")) spec$general)

# Reads the freed parameters into a table. op is NA on an entry that is
#   neither of the two forms accepted.
parse_free <- function(free) {
  m = str_match(as.character(free %||% character(0)),
                "^\\s*([A-Za-z.][A-Za-z0-9._]*)\\s*(~~|=~)\\s*([A-Za-z.][A-Za-z0-9._]*)\\s*$")
  tibble(text = as.character(free %||% character(0)),
         lhs = m[, 2], op = m[, 3], rhs = m[, 4])
}

# The items each named factor is measured by, cross-loadings included.
factor_indicators <- function(spec) {
  fr = filter(parse_free(spec$free), op == "=~")
  imap(spec$factors, function(it, nm) c(it, fr$rhs[fr$lhs == nm]))
}

# Two items on a bifactor model's specific factor give one correlation to
#   estimate two loadings from, so the two are held equal in size. Whether they
#   have the same sign is settled once, on the full sample: settle_ties().
tied_factors <- function(spec) {
  if (!identical(spec$type, "bifactor")) return(character(0))
  names(keep(factor_indicators(spec), function(it) length(it) == 2))
}

# Loadings, factor correlations and freed parameters. Set against the number
#   of correlations between the items, this catches a model that asks for more
#   than the battery holds before lavaan is asked to fit it.
spec_npar <- function(spec, items) {
  k = length(spec$factors)
  length(unlist(spec$factors)) + length(spec$free %||% character(0)) +
    switch(spec$type, one = 0, correlated = k * (k - 1) / 2, second_order = k,
           bifactor = length(items) - length(tied_factors(spec)))
}

# character(0), or the problems in words. ordered is taken because the caller
#   has it and the rules may come to depend on it; today they do not.
check_spec <- function(spec, items, ordered = TRUE) {
  type = spec$type %||% ""
  if (!is.character(type) || length(type) != 1 || !type %in% names(CFA_TYPES))
    return(paste0("The structure must be one of: ",
                  paste(names(CFA_TYPES), collapse = ", "), "."))
  fac = spec$factors
  if (!is.list(fac) || !length(fac) || is.null(names(fac)) ||
      !all(map_lgl(fac, is.character)))
    return("Each factor needs a name and a list of items.")

  nm = names(fac)
  assigned = unlist(fac, use.names = FALSE)
  gen = if (has_general(spec)) spec$general
  all_nm = c(nm, gen)
  # cond is a condition or a count of offenders.
  say = function(cond, ...) if (isTRUE(as.logical(cond))) paste0(...)
  lst = function(x) paste(unique(x), collapse = ", ")

  odd = all_nm[!grepl("^[A-Za-z][A-Za-z0-9_]*$", all_nm) |
                 make.names(all_nm) != all_nm]
  unknown = setdiff(assigned, items)
  twice = unique(assigned[duplicated(assigned)])
  loose = setdiff(items, assigned)
  small = nm[lengths(fac) < 2]

  basic = c(
    say(has_general(spec) && (!is.character(gen) || length(gen) != 1),
        "A ", if (type == "bifactor") "bifactor" else "second-order",
        " model needs a name for its general factor."),
    say(length(odd), "Not usable as factor names (letters, digits and ",
        "underscores, starting with a letter): ", lst(odd), "."),
    say(anyDuplicated(all_nm) > 0, "Factor names must differ: ",
        lst(all_nm[duplicated(all_nm)]), "."),
    say(any(all_nm %in% items), "A factor cannot have the name of an item: ",
        lst(intersect(all_nm, items)), "."),
    say(length(unknown), "Not in the battery: ", lst(unknown), "."),
    say(length(twice), "Assigned more than once: ", lst(twice), ". A second ",
        "loading goes in as a cross-loading."),
    say(type != "bifactor" && length(loose),
        "Not assigned to a factor: ", lst(loose), "."),
    say(type == "one" && length(fac) != 1,
        "A one-factor model has exactly one factor."),
    say(type == "one" && length(assigned) < 3,
        "One factor needs at least 3 items."),
    say(type == "correlated" && length(fac) < 2,
        "Correlated factors need at least 2 factors."),
    say(type == "second_order" && length(fac) < 3,
        "A second-order model needs at least 3 first-order factors."),
    say(type == "bifactor" && length(fac) < 2,
        "A bifactor model needs at least 2 specific factors."),
    say(type != "one" && length(small),
        "Fewer than 2 items: ", lst(small), "."))
  if (length(basic)) return(basic)

  fr = parse_free(spec$free)
  bad_form = is.na(fr$op)
  cov = filter(fr, op == "~~")
  cross = filter(fr, op == "=~")
  pair_key = map2_chr(cov$lhs, cov$rhs, function(a, b)
    paste(sort(c(a, b)), collapse = " ~~ "))
  already = map2_lgl(cross$lhs, cross$rhs, function(f, i) i %in% fac[[f]])
  cross_key = paste(cross$lhs, "=~", cross$rhs)

  freed = c(
    say(any(bad_form), "Only 'item ~~ item' and 'factor =~ item' can be freed, ",
        "not: ", lst(fr$text[bad_form]), "."),
    say(!all(c(cov$lhs, cov$rhs) %in% items),
        "A residual correlation must be between two items of the battery: ",
        lst(cov$text[!(cov$lhs %in% items & cov$rhs %in% items)]), "."),
    say(any(cov$lhs == cov$rhs), "An item cannot be correlated with itself: ",
        lst(cov$text[cov$lhs == cov$rhs]), "."),
    say(anyDuplicated(pair_key) > 0, "Freed twice: ",
        lst(pair_key[duplicated(pair_key)]), "."),
    say(!all(cross$rhs %in% items), "Not an item of the battery: ",
        lst(setdiff(cross$rhs, items)), "."),
    say(!all(cross$lhs %in% nm), "A cross-loading must be on one of the ",
        "factors ", lst(nm), ", not: ", lst(setdiff(cross$lhs, nm)), "."),
    say(any(already) || anyDuplicated(cross_key) > 0, "Already in the model: ",
        lst(cross_key[already | duplicated(cross_key)]), "."))
  if (length(freed)) return(freed)

  # With only two indicators, their residual correlation and the factor they
  #   share are two names for one correlation.
  ind = factor_indicators(spec)
  same = keep(names(ind), function(f) length(ind[[f]]) == 2 &&
    paste(sort(ind[[f]]), collapse = " ~~ ") %in% pair_key)
  room = length(items) * (length(items) - 1) / 2

  # Bifactor patterns that no data can settle, whatever the count of parameters
  #   says. A specific factor is seen only in the correlations among its own
  #   items, so those have to be as many as what is estimated from them.
  own_pairs = map_dbl(ind, function(x) length(x) * (length(x) - 1) / 2 -
                        sum(cov$lhs %in% x & cov$rhs %in% x))
  short = if (type == "bifactor")
    setdiff(nm[own_pairs < if_else(lengths(ind) == 2, 1, lengths(ind))], same)
  # With two specific factors and nothing else, the general loadings of one
  #   group can grow while the other's shrink, and specific factors of up to
  #   three items take up the difference exactly.
  two_small = type == "bifactor" && length(fac) == 2 && !nrow(cross) &&
    !length(loose) && all(lengths(fac) <= 3)

  c(say(two_small, "No data can settle a bifactor model with only two specific ",
        "factors of three items or fewer: more than one set of loadings fits ",
        "equally well. Add a third specific factor, give one of them at least ",
        "four items, or leave an item on the general factor alone."),
    say(length(short), "Too much is estimated from the items of ", lst(short),
        ". What a specific factor explains is seen only in the correlations among ",
        "its own items, and there are fewer of those than loadings and residual ",
        "correlations to estimate from them. Take a residual correlation out, or ",
        "give the factor more items."),
    say(length(same), "The only two items of ", lst(same), " cannot also have ",
        "a residual correlation: it is the same thing as the factor."),
    say(spec_npar(spec, items) > room, "The model asks for ",
        spec_npar(spec, items), " loadings and correlations, but ",
        length(items), " items give only ", room, " correlations to estimate ",
        "them from."))
}

# What an analyst should know about a specification that is not wrong.
spec_notes <- function(spec, items) {
  tied = tied_factors(spec)
  alone = setdiff(items, unlist(spec$factors))
  c(if (spec$type == "one" && length(items) == 3 && !length(spec$free))
      "Three items on one factor fit exactly, so the fit indices say nothing here.",
    if (spec$type == "second_order" && length(spec$factors) == 3)
      paste("With exactly three first-order factors the second-order part fits",
            "exactly as well as the correlated model does. The data cannot",
            "choose between the two; the choice is one of meaning."),
    if (length(tied))
      paste0("Two items only, so their loadings on the specific factor are held equal in size: ",
             paste(tied, collapse = ", "), "."),
    if (spec$type == "bifactor" && length(spec$factors) == 2)
      paste("With only two specific factors, what is general and what is specific",
            "is told apart by few correlations. A narrow interval says that the",
            "answers settle this model, not that the split is the right one."),
    if (spec$type == "bifactor" && length(alone))
      paste0("On the general factor alone: ", paste(alone, collapse = ", "), "."),
    if (spec$type == "correlated" && any(lengths(spec$factors) == 2))
      paste0("Factors with two items lean on the other factors to be estimated: ",
             paste(names(keep(spec$factors, function(x) length(x) == 2)),
                   collapse = ", "), "."))
}

# The model string. items is needed only by a bifactor model, whose general
#   factor is measured by every item including any that has no specific factor.
# tie is settle_ties()'s: -1 for a two-item specific factor whose items run
#   opposite ways, whose loadings are then a and -a.
cfa_syntax <- function(spec, items = NULL, tie = NULL) {
  tied = tied_factors(spec)
  turned = intersect(tied, names(tie)[tie < 0])
  measure = function(nm, it, eq = FALSE)
    paste(nm, "=~", paste(
      if (eq) paste0(c("eq_", if (nm %in% turned) "eqn_" else "eq_"), nm, "*", it)
      else it, collapse = " + "))
  ind = factor_indicators(spec)
  # A tied factor's cross-loading has to carry the label, so it is written into
  #   the factor's own line rather than left among the freed parameters.
  lines = imap_chr(ind, function(it, nm) measure(nm, it, nm %in% tied))
  free = filter(parse_free(spec$free), op == "~~")
  paste(c(if (spec$type == "bifactor")
            measure(spec$general, items %||% unique(unlist(spec$factors))),
          lines,
          if (spec$type == "second_order")
            measure(spec$general, names(spec$factors)),
          free$text,
          if (length(turned)) paste0("eqn_", turned, " == -1*eq_", turned)),
        collapse = "\n")
}


# ---- engine_04_fit -----------------------------------------------------

# Section 4 fits the model.
#______________________________________________________________________________

# A response category whose respondents all sit in one PSU vanishes in the
#   replicate that deletes that PSU, and the thresholds no longer line up with
#   the full sample's. PSU ids can repeat across strata, so both are used.
sparse_categories <- function(dat, items, psu, strata = NULL) {
  unit = paste(strata %||% "", psu)
  map(items, function(it) {
    tibble(category = as.integer(dat[[it]]), unit = unit) |>
      filter(!is.na(category)) |>
      group_by(category) |>
      summarise(n = n(), n_psu = n_distinct(unit), .groups = "drop") |>
      mutate(item = it, .before = 1)
  }) |>
    list_rbind() |>
    mutate(sparse = n < CFA_MIN_CAT_N | n_psu < CFA_MIN_CAT_PSU)
}

# Merges one item's thin categories until none is left, one per call. thin(x)
#   returns the categories that are too thin. The neighbour with fewer
#   interviews takes the category, which disturbs the distribution least.
merge_thin <- function(x, thin, map_to = NULL) {
  lv = sort(unique(x[!is.na(x)]))
  map_to = map_to %||% set_names(lv, lv)
  bad = thin(x)
  if (!length(bad) || length(lv) < 2) return(list(x = x, map_to = map_to))
  n = tabulate(match(x, lv), length(lv))
  i = match(bad[which.min(n[match(bad, lv)])], lv)
  near = intersect(c(i - 1L, i + 1L), seq_along(lv))
  to = lv[near[which.min(n[near])]]
  from = lv[i]
  x[!is.na(x) & x == from] = to
  map_to[map_to == from] = to
  merge_thin(x, thin, map_to)
}

# thin_of(item) returns that item's thin() function. Categories come back as
#   consecutive integers. merged has one row per original category that moved.
collapse_items <- function(dat, items, thin_of) {
  done = map(set_names(items), function(it)
    merge_thin(as.integer(dat[[it]]), thin_of(it)))
  gone = keep(items, function(it) length(unique(done[[it]]$map_to)) < 2)
  if (length(gone))
    stop("After merging response categories that almost nobody chose, these ",
         "items have only one answer left and cannot measure anything: ",
         paste(gone, collapse = ", "), ". Leave them out of the battery.",
         call. = FALSE)

  dat[items] = map(done, function(z) match(z$x, sort(unique(z$map_to))))
  list(dat = dat,
       merged = imap(done, function(z, it) {
         groups = sort(unique(z$map_to))
         size = table(z$map_to)
         tibble(item = it, from = as.integer(names(z$map_to)),
                into = map_chr(z$map_to, function(g)
                  paste(names(z$map_to)[z$map_to == g], collapse = "+")),
                new_code = match(z$map_to, groups)) |>
           filter(as.integer(size[as.character(z$map_to)]) > 1)
       }) |> list_rbind(),
       cats = map_int(done, function(z) length(unique(z$map_to))))
}

collapse_sparse <- function(dat, items, psu, strata = NULL) {
  unit = paste(strata %||% "", psu)
  collapse_items(dat, items, function(it) function(x) {
    ok = !is.na(x)
    n = tapply(x[ok], x[ok], length)
    k = tapply(unit[ok], x[ok], n_distinct)
    as.integer(names(n))[n < CFA_MIN_CAT_N | k < CFA_MIN_CAT_PSU]
  })
}

# The same question asked of the replicate weights directly: which categories
#   have no weight left in at least one replicate.
vanishing_categories <- function(x, Wm) {
  lv = sort(unique(x[!is.na(x)]))
  lv[map_lgl(lv, function(v)
    any(colSums(Wm[!is.na(x) & x == v, , drop = FALSE]) <= 0))]
}

# Every model is fitted with std.lv = TRUE: factor variances, or the residual
#   variances of first-order factors, are fixed to one. The reference anchors
#   each factor with a marker loading instead, which holds a cold refit's sign.
#   In a bifactor model a marker can have a specific loading near zero, and
#   fixing that to one makes the factor's scale explode in some replicates.
#   Here the sign is settled afterwards, by orient_solution().

# Returns a list, not the lavaan object, because the sign of each factor and
#   what was fitted have to travel with it:
#   fit       the lavaan object, signs as lavaan left them
#   spec, items, ordered, missing, extra   what was fitted
#   rows      which rows of dat were used (a zero weight is an absent row)
#   flip      +1 or -1 per factor: multiply lavaan's sign by it
#   ref       the oriented solution, which replicates are aligned to
#   converged, warnings
#   fixed     what is settled once, on the full sample, and handed to every
#             other fit of the same model (replicates, groups):
#             tie    sign of each two-item specific factor's second loading
#             scale  for continuous items, what each is divided by
#   identified  whether the answers settle the parameters; NA when not asked,
#             which is so for light fits (check_identified())
#   weak, rival  bifactor only, and warnings, not refusals: the answers settle
#             it only weakly, or another start ends in other loadings that fit
#             at least as well (has_rival())

# Continuous items are divided by their weighted standard deviation in the full
#   sample. The solution read off is standardised either way, but loadings that
#   are held equal are equal in the units the model is fitted in, so without
#   this the answer would depend on whether an item is in dollars or in cents.
#   The same constants serve every replicate: they are units, not estimates.

# Zero weights. lavaan 0.7.2 accepts them and the estimates are those of the
#   rows with weight (checked for WLSMV, MLR and FIML to 1e-6), but it counts
#   the empty rows in the sample size and so in the chi-square. They are
#   dropped here, so an absent row and a zero-weight row are the same thing in
#   everything that is returned.

# light = TRUE is the replicate refit: no standard errors, no test. The point
#   estimates are the same.
# covars names further columns of dat that extra uses.
# like is a fit of the same rows, weights, items and covars: its sample
#   statistics are reused, which for ordinal items with covariates is nearly
#   all of the time a fit takes.
fit_cfa <- function(dat, w, spec, items, ordered = TRUE, start = NULL,
                    light = FALSE, extra = NULL, covars = character(0),
                    missing = NULL, like = NULL, fixed = NULL) {
  if (length(w) != nrow(dat))
    stop("There are ", length(w), " weights for ", nrow(dat), " respondents.",
         call. = FALSE)
  problems = check_spec(spec, items, ordered)
  if (length(problems)) stop(paste(problems, collapse = " "), call. = FALSE)

  d = as.data.frame(map(as.list(dat)[c(items, covars)], as.numeric))
  gaps = is.na(as.matrix(d[items]))
  if (ordered && any(gaps))
    stop("Items treated as ordered categories are fitted on respondents who ",
         "answered every item, and ", sum(rowSums(gaps) > 0), " of these did ",
         "not. Restrict the analysis to complete cases.", call. = FALSE)
  if (any(rowSums(!gaps) == 0))
    stop(sum(rowSums(!gaps) == 0), " respondents answered none of the items. ",
         "Leave them out of the analysis.", call. = FALSE)
  # Decided once on the full sample and handed to the replicates, so all of
  #   them use one estimator.
  missing = missing %||% if (any(gaps)) "fiml" else "listwise"

  rows = which(!is.na(w) & w > 0)
  d$.w = w
  d = d[rows, , drop = FALSE]

  if (!ordered) {
    fixed$scale = fixed$scale %||% weighted_sd(d[items], d$.w)
    d[items] = map2(d[items], fixed$scale[items], `/`)
  }
  fixed$tie = fixed$tie %||% settle_ties(d, spec, items, ordered, missing)

  model = paste(c(cfa_syntax(spec, items, fixed$tie), extra), collapse = "\n")
  args = c(
    list(model, data = d, sampling.weights = ".w", std.lv = TRUE,
         orthogonal = spec$type == "bifactor"),
    if (ordered) list(estimator = "WLSMV", ordered = items)
    else list(estimator = "MLR", missing = missing),
    if (light) list(se = "none", test = "none", baseline = FALSE),
    if (!is.null(start))
      list(start = if (inherits(start, "lavaan")) start else start$fit))
  slots = if (!is.null(like)) list(slotSampleStats = like$fit@SampleStats,
                                   slotData = like$fit@Data)

  said = character(0)
  run = function(a) withCallingHandlers(
    do.call(lavaan::cfa, a),
    warning = function(cnd) {
      said <<- c(said, str_squish(conditionMessage(cnd)))
      invokeRestart("muffleWarning")
    })
  fit = tryCatch(run(c(args, slots)), error = function(e) e)
  if (inherits(fit, "error") && !is.null(slots))
    fit = tryCatch(run(args), error = function(e) e)
  if (inherits(fit, "error"))
    stop("This model could not be fitted: ",
         str_squish(conditionMessage(fit)), call. = FALSE)

  m = list(fit = fit, spec = spec, items = items, ordered = ordered,
           missing = missing, extra = extra, fixed = fixed, rows = rows,
           n = nrow(dat), identified = NA,
           converged = isTRUE(lavaan::lavInspect(fit, "converged")),
           warnings = unique(said))
  # A run that did not converge may have no solution to read. It is returned as
  #   what it is, with nothing in ref, and every function that needs a solution
  #   refuses it.
  sol = tryCatch(orient_solution(read_solution(m)), error = function(e) e)
  if (inherits(sol, "error")) {
    if (m$converged) stop(sol)
    return(m)
  }
  m$flip = sol$flip
  m$ref = sol[c("L", "gamma", "key")]
  if (light) return(m)
  m = check_identified(m)
  m$rival = isTRUE(m$identified) && has_rival(m, dat, w)
  m
}

# Of each column of X, using the answers there are.
weighted_sd <- function(X, w) map_dbl(as.list(X), function(x) {
  ok = !is.na(x)
  s = sqrt(sum(w[ok] * (x[ok] - sum(w[ok] * x[ok]) / sum(w[ok]))^2) / sum(w[ok]))
  if (is.finite(s) && s > 0) s else 1
})

# Whether the two items of each two-item specific factor go together (1) or run
#   opposite ways (-1) once the general factor is taken out. Two equal loadings
#   can only add to a correlation, so the sign has to be known before the model
#   is written. It is the sign of the residual correlation in the same model
#   with the pair freed in place of the factor, which fits exactly as well.
# d is what fit_cfa() fits: rows with weight, weight in .w, items rescaled.
settle_ties <- function(d, spec, items, ordered, missing) {
  tied = tied_factors(spec)
  if (!length(tied)) return(NULL)
  pair = factor_indicators(spec)[tied]
  freed = spec
  freed$factors = spec$factors[setdiff(names(spec$factors), tied)]
  freed$free = c(spec$free, map_chr(pair, paste, collapse = " ~~ "))
  fit = tryCatch(suppressWarnings(do.call(lavaan::cfa, c(
    list(cfa_syntax(freed, items), data = d, sampling.weights = ".w",
         std.lv = TRUE, orthogonal = TRUE, se = "none", test = "none",
         baseline = FALSE),
    if (ordered) list(estimator = "WLSMV", ordered = items)
    else list(estimator = "MLR", missing = missing)))), error = function(e) NULL)
  left = if (!is.null(fit) && isTRUE(lavaan::lavInspect(fit, "converged")))
    map_dbl(pair, function(x) unclass(lavaan::lavInspect(fit, "std")$theta)[x[1], x[2]])
  if (is.null(left) || !all(is.finite(left)))
    stop("It could not be settled whether the two items of ",
         paste(tied, collapse = ", "), " go together or run opposite ways ",
         "beyond the general factor. Leave them on the general factor alone, ",
         "or give the specific factor a third item.", call. = FALSE)
  if_else(left < 0, -1, 1) |> set_names(tied)
}

# Local identification, by the rank of the Jacobian: how the model's thresholds
#   and correlations move with each free parameter, inside the space the
#   equality constraints leave. Columns are brought to length one, so units do
#   not matter. A direction in which nothing moves is a set of parameters that
#   can change together without changing the fit. lavaan warns about most such
#   models and returns one of their solutions all the same; every replicate
#   started from it stays beside it, so the intervals would come out narrow.
identification_ratio <- function(fit) {
  D = unclass(lavaan::lavInspect(fit, "delta"))
  if (fit@Model@eq.constraints) D = D %*% fit@Model@eq.constraints.K
  if (!all(is.finite(D)) || ncol(D) > nrow(D)) return(0)
  s = svd(sweep(D, 2, pmax(sqrt(colSums(D^2)), 1e-12), "/"), nu = 0, nv = 0)$d
  min(s) / max(s)
}

# A bifactor model can have a solution of its own on paper and still have two on
#   these data, when the specific factors carry next to nothing or their
#   loadings run in proportion to the general ones. The replicates start from
#   the solution in hand and would rarely find the other. So the full sample is
#   fitted twice more, each time from starting values that give one specific
#   factor's items to the general factor and take the others' away. TRUE when
#   that ends somewhere else and fits at least as well, possible or not. It is
#   a warning: the model is still given its intervals and can be accepted.
has_rival <- function(m, dat, w) {
  if (m$spec$type != "bifactor") return(FALSE)
  pt = as.data.frame(lavaan::parTable(m$fit))
  pt$start = NULL
  fac = names(m$spec$factors)
  general = pt$op == "=~" & pt$lhs == m$spec$general
  specific = pt$op == "=~" & pt$lhs %in% fac
  fx = function(z) lavaan::lavInspect(z$fit, "optim")$fx
  some(m$spec$factors[1:2], function(it) {
    from = pt
    size = case_when(general ~ if_else(pt$rhs %in% it, 0.85, 0.35),
                     specific ~ if_else(pt$rhs %in% it, 0.2, 0.6))
    from$est = if_else(general | specific, size * sign_of(pt$est), pt$est)
    other = tryCatch(fit_cfa(dat, w, m$spec, m$items, m$ordered, light = TRUE,
                             start = list(fit = from), extra = m$extra,
                             missing = m$missing, fixed = m$fixed),
                     error = function(e) NULL)
    if (is.null(other$ref) || !other$converged) return(FALSE)
    L = orient_solution(read_solution(other), m$ref)$L
    fx(other) <= fx(m) + 1e-6 && max(abs(L - m$ref$L)) > 0.1
  })
}

# A bifactor model is refused only below CFA_IDENT_HARD; between that and
#   CFA_IDENT_TOL it is weak, which is a warning. Every other structure is
#   refused below CFA_IDENT_TOL.
check_identified <- function(m) {
  if (!m$converged) return(m)
  r = identification_ratio(m$fit)
  soft = identical(m$spec$type, "bifactor")
  m$identified = r >= if (soft) CFA_IDENT_HARD else CFA_IDENT_TOL
  m$weak = soft && m$identified && r < CFA_IDENT_TOL
  m
}

# What to be told about a bifactor model the answers settle only weakly, or
#   that has a second solution: warnings, in sentences. NULL when neither.
BIFACTOR_HELP <- paste("More items on the specific factors, another specific factor or an item",
                       "on the general factor alone would help; so would a simpler structure.")
weak_words <- function(m, with_help = TRUE) {
  said = c(
    if (isTRUE(m$weak)) paste(
      "These answers settle this model only weakly. What is general and what is specific can",
      "shift a good deal with hardly any change in how well it fits. Read the loadings, and",
      "everything that rests on the split between general and specific, with care; the",
      "intervals may be narrower than they should be."),
    if (isTRUE(m$rival)) paste(
      "Started from other values, this model ends in a different set of loadings that fits at",
      "least as well. What is shown is one of those solutions, so do not rest a conclusion on",
      "how it splits general from specific."))
  if (length(said) && with_help) c(said, BIFACTOR_HELP) else said
}


# ---- engine_05_theta ---------------------------------------------------

# Section 5 is what is read off a fit. Everything comes from the standardised
#   solution, so every loading, correlation and coefficient is on the scale a
#   reader uses and its replicate interval is an interval on that scale.
#______________________________________________________________________________

# The standardised solution as plain matrices.
#   L      items by the factors that have items (bifactor: general first)
#   gamma  loadings of first-order factors on the general factor, or NULL
#   general  the general factor's name, or NULL
#   Phi    correlations of the factors in L
#   Theta  standardised residual covariances
#   tau    thresholds per item, or NULL
#   sd     implied item standard deviations, in the answers' own units (1 for
#          ordered items)
#   factors  the items of each factor, cross-loadings left out
#   R_obs  the observed correlations the model was fitted to
read_solution <- function(m) {
  std = lavaan::lavInspect(m$fit, "std")
  its = m$items
  fac = names(m$spec$factors)
  cols = c(if (m$spec$type == "bifactor") m$spec$general, fac)
  L = unclass(std$lambda)[its, cols, drop = FALSE]
  gamma = if (m$spec$type == "second_order")
    set_names(unclass(std$beta)[fac, m$spec$general], fac)

  Phi = if (!is.null(gamma)) tcrossprod(gamma) + diag(1 - gamma^2, length(gamma))
        else unclass(std$psi)[cols, cols, drop = FALSE]
  dimnames(Phi) = list(cols, cols)

  S = unclass(lavaan::lavInspect(m$fit, "sampstat")$cov)
  list(L = L, gamma = gamma, general = m$spec$general, factors = m$spec$factors,
       Phi = Phi,
       Theta = unclass(std$theta)[its, its, drop = FALSE],
       tau = if (m$ordered) {
         tau = unclass(std$tau)
         split(as.numeric(tau), factor(sub("\\|t[0-9]+$", "", rownames(tau)), its))
       },
       sd = if (m$ordered) set_names(rep(1, length(its)), its)
            else sqrt(diag(unclass(lavaan::lavInspect(m$fit, "implied")$cov)[its, its])) *
              m$fixed$scale[its],
       R_obs = if (all(its %in% colnames(S))) stats::cov2cor(S[its, its]))
}

# Signs. A factor and its mirror image fit equally well. Without a reference
#   each factor points the way that makes its loadings sum to a positive
#   number. With one, a factor whose loadings run against the reference's is
#   reflected, and everything it touches goes with it.
#   Loadings that cancel out (a and -a) have no such sum; the first one is then
#   made positive.
# key is the direction each item counts in each summed score: score_keys(). It
#   is fixed by the full sample.
orient_solution <- function(sol, ref = NULL) {
  toward = function(l) if (abs(sum(l)) > 0.01 * sum(abs(l))) sum(l) else l[l != 0][1] %||% 1
  f = if (is.null(ref)) sign_of(apply(sol$L, 2, toward)) else sign_of(colSums(sol$L * ref$L))
  sol$L = sweep(sol$L, 2, f, "*")
  sol$Phi = sol$Phi * tcrossprod(f)
  flip = set_names(f, colnames(sol$L))

  if (!is.null(sol$gamma)) {
    gam = sol$gamma * f
    fg = sign_of(sum(if (is.null(ref)) gam else gam * ref$gamma))
    sol$gamma = gam * fg
    flip = c(flip, set_names(fg, sol$general))
  }
  sol$flip = flip
  sol$key = ref$key %||% score_keys(sol)
  sol
}

sign_of <- function(x) if_else(!is.na(x) & x < 0, -1, 1)

# Which items count in reverse, one column per summed score: total, and one for
#   each factor's own items. An item has a direction only with respect to what
#   a score is meant to measure, so one item can count forwards in one score
#   and in reverse in another.
#   total, with a general factor   the sign of the item's general loading (in a
#                                  second-order model, the loading that reaches
#                                  it through its own factor)
#   total, without one             the sign of the item's loading on its own
#                                  factor, and that whole factor is turned if it
#                                  runs against the others: if its weight on the
#                                  first principal component of the factor
#                                  correlations is negative. The component is
#                                  taken in the direction that leaves most items
#                                  as they are.
#   a factor's score               the sign of the item's loading on that factor
# sol is an oriented solution.
score_keys <- function(sol) {
  fac = names(sol$factors)
  L = sol$L
  own = apply(L[, fac, drop = FALSE], 2, sign_of)
  dimnames(own) = list(rownames(L), fac)
  total = if (!is.null(sol$gamma)) sign_of(drop(L %*% sol$gamma))
    else if (!setequal(colnames(L), fac)) sign_of(L[, sol$general])
    else {
      v = eigen(sol$Phi, symmetric = TRUE)$vectors[, 1]
      home = match(rownames(L), unlist(sol$factors, use.names = FALSE))
      home = rep(seq_along(fac), lengths(sol$factors))[home]
      way = sum(sign_of(v)[home])
      v = v * sign_of(if (way == 0) v[1] else way)
      # A weight of next to nothing is a factor unrelated to the others: left as it is.
      own[cbind(seq_len(nrow(L)), home)] * if_else(v < -0.05, -1, 1)[home]
    }
  cbind(total = total, own)
}

# The items that count in reverse, one row per score and item. A factor's score
#   takes only the factor's own items; one factor alone has only the total.
reversed_items <- function(key, spec) {
  scores = c(list(total = rownames(key)), if (length(spec$factors) > 1) spec$factors)
  imap(scores, function(it, s) tibble(score = s, item = it[key[it, s] < 0])) |>
    list_rbind()
}

# One set of formulas for both hierarchical models. The Schmid-Leiman
#   transformation splits a second-order model's item loadings into the part
#   through the general factor and the part of the first-order factor that the
#   general factor does not explain; a bifactor model has them already. NULL
#   for a model with no general factor.
schmid_leiman <- function(sol, spec) {
  fac = names(spec$factors)
  if (spec$type == "bifactor")
    return(list(general = sol$L[, spec$general],
                specific = sol$L[, fac, drop = FALSE]))
  if (spec$type != "second_order") return(NULL)
  list(general = drop(sol$L %*% sol$gamma),
       specific = sweep(sol$L, 2, sqrt(pmax(1 - sol$gamma^2, 0)), "*"))
}

# The covariances of the ORDINAL SCORES 1..C implied by correlations R between
#   the normal variables behind them, cut at tau. This is the ingredient of
#   Green and Yang (2009): with R the common part of the model it is the
#   numerator of omega, with R the whole model it is the denominator.
# Every pair of thresholds of every pair of items goes to pbivnorm in one call.
ordinal_cov <- function(tau, R) {
  th = unlist(tau, use.names = FALSE)
  own = rep(seq_along(tau), lengths(tau))
  a = rep(seq_along(th), each = length(th))
  b = rep(seq_along(th), length(th))
  up = own[a] <= own[b]
  a = a[up]; b = b[up]
  r = R[cbind(own[a], own[b])]
  whole = r >= 1 - 1e-10
  joint = numeric(length(r))
  joint[whole] = pnorm(pmin(th[a[whole]], th[b[whole]]))
  # An inadmissible replicate can imply a correlation beyond one.
  joint[!whole] = pbivnorm::pbivnorm(th[a[!whole]], th[b[!whole]],
                                     pmax(r[!whole], -1 + 1e-10))
  p = length(tau)
  cell = factor((own[b] - 1) * p + own[a], levels = seq_len(p * p))
  G = matrix(as.numeric(tapply(joint - pnorm(th[a]) * pnorm(th[b]), cell, sum,
                               default = 0)), p, p)
  G + t(G) - diag(diag(G), p)
}

# Everything reported, as one named vector on the standardised, sign-aligned
#   solution. Names, which theta_frame() reads back:
#   load:<factor>=~<item>    loadings, and second-order loadings
#   sl:<factor>=~<item>      second-order model only: Schmid-Leiman loadings
#   cor:<f1>~~<f2>           factor correlations
#   rescor:<a>~~<b>          freed residual correlations
#   rel:<measure>:<score>    omega, omega_h (general factor only), omega_hs
#                            (specific factor only); score is total or a factor
#   idx:ecv:total, idx:h:<factor>
#   h2:<item>                the share of an item the factors explain
#   resid:<a>~~<b>           observed minus implied correlation
#   fit:srmr
# PUC is not here: it is a count of item pairs, the same in every replicate.
#   puc() gives it.
# ref is a full-sample fit's $ref. sol is an oriented solution already in hand.
cfa_theta <- function(m, ref = NULL, sol = NULL) {
  sol = sol %||% orient_solution(read_solution(m), ref %||% m$ref)
  spec = m$spec
  its = m$items
  fac = names(spec$factors)
  p = length(its)
  ind = factor_indicators(spec)
  if (spec$type == "bifactor") ind = c(set_names(list(its), spec$general), ind)
  sl = schmid_leiman(sol, spec)

  pairs = which(upper.tri(diag(p)), arr.ind = TRUE)
  pairs = pairs[order(pairs[, 1], pairs[, 2]), , drop = FALSE]
  pair_nm = paste0(its[pairs[, 1]], "~~", its[pairs[, 2]])

  common = sol$L %*% sol$Phi %*% t(sol$L)
  implied = common + sol$Theta

  loads = unlist(unname(imap(ind, function(it, f)
    set_names(sol$L[it, f], paste0("load:", f, "=~", it)))))
  second = if (!is.null(sol$gamma))
    set_names(sol$gamma, paste0("load:", spec$general, "=~", fac))
  indirect = if (spec$type == "second_order") c(
    set_names(sl$general, paste0("sl:", spec$general, "=~", its)),
    unlist(unname(imap(ind, function(it, f)
      set_names(sl$specific[it, f], paste0("sl:", f, "=~", it))))))

  cors = if (spec$type == "correlated") {
    fp = t(combn(fac, 2))
    set_names(sol$Phi[fp], paste0("cor:", fp[, 1], "~~", fp[, 2]))
  }
  fr = filter(parse_free(spec$free), op == "~~")
  rescor = if (nrow(fr)) {
    ij = cbind(fr$lhs, fr$rhs)
    v = diag(sol$Theta)
    set_names(sol$Theta[ij] / sqrt(pmax(v[fr$lhs] * v[fr$rhs], 1e-12)),
              paste0("rescor:", fr$lhs, "~~", fr$rhs))
  }

  # Reliability of summed scores, on the scale the scores are observed on.
  #   score_cov() is the covariance matrix of the item scores that a set of
  #   correlations implies; omega is the share of a sum's variance that a
  #   source accounts for. Each score has its own reverse-scored items.
  score_cov = function(R) if (m$ordered) ordinal_cov(sol$tau, R)
                          else R * tcrossprod(sol$sd)
  full = implied
  diag(full) = 1
  V_all = score_cov(full)
  V_common = score_cov(common)
  share = function(V, it, score) {
    i = match(it, its)
    k = tcrossprod(sol$key[it, score])
    sum(V[i, i] * k) / sum(V_all[i, i] * k)
  }
  omega = c(set_names(share(V_common, its, "total"), "rel:omega:total"),
            if (length(fac) > 1)
              set_names(map_dbl(fac, function(f) share(V_common, spec$factors[[f]], f)),
                        paste0("rel:omega:", fac)))
  omega_h = if (!is.null(sl)) c(
    set_names(share(score_cov(tcrossprod(sl$general)), its, "total"), "rel:omega_h:total"),
    set_names(map_dbl(fac, function(f)
      share(score_cov(tcrossprod(sl$specific[, f])), spec$factors[[f]], f)),
      paste0("rel:omega_hs:", fac)))

  # H = 1 / (1 + 1 / sum(l^2 / (1 - l^2))). A loading at or beyond one makes
  #   the sum infinite and H one.
  h_of = function(l) if (any(l^2 >= 1)) 1 else {
    s = sum(l^2 / (1 - l^2))
    s / (1 + s)
  }
  h_loads = if (is.null(sl)) sol$L
            else cbind(set_names(tibble(sl$general), spec$general),
                       as.data.frame(sl$specific))
  idx = c(if (!is.null(sl))
            c("idx:ecv:total" = sum(sl$general^2) /
                (sum(sl$general^2) + sum(sl$specific^2))),
          set_names(map_dbl(as.data.frame(h_loads), h_of),
                    paste0("idx:h:", colnames(h_loads))))

  r = (sol$R_obs - implied)[pairs]
  c(loads, second, indirect, cors, rescor, omega, omega_h, idx,
    set_names(diag(common), paste0("h2:", its)),
    set_names(r, paste0("resid:", pair_nm)),
    # Over p(p + 1) / 2 elements, the diagonal among them: lavaan's
    #   srmr_bentler_nomean, in correlations and with the means left out. For
    #   ordered items its plain srmr is the same number; for continuous items
    #   with answers missing that one counts the means too.
    "fit:srmr" = sqrt(sum(r^2) / (p * (p + 1) / 2)))
}

# The percentage of uncontaminated correlations, as a proportion: item pairs
#   whose correlation reflects the general factor alone. A pair that shares a
#   narrower factor through a cross-loading is not one of them.
puc <- function(spec, items) {
  if (!has_general(spec)) return(NA_real_)
  on = map(factor_indicators(spec), function(x) items %in% x)
  shared = reduce(map(on, function(x) outer(x, x, "&")), `|`)
  1 - mean(shared[upper.tri(shared)])
}

# Reads theta's names back into columns. a and b are the two ends: factor and
#   item for a loading, the two factors or items for a correlation, the score
#   or factor for a coefficient. scale is the one theta_ci() uses.
theta_frame <- function(nm, spec) {
  parts = str_match(nm, "^([a-z0-9]+):(.*)$")
  key = parts[, 2]
  rest = parts[, 3]
  two = str_split_fixed(rest, "=~|~~", 2)
  coef = str_split_fixed(rest, ":", 2)
  is_coef = key %in% c("rel", "idx")
  tibble(name = nm,
         kind = case_when(
           key == "load" & two[, 2] %in% names(spec$factors) ~ "second_order",
           key == "load" ~ "loading",
           key == "sl" ~ "schmid_leiman",
           key == "cor" ~ "factor_correlation",
           key == "rescor" ~ "residual_correlation",
           key == "rel" ~ "reliability",
           key == "idx" ~ "index",
           key == "h2" ~ "communality",
           key == "resid" ~ "residual",
           TRUE ~ "fit"),
         measure = case_when(is_coef ~ coef[, 1], key == "fit" ~ rest,
                             TRUE ~ NA_character_),
         a = case_when(is_coef ~ coef[, 2], key == "fit" ~ NA_character_,
                       TRUE ~ two[, 1]),
         b = if_else(two[, 2] == "", NA_character_, two[, 2]),
         scale = case_when(key %in% c("load", "sl", "cor", "rescor") ~ "z",
                           key %in% c("rel", "idx", "h2") ~ "logit",
                           TRUE ~ "plain"))
}

# The loading table: what the names are drafted from and the first thing an
#   analyst reads. For a second-order model the general factor has no items of
#   its own, so its rows are the loadings that reach the items through the
#   first-order factors.
loading_table <- function(m) {
  th = cfa_theta(m)
  fr = theta_frame(names(th), m$spec) |> mutate(loading = unname(th))
  gen = if (has_general(m$spec)) m$spec$general else NA_character_
  fr |>
    filter(kind == "loading" | (kind == "schmid_leiman" & a == gen)) |>
    transmute(factor = a, item = b, loading,
              role = case_when(
                a == gen ~ "general",
                map2_lgl(a, b, function(f, i) i %in% m$spec$factors[[f]]) ~
                  if (m$spec$type == "bifactor") "specific" else "factor",
                TRUE ~ "cross_loading")) |>
    arrange(match(factor, spec_factors(m$spec)), match(item, m$items))
}

# Problems that make a solution impossible rather than merely poor, and one that
#   is not about the solution at all: a model the answers cannot settle, whose
#   solution is one of many that fit equally well (identified is then FALSE).
# With factor variances fixed to one, a first-order factor that the general
#   factor explains completely does not show as a negative variance: its
#   loading runs off towards one instead. That is caught here by name.
cfa_admissible <- function(m, sol = NULL) {
  if (!m$converged)
    return(list(ok = FALSE, problems = "The estimation did not converge.",
                identified = NA))
  sol = sol %||% orient_solution(read_solution(m), m$ref)
  high = which(abs(sol$L) > 1 + 1e-6, arr.ind = TRUE)
  neg = names(which(diag(sol$Theta) < -1e-6))
  eig = eigen(sol$Phi, symmetric = TRUE, only.values = TRUE)$values
  swallowed = names(which(abs(sol$gamma %||% 0) >= 1 - CFA_BOUND_TOL))
  problems = c(
    if (isFALSE(m$identified)) paste0(
      "The data cannot settle this model: more than one set of loadings fits equally well.",
      if (m$spec$type == "bifactor") paste0(" ", BIFACTOR_HELP)),
    if (nrow(high)) paste0("A loading is larger than one: ",
      paste(colnames(sol$L)[high[, 2]], "on", rownames(sol$L)[high[, 1]],
            collapse = ", "), "."),
    if (length(neg)) paste0("The unexplained part of an item is negative: ",
                            paste(neg, collapse = ", "), "."),
    if (is.null(sol$gamma) && min(eig) < 1e-6)
      "The factors' correlations cannot all hold at once: two factors are the same one, or nearly.",
    if (length(swallowed)) paste0("The general factor explains all of: ",
      paste(swallowed, collapse = ", "), ". Nothing is left of it as a factor of its own."))
  list(ok = !length(problems), problems = problems %||% character(0),
       identified = m$identified, cautions = weak_words(m) %||% character(0))
}

# Reads fit measures by preference: the first of the names that has a value.
#   lavaan warns when a robust version cannot be computed; the next name on the
#   list then answers. Only the names in want are computed: with answers
#   missing, the robust versions of an overfitted exploratory model can take a
#   minute to fail.
fit_measures <- function(fit, want) {
  fm = tryCatch(suppressWarnings(lavaan::fitMeasures(fit, want)),
                error = function(e) numeric(0))
  function(nm) {
    v = as.numeric(fm[intersect(nm, names(fm))])
    v = v[is.finite(v)]
    if (length(v)) v[1] else NA_real_
  }
}

fit_suffix <- function(ordered)
  if (ordered) c(".scaled", ".robust", "") else c(".robust", ".scaled", "")

# One row. cfi, tli and rmsea rest on the chi-square, which is weighted but
#   does not know about clusters or strata; basis says which version they are.
#   With df = 0 a model fits by construction and they say nothing.
fit_table <- function(m) {
  kind = fit_suffix(m$ordered)
  pick = fit_measures(m$fit, c("npar", "chisq", "chisq.scaled", "df", "df.scaled",
                               outer(c("cfi", "tli", "rmsea"), kind, paste0)))
  adm = cfa_admissible(m)
  tibble(converged = m$converged, admissible = adm$ok, identified = adm$identified,
         problems = paste(adm$problems, collapse = " "),
         n = length(m$rows), npar = pick("npar"),
         chisq = pick(c("chisq.scaled", "chisq")),
         df = pick(c("df.scaled", "df")),
         cfi = pick(paste0("cfi", kind)), tli = pick(paste0("tli", kind)),
         rmsea = pick(paste0("rmsea", kind)),
         srmr = if (m$converged) unname(cfa_theta(m)["fit:srmr"]) else NA_real_,
         basis = if (m$ordered) "scaled" else "robust")
}

# Modification indices, as a ranking of what could be freed. They ignore the
#   clustering, so no cut-off goes with them. free is the entry to add to
#   spec$free. epc_std is the change expected in the parameter, standardised.
mi_table <- function(m, n = 15L) {
  empty = tibble(free = character(0), kind = character(0), lhs = character(0),
                 rhs = character(0), mi = numeric(0), epc_std = numeric(0))
  mi = tryCatch(suppressWarnings(as.data.frame(
    lavaan::modindices(m$fit))), error = function(e) NULL)
  if (is.null(mi) || !nrow(mi)) return(empty)
  fac = names(m$spec$factors)
  out = as_tibble(mi) |>
    filter((op == "~~" & lhs %in% m$items & rhs %in% m$items) |
             (op == "=~" & lhs %in% fac & rhs %in% m$items),
           is.finite(mi)) |>
    transmute(free = paste(lhs, op, rhs),
              kind = if_else(op == "=~", "cross_loading", "residual_correlation"),
              lhs, rhs, mi = as.numeric(mi),
              epc_std = as.numeric(sepc.all) *
                if_else(op == "=~", m$flip[lhs], 1, missing = 1)) |>
    arrange(desc(mi))
  # Freeing some of these is not possible (the two items of a two-item factor),
  #   and a suggestion the check would refuse is not one to show.
  base = check_spec(m$spec, m$items)
  ok = map_lgl(out$free, function(f) {
    s = m$spec
    s$free = c(s$free, f)
    !length(setdiff(check_spec(s, m$items), base))
  })
  head(out[ok, ], n)
}


# ---- engine_06_replicates ----------------------------------------------

# Section 6 puts intervals on everything above, by refitting the model under
#   every replicate weight.
#______________________________________________________________________________

# m is the full-sample fit, dat the rows it was fitted on, keep the index of
#   those rows in the full design.

# Returns
#   quantities  one row per quantity: name, kind, measure, a, b, estimate, se,
#               lo, hi, flagged, se_model. se_model is lavaan's own standard
#               error, for the loadings and correlations only. (se / se_model)^2
#               is NOT a design effect. For ordered items lavaan's error leans
#               on the normal variables behind the answers being right: on the
#               demonstration survey it is a fifth to a third below what an
#               ordinary bootstrap of the same rows gives, before any
#               clustering, and the random-group jackknife agrees with the
#               bootstrap.
#   residuals   the residual correlations with t, p and Holm-adjusted p
#   V, theta    the covariance matrix and the estimates it belongs to
#   reversed    items that count in reverse, one row per summed score and item
#               (score is total or a factor); score_keys() has the rule
#   and the replicate counts from replicate_variance().
measurement_se <- function(m, dat, rep_des, keep, tick = NULL) {
  if (sum(keep) != nrow(dat))
    stop("keep selects ", sum(keep), " rows but dat has ", nrow(dat),
         ". They must be the same respondents in the same order, or every ",
         "replicate is weighting the wrong people.", call. = FALSE)
  if (!m$converged)
    stop("The model did not converge on the full sample, so there is nothing ",
         "to put an interval on.", call. = FALSE)
  if (m$ordered) {
    Wm = replicate_weights(rep_des, keep)
    gone = keep(m$items, function(it)
      length(vanishing_categories(as.integer(dat[[it]]), Wm)) > 0)
    if (length(gone))
      stop("A response category of ", paste(gone, collapse = ", "), " was ",
           "chosen only within one sampling unit, so it disappears when that ",
           "unit is left out. Merge it with its neighbour first.", call. = FALSE)
  }

  theta = function(w, cold = FALSE) {
    f = fit_cfa(dat, w, m$spec, m$items, m$ordered, light = TRUE,
                start = if (cold) NULL else m, missing = m$missing,
                fixed = m$fixed)
    if (!f$converged) return(NULL)
    sol = orient_solution(read_solution(f), m$ref)
    structure(cfa_theta(f, sol = sol), ok = cfa_admissible(f, sol)$ok)
  }

  est = cfa_theta(m)
  rv = replicate_variance(rep_des, theta, est, keep = keep, tick = tick)
  df = as.integer(degf(rep_des))
  crit = qt(0.975, df)
  se = sqrt(diag(rv$V))

  q = theta_frame(names(est), m$spec) |>
    mutate(estimate = unname(est), se = unname(se))
  q = bind_cols(q, theta_ci(q$estimate, q$se, crit, q$scale)) |>
    left_join(model_se(m), by = "name") |>
    select(-scale)
  if (has_general(m$spec))
    q = add_row(q, name = "idx:puc:total", kind = "index", measure = "puc",
                a = "total", estimate = puc(m$spec, m$items), flagged = FALSE)

  c(list(quantities = q,
         residuals = residual_tests(q, m$spec, df),
         theta = est),
    rv[setdiff(names(rv), "Theta")],
    list(degf = df,
         warn_failed = rv$failed / rv$replicates > CFA_FAIL_WARN,
         reversed = reversed_items(m$ref$key, m$spec)))
}

# lavaan's own standard errors on the standardised scale, under theta's names.
model_se <- function(m) {
  s = tryCatch(suppressWarnings(as.data.frame(
    lavaan::standardizedSolution(m$fit))), error = function(e) NULL)
  if (is.null(s) || !"se" %in% names(s))
    return(tibble(name = character(0), se_model = numeric(0)))
  fac = names(m$spec$factors)
  as_tibble(s) |>
    filter(op == "=~" | (op == "~~" & lhs != rhs)) |>
    transmute(name = paste0(case_when(op == "=~" ~ "load:",
                                      lhs %in% fac ~ "cor:",
                                      TRUE ~ "rescor:"), lhs, op, rhs),
              se_model = as.numeric(se))
}

# The design-based evidence on local fit: does what is left of a correlation
#   differ from zero. A pair that was freed fits by construction, and so does
#   every pair of a model with no degrees of freedom; those have no test.
residual_tests <- function(q, spec, df) {
  fr = filter(parse_free(spec$free), op == "~~")
  freed = c(paste0(fr$lhs, "~~", fr$rhs), paste0(fr$rhs, "~~", fr$lhs))
  q |>
    filter(kind == "residual") |>
    mutate(tested = !paste0(a, "~~", b) %in% freed & is.finite(se) & se > 1e-6,
           t = if_else(tested, estimate / se, NA_real_),
           p = 2 * pt(-abs(t), df),
           p_adj = p.adjust(p, "holm")) |>
    select(item_a = a, item_b = b, resid = estimate, se, lo, hi, t, p, p_adj) |>
    arrange(desc(abs(resid)))
}


# ---- engine_07_search --------------------------------------------------

# Section 7 is the evidence on structure before one is specified. Nothing in
#   it selects.
#______________________________________________________________________________

# Runs f() from a seed and puts the session's random numbers back afterwards.
seeded <- function(seed, f) {
  env = globalenv()
  kinds = RNGkind()
  old = if (exists(".Random.seed", env, inherits = FALSE))
    get(".Random.seed", env, inherits = FALSE)
  on.exit({
    do.call(RNGkind, as.list(kinds))
    if (is.null(old)) rm(".Random.seed", envir = env)
    else assign(".Random.seed", old, envir = env)
  })
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion",
           sample.kind = "Rejection")
  f()
}

# Weighted correlations: polychoric for ordered items, Pearson otherwise, full
#   information maximum likelihood when some answers are missing. There is no
#   fallback from one to the other: they are different quantities.
wcor <- function(dat, w, items, ordered = TRUE) {
  d = as.data.frame(map(as.list(dat)[items], as.numeric))
  d$.w = w
  d = d[!is.na(w) & w > 0, , drop = FALSE]
  R = suppressWarnings(lavaan::lavCor(
    d, ordered = if (ordered) items, sampling.weights = ".w", output = "cor",
    missing = if (!ordered && anyNA(d)) "ml" else "listwise"))
  R = matrix(as.numeric(R), nrow(R), dimnames = dimnames(unclass(R)))
  if (!setequal(colnames(R), items))
    stop("The correlations came back for ", paste(colnames(R), collapse = ", "),
         " rather than for the items.", call. = FALSE)
  R[items, items]
}

eigenvalues_of <- function(R)
  eigen(R, symmetric = TRUE, only.values = TRUE)$values

# The median design effect of the item means: the replicate variance over the
#   variance a simple random sample of the same size would have. The same
#   figure as svymean(deff = "replace"), from the replicate weights directly.
item_deff <- function(dat, w, items, rep_des, keep) {
  X = as.matrix(as.data.frame(map(as.list(dat)[items], as.numeric)))
  ok = !is.na(X)
  X0 = replace(X, !ok, 0)
  mean_of = function(w) colSums(w * X0) / colSums(w * ok)
  est = mean_of(w)
  v = diag(replicate_variance(rep_des, mean_of, est, keep = keep)$V)
  n = colSums(ok)
  s2 = colSums(w * ok * sweep(X0, 2, est)^2) / colSums(w * ok) * n / (n - 1)
  set_names(v / (s2 / n), items)
}

# Eigenvalues of data with no structure at all, at rows as many as the
#   effective sample size. Polychoric correlations are noisier than ordinary
#   ones, so each draw is cut at the observed weighted proportions and read
#   back with the same estimator; a threshold from continuous data would be too
#   easy to clear.
parallel_eigen <- function(dat, w, items, ordered, n_rows, n_pa, seed) {
  cuts = if (ordered) map(set_names(items), function(it) {
    p = tapply(w, as.integer(dat[[it]]), sum)
    qnorm(head(cumsum(p) / sum(p), -1))
  })
  draws = seeded(seed, function() map(seq_len(n_pa), function(i) {
    Z = matrix(rnorm(n_rows * length(items)), n_rows,
               dimnames = list(NULL, items))
    if (!ordered) return(eigenvalues_of(stats::cor(Z)))
    D = imap(cuts, function(k, it) findInterval(Z[, it], k) + 1L)
    tryCatch(eigenvalues_of(wcor(D, rep(1, n_rows), items, TRUE)),
             error = function(e) NULL)
  }))
  do.call(rbind, compact(draws))
}

# One exploratory solution. The rotation is asked for through an EFA block
#   inside cfa() rather than through efa(), which treats every column it is
#   given as an indicator and would factor-analyse the weight. The blocks also
#   leave residual variances unbounded, so an impossible solution shows as one.
fit_efa <- function(dat, w, items, k, ordered = TRUE, seed = 1L) {
  d = as.data.frame(map(as.list(dat)[items], as.numeric))
  any_gap = anyNA(d)
  d$.w = w
  d = d[!is.na(w) & w > 0, , drop = FALSE]
  fn = paste0("F", seq_len(k))
  model = paste0(paste0('efa("efa")*', fn, collapse = " + "), " =~ ",
                 paste(items, collapse = " + "))
  # The rotation starts from random places.
  fit = seeded(seed, function() tryCatch(suppressWarnings(do.call(lavaan::cfa, c(
    list(model, data = d, sampling.weights = ".w", rotation = "geomin",
         # Standard errors are not reported and are slow for a rotated solution.
         #   A rotation that needs more than 1000 steps is one of an impossible
         #   solution, and would run for half a minute to the same table.
         se = "none", rotation.args = list(max_iter = 1000)),
    if (ordered) list(ordered = items, estimator = "WLSMV")
    else list(estimator = "MLR", missing = if (any_gap) "fiml" else "listwise")))),
    error = function(e) NULL))
  if (is.null(fit) || !isTRUE(lavaan::lavInspect(fit, "converged"))) return(NULL)

  std = lavaan::lavInspect(fit, "std")
  L = unclass(std$lambda)[items, fn, drop = FALSE]
  s = if_else(colSums(L) < 0, -1, 1)
  L = sweep(L, 2, s, "*")
  Phi = unclass(std$psi)[fn, fn, drop = FALSE] * tcrossprod(s)
  # The strongest factor first, so F1 means the same thing across solutions.
  o = order(-colSums(L^2))
  L = L[, o, drop = FALSE]
  Phi = Phi[o, o, drop = FALSE]
  colnames(L) = fn
  dimnames(Phi) = list(fn, fn)
  list(fit = fit, L = L, Phi = Phi, resid = diag(unclass(std$theta)[items, items]))
}

# Communality is diag(L Phi L'), not the sum of squared loadings: geomin
#   rotates obliquely, and summing the squares understates an item that loads
#   on two correlated factors.
efa_loadings <- function(e, k) {
  h2 = diag(e$L %*% e$Phi %*% t(e$L))
  as_tibble(e$L, rownames = "item") |>
    pivot_longer(-item, names_to = "factor", values_to = "loading") |>
    group_by(item) |>
    mutate(h2 = h2[[item[1]]], n_salient = sum(abs(loading) >= CFA_SALIENT)) |>
    ungroup() |>
    mutate(k = k, .before = 1) |>
    mutate(flag = case_when(n_salient == 0 ~ "loads nowhere",
                            n_salient > 1 ~ "cross-loads",
                            h2 < CFA_LOW_H2 ~ "low communality",
                            TRUE ~ NA_character_))
}

# tick(step, detail) is called as each part starts and after each replicate.
search_structure <- function(dat, w, items, rep_des, keep, k_range = 1:4,
                             ordered = TRUE, n_pa = 100L, seed = 2026L,
                             tick = NULL) {
  tell = function(...) if (!is.null(tick)) tick(...)
  p = length(items)
  R = wcor(dat, w, items, ordered)
  eig = eigenvalues_of(R)

  tell("eigenvalues", "0")
  rv = replicate_variance(rep_des, function(w)
    eigenvalues_of(wcor(dat, w, items, ordered)), eig, keep = keep,
    tick = function(r, n) tell("eigenvalues", paste0(r, " of ", n)))
  crit = qt(0.975, degf(rep_des))

  deff = item_deff(dat, w, items, rep_des, keep)
  n = nrow(dat)
  # Never more than the interviews there are: a median below one is mostly the
  #   noise of the replicates, and it would lower the bar for a factor.
  n_eff = min(n, n / stats::median(deff))

  tell("random data", "")
  pa = parallel_eigen(dat, w, items, ordered, max(round(n_eff), p + 1L), n_pa, seed)
  random_95 = if (is.null(pa)) rep(NA_real_, p)
              else apply(pa, 2, stats::quantile, 0.95, names = FALSE)

  eigen_tbl = tibble(factor = seq_len(p), eigenvalue = eig,
                     se = sqrt(diag(rv$V))) |>
    mutate(lo = eigenvalue - crit * se, hi = eigenvalue + crit * se,
           random_95 = random_95, above = eigenvalue > random_95,
           clear = lo > random_95)
  leading = function(x) sum(cumprod(coalesce(x, FALSE)))

  # An exploratory model with more parameters than correlations has no unique
  #   solution, whatever lavaan returns.
  efa = map(set_names(k_range), function(k) {
    tell("exploratory solutions", paste(k, if (k == 1) "factor" else "factors"))
    if (((p - k)^2 - (p + k)) / 2 < 0) return(NULL)
    fit_efa(dat, w, items, k, ordered, seed)
  })
  kind = c(".scaled", "")
  efa_tbl = imap(efa, function(e, k) {
    k = as.integer(k)
    if (is.null(e)) return(tibble(
      k = k, converged = FALSE, admissible = FALSE,
      note = if (((p - k)^2 - (p + k)) / 2 < 0)
        "Too many factors for this many items." else "No solution was found."))
    pick = fit_measures(e$fit, c("df", "srmr", outer(c("cfi", "rmsea"), kind, paste0)))
    bad = min(e$resid) < 0
    tibble(k = k, converged = TRUE, admissible = !bad, min_resid = min(e$resid),
           df = pick("df"), cfi = pick(paste0("cfi", kind)),
           rmsea = pick(paste0("rmsea", kind)),
           srmr = pick("srmr"),
           note = if (bad) paste0("Impossible solution: the unexplained part of ",
                                  names(which.min(e$resid)), " is negative.")
                  else NA_character_)
  }) |>
    list_rbind()

  found = compact(efa)
  list(eigen = eigen_tbl,
       n = n, n_eff = n_eff, deff = deff, n_pa = nrow(pa) %||% 0L,
       n_above = leading(eigen_tbl$above), n_clear = leading(eigen_tbl$clear),
       replicates = rv$replicates, failed = rv$failed,
       efa = efa_tbl,
       loadings = imap(found, function(e, k) efa_loadings(e, as.integer(k))) |>
         list_rbind(),
       correlations = imap(found, function(e, k) {
         if (ncol(e$L) < 2) return(NULL)
         fp = t(combn(colnames(e$L), 2))
         tibble(k = as.integer(k), a = fp[, 1], b = fp[, 2], r = e$Phi[fp])
       }) |> compact() |> list_rbind(),
       R = R, ordered = ordered, items = items)
}

# A starting specification from an exploratory solution: each item on the
#   factor it loads on most. A factor left with one item cannot stand, so it is
#   dropped, its item goes to its next best factor, and attr "note" says so.
suggest_spec <- function(search, k) {
  L = search$loadings[search$loadings$k == k, ]
  if (!nrow(L))
    stop("There is no exploratory solution with ", k, " factors to start from.",
         call. = FALSE)
  place = function(cols, gone) {
    best = L |>
      filter(factor %in% cols) |>
      group_by(item) |>
      slice_max(abs(loading), n = 1, with_ties = FALSE) |>
      ungroup()
    size = table(factor(best$factor, cols))
    thin = names(size)[size < 2]
    if (!length(thin) || length(cols) == 1) return(list(best = best, gone = gone))
    drop = thin[which.min(size[thin])]
    place(setdiff(cols, drop), c(gone, drop))
  }
  got = place(unique(L$factor), character(0))
  groups = map(sort(unique(got$best$factor)), function(f)
    search$items[search$items %in% got$best$item[got$best$factor == f]])
  spec = list(type = if (length(groups) == 1) "one" else "correlated",
              factors = set_names(groups, paste0("f", seq_along(groups))))
  if (length(got$gone))
    attr(spec, "note") = paste0(
      length(got$gone), " of the ", k, " exploratory factors had fewer than ",
      "two items of its own and was left out.")
  spec
}

# The structures one factor assignment can take. Freed residual correlations
#   go with every sibling, cross-loadings where the factor still exists. A
#   sibling the check refuses comes back as a row that says why.
sibling_specs <- function(spec, items) {
  fac = spec$factors
  taken = c(names(fac), items)
  gen = spec$general %||% detect(c("g", "general", "overall", "g_factor"),
                                 function(x) !x %in% taken)
  fr = parse_free(spec$free)
  cov = fr$text[fr$op %in% "~~"]
  one_name = if (length(fac) == 1) names(fac) else gen
  out = list(
    one = list(type = "one", factors = set_names(list(items), one_name),
               free = cov),
    correlated = list(type = "correlated", factors = fac, free = spec$free),
    second_order = list(type = "second_order", factors = fac, general = gen,
                        free = spec$free),
    bifactor = list(type = "bifactor", factors = fac, general = gen,
                    free = spec$free))
  if (length(fac) < 2) out["one"] else out
}

# A bifactor model nearly always fits best here, because it has the most
#   parameters. The table is evidence about structure, not a contest.
compare_structures <- function(dat, w, spec, items, ordered = TRUE, tick = NULL) {
  imap(sibling_specs(spec, items), function(s, type) {
    if (!is.null(tick)) tick(CFA_TYPES[[type]])
    head = tibble(type = type, label = CFA_TYPES[[type]],
                  current = type == spec$type)
    why = check_spec(s, items, ordered)
    if (length(why))
      return(mutate(head, fitted = FALSE, note = paste(why, collapse = " ")))
    m = tryCatch(fit_cfa(dat, w, s, items, ordered), error = function(e) e)
    if (inherits(m, "error"))
      return(mutate(head, fitted = FALSE, note = conditionMessage(m)))
    row = bind_cols(mutate(head, fitted = TRUE), fit_table(m))
    # The fit of a model with no solution of its own says nothing, and beside
    #   the others it would be read as evidence.
    if (isFALSE(m$identified))
      return(mutate(row, across(c(chisq, cfi, tli, rmsea, srmr), function(x) NA_real_),
                    note = problems))
    mutate(row, note = paste(c(weak_words(m, with_help = FALSE), spec_notes(s, items)), collapse = " "))
  }) |>
    list_rbind()
}


# ---- engine_08_scores_groups -------------------------------------------

# Section 8 places respondents on the factors and compares groups.
#______________________________________________________________________________

# One row per row of the fitted dat, one column per factor, in population
#   standard deviations of the factor (a second-order model's first-order
#   factors have more variance than one, so they are divided by it). The scores
#   are empirical Bayes: shrunk toward the mean by as much as the battery is
#   unreliable, so differences between groups in them are understated.
score_factors <- function(m) {
  if (!m$converged)
    stop("The model did not converge, so nobody can be scored on it.", call. = FALSE)
  fac = spec_factors(m$spec)
  S = suppressWarnings(lavaan::lavPredict(
    m$fit, method = if (m$ordered) "EBM" else "regression"))
  S = unclass(S)[, fac, drop = FALSE]
  if (nrow(S) != length(m$rows))
    stop("There are ", nrow(S), " scores for ", length(m$rows),
         " respondents, so they cannot be matched up.", call. = FALSE)
  total = sqrt(diag(unclass(lavaan::lavInspect(m$fit, "cov.lv"))[fac, fac, drop = FALSE]))
  S = sweep(S, 2, m$flip[fac] / total, "*")
  out = matrix(NA_real_, m$n, length(fac), dimnames = list(NULL, fac))
  out[m$rows, ] = S
  as_tibble(out)
}

# How nearly the factors' loading columns are copies of one another. The group
#   means of a bifactor model's general and specific factors are told apart
#   only by those columns differing: where the specific loadings are
#   proportional to the general ones, as an exact second-order structure makes
#   them, no data can separate the two.
loading_condition <- function(m) {
  if (m$spec$type != "bifactor") return(NA_real_)
  L = m$ref$L
  kappa(sweep(L, 2, sqrt(colSums(L^2)), "/"), exact = TRUE)
}

# The regressions of the factors on the level indicators. A second-order model
#   takes two: the general factor alone, and every first-order factor directly.
#   Both at once are not identified.
group_regressions <- function(spec, x) {
  on = function(f) paste(paste(f, collapse = " + "), "~", paste(x, collapse = " + "))
  if (spec$type == "second_order")
    return(list(general = list(factors = spec$general, extra = on(spec$general)),
                first = list(factors = names(spec$factors),
                             extra = on(names(spec$factors)))))
  list(all = list(factors = spec_factors(spec), extra = on(spec_factors(spec))))
}

# Latent means by level from one such fit: a matrix, levels by factors, zero at
#   the population mean, in population standard deviations of the factor.
# std.lv fixes the part of a factor the groups do not explain to one, so the
#   total variance is that plus the variance between groups; a first-order
#   factor of a second-order model also has the part the general factor gives.
# share is each level's weighted share, in level order; the level in base has
#   no indicator and its coefficient is zero.
latent_means <- function(g, factors, x_of, share, ref) {
  pt = as_tibble(as.data.frame(lavaan::parTable(g$fit)))
  flip = orient_solution(read_solution(g), ref)$flip
  first = g$spec$type == "second_order" && !g$spec$general %in% factors
  out = map(set_names(factors), function(f) {
    a = map_dbl(x_of, function(x) if (is.na(x)) 0 else
      pt$est[pt$lhs == f & pt$op == "~" & pt$rhs == x]) * flip[[f]]
    within = 1 + if (first)
      pt$est[pt$lhs == g$spec$general & pt$op == "=~" & pt$rhs == f]^2 else 0
    a = a - sum(share * a)
    a / sqrt(sum(share * a^2) + within)
  })
  do.call(cbind, out)
}

# Tests of every pair of levels on every factor, from the estimates and their
#   covariance, Holm-adjusted over all of them.
pair_tests <- function(wald) {
  v = diag(wald$V)
  map(unique(wald$meta$factor), function(f) {
    m = filter(wald$meta, factor == f)
    if (nrow(m) < 2) return(NULL)
    ij = t(combn(m$idx, 2))
    tibble(variable = m$variable[1], factor = f,
           a = wald$meta$level[ij[, 1]], b = wald$meta$level[ij[, 2]],
           delta = unname(wald$est[ij[, 1]] - wald$est[ij[, 2]]),
           se = sqrt(pmax(v[ij[, 1]] + v[ij[, 2]] - 2 * wald$V[ij], 0)))
  }) |>
    list_rbind() |>
    mutate(t = if_else(se > 0, delta / se, NA_real_),
           p = 2 * pt(-abs(t), wald$df), p_adj = p.adjust(p, "holm"))
}

# The mean of each factor by level of one variable, three ways, all measured
#   from the population mean in population standard deviations of the factor
#   (of the people who have a group, when some have none):
#   Unweighted    means of the scores, simple random sampling
#   Design-based  weighted means of the scores, replicate variance; the scores
#                 are held fixed, so it is conditional on the measurement model
#   Latent        the group means estimated inside the model, which is refitted
#                 in every replicate; not shrunk, and the measurement model's
#                 own uncertainty is carried
# Each is centred on its own estimate of the population mean, inside every
#   replicate, because a latent mean has no other origin and three estimators
#   of different quantities could not be set side by side.

# m, dat, keep   the full-sample fit, its rows, and their index in the design
# w              the weights of those rows
# group          a factor (or character) over the same rows; NA is left out of
#                the comparison through keep, never by rebuilding the design
# variable       its name, for the tables
# scores         score_factors(m), if already in hand
# answers        the original answers to the items, one column per item, for the
#                anchor table; the fitted codes when not given
domain_estimates <- function(m, dat, w, group, rep_des, keep, variable = "group",
                             scores = NULL, answers = NULL, tick = NULL) {
  if (sum(keep) != nrow(dat) || length(group) != nrow(dat) || length(w) != nrow(dat))
    stop("The model's rows, the weights, the grouping variable and the design ",
         "index must describe the same respondents in the same order.",
         call. = FALSE)
  scores = scores %||% score_factors(m)
  answers = answers %||% dat[m$items]

  # dat holds only rows of the design in keep, so the comparison's own index is
  #   keep with the rows that have no group taken out.
  here = !is.na(group) & !is.na(w) & w > 0
  keep_g = keep
  keep_g[which(keep)[!here]] = FALSE
  grp = droplevels(factor(group[here], levels = if (is.factor(group)) levels(group)
                          else sort(unique(group))))
  lv = levels(grp)
  if (length(lv) < 2)
    stop("There is only one group to compare on ", variable, ".", call. = FALSE)
  d = as_tibble(dat[here, , drop = FALSE])
  ww = w[here]
  sc = as.matrix(scores[here, , drop = FALSE])
  ans = as_tibble(answers[here, , drop = FALSE])
  M = outer(as.integer(grp), seq_along(lv), "==") + 0
  Wm = replicate_weights(rep_des, keep_g)

  gone = lv[colSums(crossprod(Wm, M) <= 0) > 0]
  if (length(gone))
    stop("Everyone in ", paste(gone, collapse = ", "), " is in one sampling ",
         "unit, so there is no way to say how sure an estimate for that group ",
         "is. Merge it with another group.", call. = FALSE)

  # Taking rows out can leave a category in one PSU again.
  merged = NULL
  if (m$ordered) {
    col = collapse_items(d, m$items, function(it) function(x)
      vanishing_categories(x, Wm))
    d = col$dat
    merged = col$merged
  }

  fac = spec_factors(m$spec)
  df = as.integer(degf(rep_des))
  crit = qt(0.975, df)
  meta = expand_grid(factor = fac, level = lv) |>
    mutate(variable = variable, idx = row_number(), .before = 1)
  n_lv = as.integer(colSums(M))
  share_of = function(w) drop(crossprod(M, w)) / sum(w)

  frame = function(est, se, estimator, cr) meta |>
    transmute(variable, factor, level, estimator = estimator,
              est = unname(est), se = unname(se),
              lo = est - cr * se, hi = est + cr * se,
              n = rep(n_lv, length(fac)))

  # Means of columns by level, as deviations from the overall mean.
  dev_means = function(w, X) {
    by = crossprod(M, w * X) / drop(crossprod(M, w))
    as.numeric(sweep(by, 2, colSums(w * X) / sum(w)))
  }

  # Unweighted. A level is part of the overall mean it is compared with, so
  #   the deviation's variance is built from the levels' own.
  f = n_lv / sum(n_lv)
  v0 = apply(sc, 2, function(x) tapply(x, grp, stats::var)) / n_lv
  se0 = sqrt(as.numeric(apply(v0, 2, function(v)
    (1 - f)^2 * v + sum(f^2 * v) - f^2 * v)))
  unweighted = frame(dev_means(rep(1, nrow(sc)), sc), se0, "Unweighted",
                     qnorm(0.975))

  est_d = dev_means(ww, sc)
  rv_d = replicate_variance(rep_des, function(w) dev_means(w, sc), est_d, keep_g)
  design = frame(est_d, sqrt(diag(rv_d$V)), "Design-based", crit)

  # Latent. The largest group is the base, so every other is compared with the
  #   level the model knows best; the results do not depend on the choice.
  base = which.max(share_of(ww))
  x_all = paste0("wlvl_", seq_along(lv))
  x_of = replace(x_all, base, NA)
  x = x_all[-base]
  d[x] = as.data.frame(M[, -base, drop = FALSE])
  regs = group_regressions(m$spec, x)

  latent = function(w, start, light = TRUE) {
    fits = reduce(regs, function(done, r) {
      s = if (is.null(start)) NULL else start[[length(done) + 1]]
      g = fit_cfa(d, w, m$spec, m$items, m$ordered, start = s, light = light,
                  extra = r$extra, covars = x, missing = m$missing, fixed = m$fixed,
                  like = if (length(done)) done[[1]])
      c(done, list(g))
    }, .init = list())
    if (!all(map_lgl(fits, "converged"))) return(NULL)
    B = do.call(cbind, map2(fits, regs, function(g, r)
      latent_means(g, r$factors, x_of, share_of(w), m$ref)))
    list(theta = as.numeric(B[, fac, drop = FALSE]), fits = fits,
         ok = all(map_lgl(fits, function(g) cfa_admissible(g)$ok)))
  }
  full = latent(ww, rep(list(m), length(regs)))
  if (is.null(full)) full = latent(ww, NULL)
  if (is.null(full))
    stop("The model with the groups of ", variable, " in it did not converge, ",
         "so the group means on the factors cannot be estimated. Larger or ",
         "fewer groups may help.", call. = FALSE)
  # The groups add parameters, so the model with them in it is asked again
  #   whether the answers settle it.
  asked = map(full$fits, check_identified)
  settled = !some(asked, function(g) isFALSE(g$identified))
  weak = settled && some(asked, function(g) isTRUE(g$weak))

  rv = replicate_variance(rep_des, function(w, cold = FALSE) {
    g = latent(w, if (!cold) full$fits)
    if (!is.null(g)) structure(g$theta, ok = g$ok)
  }, full$theta, keep_g, tick = tick)
  latent_tbl = frame(full$theta, sqrt(diag(rv$V)), "Latent", crit)

  wald = list(meta = meta, est = full$theta, V = rv$V, df = df)

  # The anchor: the mean answer on each factor's strongest item, by level, in
  #   the questionnaire's own units.
  strongest = loading_table(m) |>
    group_by(factor) |>
    slice_max(abs(loading), n = 1, with_ties = FALSE) |>
    ungroup()
  anchor = map(fac, function(fn) {
    s = filter(strongest, factor == fn)
    a = as.numeric(ans[[s$item]])
    ok = !is.na(a)
    mean_a = function(w) drop(crossprod(M[ok, ], w[ok] * a[ok])) /
      drop(crossprod(M[ok, ], w[ok]))
    est = mean_a(ww)
    se = sqrt(diag(replicate_variance(rep_des, mean_a, est, keep_g)$V))
    tibble(variable = variable, factor = fn, item = s$item, loading = s$loading,
           level = lv, mean = est, se = se, lo = est - crit * se,
           hi = est + crit * se)
  }) |>
    list_rbind()

  cond = loading_condition(m)
  list(dom = bind_rows(unweighted, design, latent_tbl),
       wald = wald, pairs = pair_tests(wald),
       shares = tibble(variable = variable, level = lv, n_scored = n_lv,
                       weighted = share_of(ww)),
       anchor = anchor,
       latent = c(rv[setdiff(names(rv), c("V", "Theta"))],
                  list(warn_failed = rv$failed / rv$replicates > CFA_FAIL_WARN,
                       admissible = full$ok && settled, identified = settled, weak = weak)),
       merged = merged, degf = df, condition = cond,
       note = c(
         if (weak) paste(
           "With these groups in it, the answers settle the model only weakly. A group's",
           "position on the general factor can hardly be told from its position on a specific",
           "one. Read the group means and the tests with care; the intervals may be narrower",
           "than they should be."),
         if (isTRUE(cond > CFA_COND_WARN))
           paste("The general and specific factors have nearly the same loading",
                 "pattern, so group differences on one can hardly be told from",
                 "differences on the other. Expect wide intervals.")))
}


# ---- engine_09_prompts -------------------------------------------------

# Section 9 drafts names for the factors and turns a comparison into a read.
# The prompts take tables, so they read whatever the fit produced.
#______________________________________________________________________________

# The persona and the rules every prompt follows are the AI reflexes in
#   www/ai_reflexes.md, sent as the system prompt (llm_write() in llm.R).
#   The prompts below carry only the evidence and the task.

# loads is loading_table(m). The strongest items come first. A loading says an
#   item belongs to the factor; which end is high comes from the wording of the
#   answers, so the two ends of each item's scale are given too.
format_factor_block <- function(loads, factor_name, dictionary) {
  L = loads |>
    filter(factor == factor_name) |>
    arrange(desc(abs(loading)))
  lines = map_chr(seq_len(nrow(L)), function(i) {
    d = dictionary[dictionary$item == L$item[i], ]
    resp = if (nrow(d)) as.character(d$responses[[1]]) else character(0)
    ends = if (length(resp) > 1)
      str_glue(' (answers run from "{resp[1]}" to "{resp[length(resp)]}")') else ""
    turn = if (L$loading[i] < 0) ", so it runs the other way" else ""
    question = if (nrow(d)) d$question[1] else L$item[i]
    str_glue('  {L$item[i]} loading {sprintf("%.2f", L$loading[i])}{turn} ',
             '"{question}"{ends}')
  })
  str_glue("FACTOR {factor_name}, items ordered by loading:\n",
           paste(lines, collapse = "\n"))
}

# What kind of factor it is, which its loadings alone do not say.
factor_role_line <- function(loads, factor_name) {
  role = loads$role[loads$factor == factor_name][1]
  switch(role,
    general = paste("This is the general factor: what all the items share.",
                    "Name what runs through the whole battery."),
    specific = paste("This is a specific factor: what these items share beyond",
                     "the general factor that every item measures. Name only",
                     "what sets them apart from the rest of the battery."),
    "")
}

# One call per factor. A joint prompt confuses near neighbours, because a
#   forced one-to-one assignment lets one confusion corrupt two labels. Labels
#   are drafts for the analyst; they never feed back into estimation.
prompt_factor_label <- function(loads, factor_name, dictionary, context = NULL,
                                question = NULL, scale_desc = NULL) {
  part = function(head, x) if (nzchar(x %||% "")) str_glue("{head}\n{x}\n\n") else ""
  role = factor_role_line(loads, factor_name)
  str_glue(
    "{part('SURVEY CONTEXT', context)}",
    "{part('RESEARCH QUESTION', question)}",
    "{part('RESPONSE SCALE', scale_desc)}",
    "ONE FACTOR FROM A CONFIRMATORY FACTOR ANALYSIS (CFA)\n",
    "{format_factor_block(loads, factor_name, dictionary)}\n\n",
    "{part('WHAT KIND OF FACTOR', role)}",
    "TASK\n",
    "Return a short DRAFT label (2 to 5 words) for what this factor measures, ",
    "for an analyst to refine, and a one or two sentence factual description. ",
    "Lean on the items with the largest loadings. In high_end, say in a few ",
    "words what a high position on the factor means. Take that from the answer ",
    "wording, because the loadings do not say which end is high. Never quote a ",
    "loading.\n\n",
    'JSON (one object): {{"label": "...", "description": "...", "high_end": "..."}}')
}

# Naming one factor at a time has one blind spot: two neighbours can draft the
#   same label, since neither call saw the other. One closing call edits only
#   the labels that collide, and runs only when this mechanical check fires.
labels_collide <- function(labels) {
  # combn() will not enumerate the pairs of a single element.
  if (length(labels) < 2L) return(FALSE)
  ws = map(str_squish(tolower(labels)), function(s) unique(strsplit(s, " ")[[1]]))
  any(combn(length(labels), 2L, function(i)
    length(intersect(ws[[i[1]]], ws[[i[2]]])) /
      length(union(ws[[i[1]]], ws[[i[2]]]))) >= 0.5)
}

# lab has one row per factor: factor (its key in the model), Label, Description.
prompt_harmonize <- function(lab) {
  rows = str_glue_data(lab, "FACTOR {factor}: LABEL \"{Label}\" | DESCRIPTION: {Description}")
  str_glue(
    "DRAFT LABELS FOR THE FACTORS OF ONE CONFIRMATORY FACTOR ANALYSIS (CFA) MODEL\n",
    "{paste(rows, collapse = '\n')}\n\n",
    "TASK\n",
    "Some labels are too similar to tell apart. Edit ONLY the labels that ",
    "overlap, as little as possible, so every label is distinct; anchor each ",
    "edit to that factor's own description. Keep every non-overlapping label ",
    "verbatim. Do not change any description. Labels stay 2 to 5 words.\n\n",
    'JSON (one array, all factors): [{{"factor": "{lab$factor[1]}", "label": "..."}}, ...]')
}

pick_estimator <- function(dom, est) {
  if (!"estimator" %in% names(dom))
    stop("dom has no estimator column. Pass the full three-estimator domain ",
         "frame from domain_estimates(), not a filtered copy.", call. = FALSE)
  if (!est %in% dom$estimator)
    stop("estimator '", est, "' is not present in dom. Found: ",
         paste(unique(dom$estimator), collapse = ", "), call. = FALSE)
  filter(dom, estimator == !!est)
}

# labels is a character vector named by factor key; a factor with no label
#   goes by its key.
factor_label <- function(f, labels = NULL)
  unname(coalesce(if (is.null(labels)) NA_character_ else as.character(labels[f]), f))

POSITION_HEADER <- paste0(
  "Mean position of each group on each factor, with 95 percent intervals. Zero ",
  "is the population mean and 1 is one standard deviation in the population:")
# The same when some people have no group and are left out: the means are centred
#   and scaled on the people who have one.
POSITION_HEADER_COMPARED <- paste0(
  "Mean position of each group on each factor, with 95 percent intervals. Zero ",
  "is the mean of the people compared, not of the whole population, because some ",
  "are left out, and 1 is one standard deviation among them:")

# Lays one variable out factor by factor, because that is how the result is
#   read. Levels under min_n are marked rather than dropped, so the model can
#   see they exist and still be told to leave them alone. marg has level,
#   weighted and n_scored: the shares table of domain_estimates(), or a
#   marginal over the whole design.
# A signed number to two decimals; one that rounds to zero is written 0.00, since
#   a sign on zero reads as a direction that is not there.
signed2 <- function(x) {
  s = sprintf("%+.2f", x)
  if_else(s %in% c("+0.00", "-0.00"), "0.00", s)
}

format_domain_block <- function(dom, marg, variable, labels = NULL, min_n = 30,
                                values_header = POSITION_HEADER, est = "Latent",
                                var_label = NULL) {
  var_label = var_label %||% variable
  d = pick_estimator(dom, est) |> filter(variable == !!variable)
  m = filter(marg, variable == !!variable)
  lines = map_chr(unique(d$factor), function(f) {
    dd = filter(d, factor == f)
    n_lv = m$n_scored[match(dd$level, m$level)]
    # A mean with no interval is one the data do not determine; its number is
    #   not given, so nothing can be written about it.
    known = is.finite(dd$est) & is.finite(dd$lo) & is.finite(dd$hi)
    cells = paste0(dd$level, " ",
                   if_else(known, paste0(signed2(dd$est), " [", signed2(dd$lo), ", ", signed2(dd$hi), "]"),
                           "not determined"),
                   if_else(!is.na(n_lv) & n_lv < min_n, " [too small]", ""))
    str_glue("  {factor_label(f, labels)}\n      {paste(cells, collapse = ', ')}")
  })
  shares = sprintf("%s %d%% (scored n = %d)", m$level,
                   as.integer(round(100 * m$weighted)), as.integer(m$n_scored))
  str_glue("{var_label} in the population: {paste(shares, collapse = ', ')}\n",
           "{values_header}\n",
           paste(lines, collapse = "\n"))
}

# What changes when the design is taken into account. The comparison is
#   unweighted against design-based by name: the same scores both times, so the
#   survey design is the only difference between them.
format_estimator_shift <- function(dom, variable, labels = NULL) {
  base = pick_estimator(dom, "Unweighted") |> filter(variable == !!variable)
  desg = pick_estimator(dom, "Design-based") |> filter(variable == !!variable)
  w = inner_join(transmute(base, level, factor, e0 = est, w0 = hi - lo),
                 transmute(desg, level, factor, e1 = est, w1 = hi - lo),
                 by = c("level", "factor"))
  paste(sprintf(paste0("  %s, %s: design moves the estimate by %+.3f and makes ",
                       "the interval %.2f times as wide"),
                factor_label(w$factor, labels), w$level, w$e1 - w$e0, w$w1 / w$w0),
        collapse = "\n")
}

# Which pairs of levels differ, worked out here rather than by the model. With
#   wald, a pair counts as apart when its test clears alpha after the Holm
#   adjustment within the variable. Without it, intervals that miss each other,
#   which is more conservative and is the fallback.
# tested = FALSE is a comparison with no tests to report: nothing is then
#   listed, by either criterion.
# dom may have a column undetermined. A pair is not listed when either of its
#   means is one the data do not determine.
domain_separations <- function(dom, variable, labels = NULL, est = "Latent",
                               wald = NULL, alpha = 0.05, tested = TRUE) {
  if (!tested)
    return("  None tested: no pair of levels was compared, so name no difference.")
  if (is.null(wald)) {
    d = pick_estimator(dom, est) |> filter(variable == !!variable)
    hits = inner_join(select(d, factor, a = level, lo_a = lo, hi_a = hi),
                      select(d, factor, b = level, lo_b = lo, hi_b = hi),
                      by = "factor", relationship = "many-to-many") |>
      filter(match(a, unique(d$level)) < match(b, unique(d$level)),
             lo_a > hi_b | lo_b > hi_a) |>
      mutate(higher = if_else(lo_a > hi_b, a, b))
    crit_line = "  Criterion: 95 percent intervals that do not overlap."
  } else {
    hits = pair_tests(wald) |>
      filter(variable == !!variable, !is.na(p_adj), p_adj < alpha) |>
      mutate(higher = if_else(delta > 0, a, b))
    crit_line = paste("  Criterion: pairwise tests on the group means estimated",
                      "inside the model, with the replicate covariance,",
                      "Holm-adjusted within this variable.")
  }
  if ("undetermined" %in% names(dom)) {
    open = filter(dom, estimator == !!est, variable == !!variable, undetermined)
    open = paste(open$factor, open$level)
    hits = filter(hits, !paste(factor, a) %in% open, !paste(factor, b) %in% open)
  }
  if (nrow(hits) == 0)
    return(paste(crit_line, "  None: no pair of levels is resolved.", sep = "\n"))
  paste(c(crit_line,
          sprintf("  %s: %s differs from %s, and %s is higher",
                  factor_label(hits$factor, labels), hits$a, hits$b, hits$higher)),
        collapse = "\n")
}

prompt_domain_read <- function(dom, marg, variable, labels = NULL, context = NULL,
                               min_n = 30, values_header = POSITION_HEADER,
                               est = "Latent", wald = NULL, var_label = NULL,
                               tested = TRUE) {
  var_label = var_label %||% variable
  ctx = if (nzchar(context %||% "")) str_glue("SURVEY CONTEXT\n{context}\n\n") else ""
  str_glue(
    "{ctx}",
    "COMPOSITION OF THE POPULATION AND POSITION OF EACH GROUP\n",
    "{format_domain_block(dom, marg, variable, labels, min_n, values_header, est, var_label)}\n\n",
    "DIFFERENCES THE ANALYSIS RESOLVED\n",
    "{domain_separations(dom, variable, labels, est, wald, tested = tested)}\n\n",
    "WHAT THE SURVEY DESIGN CHANGES\n",
    "{format_estimator_shift(dom, variable, labels)}\n\n",
    "TASK\n",
    "Write two or three sentences telling an analyst what this variable shows ",
    "and where to look. Call it \"{var_label}\" and never use a variable code. ",
    "Name only the differences listed above. A position is not a percentage or ",
    "a share: never write it as one. In the caution ",
    "field, say what accounting for the survey design changed: whether it moved ",
    "any estimate enough to matter and whether it made the intervals wider or ",
    "narrower.\n\n",
    'JSON (one object): {{"finding": "...", "caution": "..."}}')
}

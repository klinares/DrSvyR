# data.R for DrSvyR
# Reading the file, confirming the design, choosing the battery, collapsing the domains.

# Merged from: 
#   stage_00_read.R
#   stage_01_design.R
#   stage_02_items.R
#   stage_03_recode.R

# How the sample was drawn, as the Design screen offers it. The names are the
#   values stored in state and cfg; the labels are what the analyst reads.
DESIGN_KINDS <- c(documented = "Strata and sampling units are in the file",
                  interviewer = "Phone survey with an interviewer ID",
                  groups = "Only a weight is in the file")

# The design columns each kind names, in the order the selectors show them.
DESIGN_ROLES <- list(documented = c("id", "strata", "psu", "weight"),
                     interviewer = c("id", "interviewer", "weight"),
                     groups = c("id", "weight"))
DESIGN_ROLE_LABELS <- c(id = "Respondent id", strata = "Stratum",
                        psu = "Primary sampling unit",
                        interviewer = "Interviewer", weight = "Weight")

# Working conventions of this project, not figures from the literature: the
#   number of random groups when the file has only a weight, the degrees of
#   freedom below which intervals are flagged as wide, and the share of all
#   interviews by one interviewer above which the workload is flagged.
DESIGN_GROUPS <- 50L
DESIGN_DF_WARN <- 30L
DESIGN_SHARE_WARN <- 0.20
# Below this many degrees of freedom the design gets a warning of its own, on the card and
#   in the summary the analyst approves. A convention of this tool, not a statistical rule.
DESIGN_DF_FEW <- 10L
# A column is offered as the interviewer without being chosen only when it has at least this
#   many values: "the interviewer's sex" also matches the word interviewer. A convention too.
DESIGN_MIN_INTERVIEWERS <- 10L

# ---- stage_00_read -----------------------------------------------------

# Stage 00: read the survey file and describe what is in it.

#   1. Reading
#   2. The codebook
#   3. Nominating design variables

# Unlike reference/survey_data_read.R, nothing here runs on source. Every
#   function takes its inputs as arguments and returns a value, because the app
#   calls these stages in an order the analyst controls and a script that
#   executes on load cannot be re-run with different arguments.

# The codebook is also the boundary for confidentiality: it holds variable
#   names, question wording and response labels, and no respondent data. It is
#   the only object from this stage that is ever put in a prompt.

# Requires: haven, janitor, dplyr, purrr, tibble, stringr, fs


# Section 1 reads the file. SPSS and Stata differ in how they carry
#   nonresponse, so the format is recorded rather than assumed downstream.
#______________________________________________________________________________

# user_na = TRUE keeps the SPSS nonresponse codes as values instead of letting
#   haven convert them to NA on read, so the config can decide whether a "don't
#   know" is a category or a missing value. Stata has no equivalent: its
#   extended missing values arrive as tagged NAs and are already NA to R, so a
#   .dta cannot express that choice and the format is returned for the caller
#   to act on.
read_survey <- function(file) {
  ext = tolower(fs::path_ext(file))

  dat = switch(
    ext,
    sav = haven::read_sav(file, user_na = TRUE),
    zsav = haven::read_sav(file, user_na = TRUE),
    dta = haven::read_dta(file),
    stop("Unsupported file type: .", ext, ". Expected .sav, .zsav or .dta.",
         call. = FALSE))

  structure(janitor::clean_names(dat),
            wise_source = as.character(file),
            wise_format = if (ext == "dta") "stata" else "spss")
}

survey_format <- function(dat) attr(dat, "wise_format", exact = TRUE)


# Section 2 describes every variable once. This is what the analyst browses in
#   the app, what the data dictionary is built from, and what the model reads.
#______________________________________________________________________________

# n_distinct and n_missing are computed on the values as read, before any
#   recode, so a variable whose nonresponse codes dominate is visible as such
#   rather than looking like a well-populated item.

# responses is a list column of named vectors: names are the labels, values are
#   the codes. Kept in code order rather than label order, so it lines up with
#   the fitted category indices later.
build_codebook <- function(dat) {
  tibble::tibble(variable = names(dat)) |>
    dplyr::mutate(
      label = purrr::map_chr(variable, function(v) {
        lab = attr(dat[[v]], "label", exact = TRUE)
        if (is.character(lab) && length(lab) == 1 && nzchar(lab)) lab else NA_character_
      }),
      type = purrr::map_chr(variable, function(v) class(dat[[v]])[1]),
      n_missing = purrr::map_int(variable, function(v) sum(is.na(dat[[v]]))),
      n_distinct = purrr::map_int(variable, function(v)
        dplyr::n_distinct(dat[[v]], na.rm = TRUE)),
      responses = purrr::map(variable, function(v) {
        vl = attr(dat[[v]], "labels", exact = TRUE)
        if (length(vl)) vl[order(unname(vl))] else NULL
      }),
      n_responses = purrr::map_int(responses, length))
}

# A variable with response labels and few distinct values is a candidate item
#   as a battery item. This narrows several hundred columns to a few dozen before
#   the analyst or the model looks at anything, and it is a filter rather than
#   a decision: everything it excludes stays available in the full codebook.
candidate_items <- function(codebook, max_categories = 14L) {
  codebook |>
    dplyr::filter(n_responses > 1, n_responses <= max_categories,
                  n_distinct > 1, !is.na(label)) |>
    dplyr::arrange(variable)
}


# Section 3 nominates the design columns. Deterministic, because a regular
#   expression over names and labels resolves the usual cases and costs
#   nothing; where it does not, the analyst chooses from the full codebook and
#   the checks in stage 01 are what confirm the choice either way.
#______________________________________________________________________________

# Patterns cover the English and Spanish conventions in the files this workflow
#   targets. A nomination is a suggestion for a dropdown, never a selection:
#   nothing downstream reads this without the analyst having confirmed it.
DESIGN_PATTERNS <- list(
  weight = "^(wt|weight|peso|pond|w)$|weight|ponderad",
  strata = "^(strata|stratum|estrato)$|strat|estrato",
  psu    = "^(psu|upm|cluster|clust)$|primary sampling|conglomerad",
  interviewer = "^(intid|int_id|interviewer)$|interviewer|entrevistador|encuestador",
  id     = "^(id|idnum|caseid|respondent_id|folio)$|case id|identificador")

nominate_design <- function(codebook) {
  purrr::imap(DESIGN_PATTERNS, function(pat, role) {
    hits = codebook |>
      dplyr::filter(stringr::str_detect(variable, stringr::regex(pat, TRUE)) |
                    stringr::str_detect(dplyr::coalesce(label, ""),
                                        stringr::regex(pat, TRUE)))
    tibble::tibble(role = role,
                   variable = if (nrow(hits)) hits$variable else NA_character_,
                   label = if (nrow(hits)) hits$label else NA_character_)
  }) |>
    purrr::list_rbind()
}

# ---- stage_01_design ---------------------------------------------------

# Stage 01: build the design frame and confirm the specification.

#   1. The design frame
#   2. Equivalent nominations
#   3. Design checks

# The replicate design itself is built by build_rep_design() in the engine.
#   This stage decides which columns go into it and reports whether that
#   choice holds up, because a design specification that is wrong produces
#   standard errors that are wrong and nothing else looks unusual.

# Requires: dplyr, purrr, tibble, stringr


# Section 1 assembles the four design columns under fixed names, so everything
#   downstream refers to id, strata, psu and wt regardless of what the source
#   file called them.
#______________________________________________________________________________

# map is a named character vector: c(id = , strata = , psu = , weight = ).

# An identifier names a unit; it is not a quantity. Coercing one with
#   as.numeric() turns a PSU coded "xc321" into NA without stopping, and a
#   design built on a column of NAs draws its variance from nothing. So the
#   three identifier columns keep whatever type identifies the unit, and only
#   the weight -- the one column that has to be arithmetic -- is coerced.

# unclass() still strips the labelled class, so a labelled numeric arrives as
#   a plain number and a file that ran before this change produces the
#   identical design after it. A number stored as text does too. A factor is
#   read by its labels rather than its codes, because the label is what the
#   analyst recognises and the code is an artefact of how it was stored.
design_key <- function(x) {
  if (is.factor(x)) return(as.character(x))
  v = unclass(x)
  if (is.numeric(v)) return(as.numeric(v))
  v = trimws(as.character(v))
  v[!nzchar(v)] = NA_character_
  num = suppressWarnings(as.numeric(v))
  if (any(is.na(num) & !is.na(v))) v else num
}

# kind says which columns map names (DESIGN_ROLES). The frame always has id,
#   strata, psu and wt, so nothing downstream knows the kind: a phone survey's
#   interviewer is its PSU, and a file with only a weight gets DESIGN_GROUPS
#   random groups as PSUs. Both sit in one constant stratum, and a stratified
#   jackknife with one stratum is the delete-one jackknife, so
#   build_rep_design() takes all three unchanged.
build_design_frame <- function(raw, map, kind = "documented") {
  need = DESIGN_ROLES[[kind]]
  missing = setdiff(need, names(map))
  if (length(missing))
    stop("Design map is missing: ", paste(missing, collapse = ", "),
         call. = FALSE)

  absent = setdiff(unname(map[need]), names(raw))
  if (length(absent))
    stop("Named in the design map but not in the data: ",
         paste(absent, collapse = ", "), call. = FALSE)

  src = raw[[map[["weight"]]]]
  wt = suppressWarnings(as.numeric(unclass(src)))
  if (any(is.na(wt) & !is.na(src)))
    stop("The weight variable '", map[["weight"]], "' holds values that are ",
         "not numbers, so it cannot be used as a weight. Check that the ",
         "column nominated as the weight is the weight itself and not a ",
         "label carrying one.", call. = FALSE)

  id = design_key(raw[[map[["id"]]]])
  tibble::tibble(
    id     = id,
    strata = if (kind == "documented") design_key(raw[[map[["strata"]]]])
             else "all",
    psu    = switch(kind,
                    documented = design_key(raw[[map[["psu"]]]]),
                    interviewer = design_key(raw[[map[["interviewer"]]]]),
                    groups = design_groups(id)),
    wt     = wt)
}

# Random groups without the random number generator, so a respondent's group
#   does not depend on row order or on session state: respondents are ordered
#   by a hash of their id and dealt into the groups in turn. Radix order sorts
#   the hashes the same way in every locale. Under 2 * DESIGN_GROUPS
#   respondents there are floor(n / 2) groups, so each has two or more.
design_groups <- function(id, n_groups = DESIGN_GROUPS) {
  n = length(id)
  g = if (n < 2 * n_groups) floor(n / 2) else n_groups
  h = purrr::map_chr(as.character(id), digest::digest, serialize = FALSE)
  grp = integer(n)
  grp[order(h, method = "radix")] = (seq_len(n) - 1L) %% g + 1L
  grp
}


# Section 2 collapses nominations that are the same variable twice.
#______________________________________________________________________________

# Two candidates that cut the sample the same way are interchangeable, and
#   asking the analyst to choose between them is asking a question with no
#   answer. This arose on a file whose stratum variable is duplicated under a
#   name carrying a weight's label; the partition settled it where neither the
#   name nor the label could.
partition_identical <- function(raw, a, b) {
  ka = as.integer(factor(design_key(raw[[a]])))
  kb = as.integer(factor(design_key(raw[[b]])))
  # Two columns that are entirely missing cut the sample the same way only in
  #   the sense that neither cuts it at all. Calling them interchangeable
  #   would hide one behind the other in the picker, and a character PSU would
  #   disappear before it was ever nominated.
  if (all(is.na(ka)) || all(is.na(kb))) return(FALSE)
  identical(ka, kb)
}

# Returns the nomination table with an equivalence group per role, so the app
#   can show one row per distinct partition and note the aliases.
group_nominations <- function(raw, nominations) {
  nominations |>
    dplyr::filter(!is.na(variable)) |>
    dplyr::group_by(role) |>
    dplyr::mutate(group = purrr::map_int(variable, function(v)
      purrr::detect_index(variable, function(u)
        partition_identical(raw, u, v)))) |>
    dplyr::ungroup()
}


# Section 3 is the specification check. Every line answers a question an
#   analyst would otherwise have to think to ask, and three of them halt.
#______________________________________________________________________________

# A non-positive or missing weight is silently dropped by some estimators and
#   kept by others, so the same file gives different Ns in different places
#   with no error anywhere. It is checked first because it is the cheapest
#   thing to get wrong.

# A singleton stratum cannot take the n_h / (n_h - 1) replicate scaling.
#   survey.lonely.psu governs linearization rather than replicate construction,
#   so continuing would contribute zero variance from the strata carrying the
#   least information. build_rep_design() stops on this too; reporting it here
#   means the analyst sees it while they can still change the specification.

# The unequal weighting effect is Kish's 1 + CV^2: roughly the factor by which
#   weighting inflates the variance of a mean. Near 1 says the weights are
#   doing nothing in this file, which is worth knowing before reading any
#   comparison between weighted and unweighted estimates.

# For an interviewer or random-group design the strata rows say nothing (there
#   is one), so they give way to the PSU count, the degrees of freedom and, for
#   interviewers, the workload. Few PSUs means few degrees of freedom and wide
#   intervals; one interviewer doing a large share means that interviewer's
#   replicate moves the estimates most.
# PSU codes are often numbered within strata, 1 and 2 in every one, so a sampling
#   unit is a stratum and a code together. psu_load() is the interviews in each;
#   n_psus() is how many there are. Every count of sampling units is one of these.
psu_load <- function(design_dat)
  dplyr::count(dplyr::filter(design_dat, !is.na(psu)), strata, psu)$n
n_psus <- function(design_dat) length(psu_load(design_dat))

design_checks <- function(design_dat, kind = "documented") {
  n = nrow(design_dat)
  w = design_dat$wt

  psu_per_stratum = design_dat |>
    dplyr::distinct(strata, psu) |>
    dplyr::count(strata, name = "n_psu")

  cv = stats::sd(w, na.rm = TRUE) / mean(w, na.rm = TRUE)

  load = psu_load(design_dat)
  n_psu = length(load)
  df = design_degf(design_dat)

  # value is always character: the column holds counts, ratios and formatted
  #   totals together, and a table the analyst reads has no use for the
  #   distinction. Without this the rows will not bind.
  row = function(check, value, status, note)
    tibble::tibble(check = check, value = as.character(value),
                   status = status, note = stringr::str_squish(note))

  dplyr::bind_rows(
    row("Respondents", format(n, big.mark = ","), "ok", ""),

    row("Missing weights", sum(is.na(w)),
        if (any(is.na(w))) "stop" else "ok",
        "A missing weight is dropped by some estimators and kept by others."),

    row("Non-positive weights", sum(w <= 0, na.rm = TRUE),
        if (any(w <= 0, na.rm = TRUE)) "stop" else "ok",
        "A zero weight contributes nothing and is not the same as a missing one."),

    row("Duplicate ids", sum(duplicated(design_dat$id)),
        if (anyDuplicated(design_dat$id)) "warn" else "ok",
        "Scoring joins on id; duplicates would multiply rows."),

    if (kind == "documented") dplyr::bind_rows(
      row("Strata", nrow(psu_per_stratum), "ok", ""),

      row("PSUs", n_psu, "ok",
          "Replicate count equals the number of PSUs."),

      row("Smallest stratum (PSUs)", min(psu_per_stratum$n_psu),
          if (min(psu_per_stratum$n_psu) < 2) "stop"
          else if (min(psu_per_stratum$n_psu) < 5) "warn" else "ok",
          "A singleton stratum cannot take the replicate scaling and halts the
           design. Under five is thin: domain estimates within it rest on very
           few clusters."),

      row("Mean PSU size", round(n / n_psu, 1),
          "ok", "")),

    if (kind == "interviewer") dplyr::bind_rows(
      row("Missing interviewer IDs", sum(is.na(design_dat$psu)),
          if (anyNA(design_dat$psu)) "stop" else "ok",
          "Every respondent needs the interviewer who completed the interview;
           the replicates are built from them."),
      row("Interviewers", n_psu, if (n_psu < 2) "stop" else "ok",
          "Replicate count equals the number of interviewers."),
      row("Fewest interviews by one interviewer",
          if (n_psu) min(load) else NA, "ok", ""),
      row("Median interviews per interviewer", stats::median(load), "ok", ""),
      row("Most interviews by one interviewer",
          if (n_psu) max(load) else NA, "ok", ""),
      row("Busiest interviewer's share", round(max(load, 0) / n, 3),
          if (max(load, 0) / n > DESIGN_SHARE_WARN) "warn" else "ok",
          paste0("Above ", DESIGN_SHARE_WARN, " one interviewer's replicate
                 moves the estimates far more than the others."))),

    if (kind == "groups")
      row("Random groups", n_psu, if (n_psu < 2) "stop" else "ok",
          "Respondents dealt into groups by a hash of their id; replicate
           count equals the number of groups."),

    if (kind != "documented")
      row("Degrees of freedom", df,
          if (isTRUE(df < DESIGN_DF_WARN)) "warn" else "ok",
          paste0(if (kind == "interviewer") "Interviewers" else "Groups", " minus one. Under ", DESIGN_DF_WARN, " the intervals
                 widen noticeably.")),

    row("Weight CV", round(cv, 3), "ok",
        "Spread of the weights around their mean."),

    row("Unequal weighting effect", round(1 + cv^2, 3),
        if (1 + cv^2 < 1.05) "warn" else "ok",
        "Kish's 1 + CV^2. Near 1 means weighting is doing almost nothing in
         this file, so weighted and unweighted estimates will barely differ."),

    row("Sum of weights", format(round(sum(w, na.rm = TRUE)), big.mark = ","),
        "ok", "Compare against the population this file claims to represent."))
}

# The degrees of freedom, in one place: survey::degf() of the replicate design
#   build_rep_design() makes from this frame, which is the design every interval
#   takes its critical value from. NA when the frame cannot make a design.
design_degf <- function(design_dat)
  tryCatch(as.integer(survey::degf(build_rep_design(
    design_dat, list(strata = "strata", psu = "psu", weight = "wt"))$rep_des)),
    error = function(e) NA_integer_)

# The warning for a design with very few degrees of freedom, or NULL.
design_few_words <- function(n_units, units, df) {
  if (!isTRUE(df < DESIGN_DF_FEW)) return(NULL)
  paste0("This design rests on ", n_units, " ", units, " and leaves ", n_verb(as.integer(df), "degree", "degrees"),
         " of freedom. Intervals from so few are very wide and unsteady, and the data will seldom tell two groups apart. ",
         "Check that the right column is chosen. (Fewer than ", DESIGN_DF_FEW, " is this tool's own line for this ",
         "warning, a convention and not a statistical rule.)")
}

# What the fit indices and the ranking of links leave out, by how the sample was drawn, so
#   that no sentence speaks of clusters the file does not record.
# fit: after the indices. basis: under the fit table. ranking: under what could be added.
# test: what the leftover correlations are tested with. claim, limit: the report's status row.
design_misses <- function(kind = NULL) switch(kind %||% "documented",
  documented = list(
    fit = "They are weighted, but take no account of the strata and sampling units the sample was drawn in.",
    basis = "They do not know that the sample was drawn in strata and sampling units, so no cut-off from a textbook applies to them as it stands.",
    ranking = "It ignores the strata and sampling units the sample was drawn in",
    test = "the survey's design",
    claim = "The fit indices suit a sample drawn in strata and sampling units",
    limit = "They are weighted but take no account of strata or sampling units."),
  interviewer = list(
    fit = "They are weighted, but take no account of how much answers vary between interviewers.",
    basis = "They do not know which interviewer did which interview, so no cut-off from a textbook applies to them as it stands.",
    ranking = "It ignores how much answers vary between interviewers",
    test = "the replicates of the sample",
    claim = "The fit indices suit answers collected by interviewers",
    limit = "They are weighted but take no account of variation between interviewers."),
  groups = list(
    fit = "They are weighted, but come from the main fit alone, so they have no interval.",
    basis = "They come from the main fit alone and have no interval, so do not hold them to a cut-off from a textbook.",
    ranking = "It comes from the main fit alone, not from the replicates",
    test = "the replicates of the sample",
    claim = "The fit indices have a margin of error of their own",
    limit = "They are weighted, but come from the main fit alone and have no interval."))

# The app renders the table; this is what a script calls to refuse to continue.
assert_design_ok <- function(checks) {
  bad = dplyr::filter(checks, status == "stop")
  if (nrow(bad))
    stop("Design specification failed:\n",
         paste0("  ", bad$check, ": ", bad$value, collapse = "\n"),
         call. = FALSE)
  invisible(checks)
}


# Section 4 is how the text describes the design. Every screen and the report
#   take their phrases from here, so the kind is decided in one place and the
#   wording for a documented design reads as it always has.
#______________________________________________________________________________

# name: the replicate method, for "a ... with N replicates"
# units: what the PSUs are, after "over N"
# method: the method in full, for the configuration and the report
# technical: the method as the report's technical box words it
# drawn: the report's paragraph on how the sample was drawn
# caveat: what the intervals do not reflect, or "" when nothing needs saying
# claim, basis: the report's status row for the replicate set
# narrower: the report's sentence when design intervals are the narrower ones
# strata: whether strata exist, so a statement about them can be left out
# estimator: "design-based", or "model-based" under a quota; estimator_label
#   is the same word capitalised, for legends and column names
# A quota sample's intervals are model-based, and "margin of error" is not
#   used for them.
design_words <- function(kind = "documented", quota = FALSE, n_psu, n_strata = 1L) {
  n = as.character(n_psu)
  why = paste("weighted so the figures describe the population rather than",
              "the people who happened to answer.")
  model_based = paste(
    "Respondents were selected by quota, not at random, so the intervals are",
    "model-based: they hold if selection is unrelated to the answers once the",
    "weighting variables are accounted for.")

  w = switch(kind,
    documented = list(
      name = "stratified jackknife", units = "PSUs",
      method = paste0("a stratified jackknife over ", n, " sampling units in ",
                      n_strata, " strata"),
      technical = paste0("a stratified jackknife over the ", n,
                         " primary sampling units"),
      reflects = "the survey's design: strata, clusters and weights",
      lead = paste0("Respondents were not selected one at a time. They were ",
                    "drawn in clusters within ", n_strata, " strata, from ", n,
                    " sampling units, and ", why),
      claim = "Every standard error comes from the survey design",
      narrower = paste("The design-based intervals are the narrower ones here,",
                       "which stratification can do."),
      strata = TRUE),
    interviewer = list(
      name = "delete-one-interviewer jackknife", units = "interviewers",
      method = paste0("a delete-one-interviewer jackknife over ", n,
                      " interviewers"),
      reflects = paste("the weights, and how much answers vary between",
                       "interviewers; it is not sample clustering, and",
                       "weighting adjustments are treated as fixed"),
      lead = paste("The file records the interviewer who completed each",
                   "interview and a weight, but no strata or sampling units.",
                   "Respondents were", why)),
    groups = list(
      name = "delete-one-group jackknife",
      units = "random groups of respondents",
      method = paste0("a delete-one-group jackknife over ", n,
                      " random groups of respondents"),
      reflects = "the weights only; weighting adjustments are treated as fixed",
      lead = paste("The file records a weight but no strata, sampling units",
                   "or interviewers. Respondents were", why)),
    stop("Unknown design kind: ", kind, call. = FALSE))

  documented = kind == "documented"
  # One of the units, for a sentence.
  w$unit = c(documented = "sampling unit", interviewer = "interviewer", groups = "random group")[[kind]]
  # The estimator word for every label, caption and column that names it.
  w$estimator = if (quota) "model-based" else "design-based"
  w$estimator_label = if (quota) "Model-based" else "Design-based"
  w$technical = w$technical %||% w$method
  w$claim = w$claim %||% "Every standard error comes from one replicate set"
  w$narrower = sub("design-based", w$estimator,
                   w$narrower %||% "The design-based intervals are the narrower ones here.")
  w$strata = isTRUE(w$strata)
  w$basis = paste0("One ", w$name, " replicate set drives the structure search, ",
                   "the measurement model and the group comparisons. Built on ",
                   "the whole frame and restricted with an index, so every ",
                   "stage carries the same replicates and the same degrees of ",
                   "freedom.")
  w$caveat = paste(c(if (!documented) paste0("The intervals reflect ",
                                             w$reflects, "."),
                     if (quota) model_based), collapse = " ")
  w$drawn = paste(c(
    w$lead,
    if (!documented) paste0("Intervals come from ", w$method, "."),
    if (nzchar(w$caveat)) w$caveat
    else "Every margin of error here is calculated from that design."),
    collapse = " ")
  w
}

# Display text worded for the run's estimator; the "Design-based" key stays.
estimator_words <- function(txt, w)
  gsub("design-based", w$estimator, gsub("Design-based", w$estimator_label, txt))

# The words for the design frozen in the configuration, counted on the frame.
cfg_design_words <- function(state) {
  design_words(state$cfg$design_kind %||% "documented",
               isTRUE(state$cfg$design_quota),
               n_psus(state$design_dat),
               dplyr::n_distinct(state$design_dat$strata))
}

# ---- stage_02_items ----------------------------------------------------

# Stage 3: nonresponse codes and item selection.

#   1. Nonresponse codes
#   2. The item frame
#   3. What the analyst looks at
#   4. Prompts

# Requires: dplyr, purrr, tibble, stringr, ggplot2


# Section 1 finds the nonresponse codes rather than asking for them. They are
#   in the file with labels attached, so typing them is a typo surface with no
#   upside.
#______________________________________________________________________________

# SPSS declares its user-missing values in the file, so they are read rather
#   than guessed. haven exposes them as the na_values attribute when the file is
#   read with user_na = TRUE, which is what read_survey() does.

# The label pattern is a fallback for files that carry no declaration -- Stata
#   in particular, where extended missing values arrive as tagged NAs. Short
#   forms are included because questionnaires use them: this file labels its
#   codes DK, NR and N/A rather than spelling them out.
NA_LABEL_PATTERNS <- paste(
  "^dk$", "^nr$", "^n/a$", "^na$", "^inap$",
  "no sabe", "no responde", "no contesta", "no aplica",
  "don't know", "dont know", "no answer", "no response",
  "refused", "declined", "not applicable", "missing",
  sep = "|")

detect_na_codes <- function(raw, variables) {
  purrr::map(variables, function(v) {
    x = raw[[v]]
    declared = attr(x, "na_values", exact = TRUE)
    lab = attr(x, "labels", exact = TRUE)
    key = if (length(lab)) rlang::set_names(names(lab), as.character(unname(lab)))
          else character(0)

    codes = if (length(declared)) as.numeric(declared) else {
      if (!length(lab)) return(NULL)
      hit = stringr::str_detect(tolower(names(lab)), NA_LABEL_PATTERNS)
      as.numeric(unname(lab[hit]))
    }
    if (!length(codes)) return(NULL)

    ch = as.character(codes)
    tibble::tibble(
      variable = v,
      code = codes,
      response = unname(dplyr::if_else(ch %in% names(key), key[ch], ch)),
      source = if (length(declared)) "declared" else "label")
  }) |>
    purrr::list_rbind() |>
    dplyr::count(code, response, source, name = "n_items") |>
    dplyr::arrange(dplyr::desc(n_items))
}


# A code is detected across the whole candidate set and then applied to every
#   item in the battery, which is right when the code means the same thing on
#   all of them and destroys data when it does not. 8 is "no aplica" on one
#   item and a point on a nought-to-ten scale on another; ticking it blanks
#   the scale answers, and they then read as item nonresponse for the rest of
#   the workflow -- a measurement error dressed as a coverage problem, with
#   nothing anywhere to say it happened.

# So the count is put in front of the analyst before they tick the box. A
#   substantive use is a value label on some item that is neither declared
#   user-missing on that item nor written like a nonresponse label. Anything
#   with a non-zero count here wants a look before it is treated as missing.
na_code_conflicts <- function(raw, variables, codes = NULL) {
  hits = purrr::map(variables, function(v) {
    x = raw[[v]]
    lab = attr(x, "labels", exact = TRUE)
    if (!length(lab)) return(NULL)

    val = suppressWarnings(as.numeric(unname(lab)))
    nm = names(lab)
    declared = suppressWarnings(as.numeric(attr(x, "na_values", exact = TRUE)))

    substantive = !is.na(val) & !(val %in% declared) &
      !grepl(NA_LABEL_PATTERNS, tolower(nm))
    if (!is.null(codes)) substantive = substantive & val %in% as.numeric(codes)
    if (!any(substantive)) return(NULL)

    tibble::tibble(variable = v, code = val[substantive],
                   response = nm[substantive])
  }) |>
    purrr::compact() |>
    purrr::list_rbind()

  # compact() first: list_rbind() over a list that is entirely NULL returns
  #   NULL rather than a zero-row tibble, and nrow(NULL) is NULL, which turns
  #   the guard below into an error instead of an answer.
  if (is.null(hits) || !nrow(hits))
    return(tibble::tibble(code = numeric(0), n_substantive = integer(0),
                          example = character(0)))

  split(hits, hits$code) |>
    purrr::map(function(d) tibble::tibble(
      code = d$code[1],
      n_substantive = nrow(d),
      example = paste0(d$variable[1], ': "', d$response[1], '"'))) |>
    purrr::list_rbind()
}


# Section 2 builds the item frame. Items are recoded to consecutive integers on
#   every row, so the estimation frame and the prediction frame are always on
#   the same coding. Levels come from the rows that will be fitted; a value seen
#   only outside that set becomes NA and drops out of that respondent's product.
#______________________________________________________________________________

# How many people answered each item, and how many answered each pair. The pair
#   counts are what catch a split ballot: two items asked of disjoint subsamples
#   are never answered by the same person, so no model can relate them however
#   well they belong together conceptually.
item_coverage <- function(item_dat) {
  M = !is.na(as.matrix(item_dat))
  joint = crossprod(M)
  diag_j = diag(joint)
  off = joint
  diag(off) = NA_integer_

  tibble::tibble(
    item = colnames(M),
    answered = as.integer(diag_j),
    min_shared = as.integer(apply(off, 1, min, na.rm = TRUE))) |>
    dplyr::mutate(flag = dplyr::if_else(
      min_shared == 0, "never answered alongside another item", NA_character_))
}

# item_map is a named character vector: analysis name = source variable.
build_item_frame <- function(raw, item_map, na_codes, complete_cases = TRUE,
                             min_items = NULL) {
  items = names(item_map)
  if (is.null(min_items)) min_items = ceiling(length(items) / 2)

  item_dat = raw |>
    dplyr::select(dplyr::all_of(item_map)) |>
    dplyr::mutate(dplyr::across(dplyr::everything(), function(x) {
      v = as.numeric(unclass(x))
      dplyr::if_else(v %in% na_codes, NA_real_, v)
    })) |>
    rlang::set_names(items)

  n_answered = rowSums(!is.na(item_dat))
  in_analysis = if (complete_cases) n_answered == length(items)
                else n_answered >= min_items

  # Halting here with the numbers is the difference between an analyst learning
  #   their battery spans a split ballot and an analyst watching the app die.
  if (sum(in_analysis) < 50L) {
    cov = item_coverage(item_dat)
    split = dplyr::filter(cov, min_shared == 0)
    stop(
      "Only ", sum(in_analysis), " respondents qualify for this battery",
      if (complete_cases) " (answered every item)"
        else paste0(" (answered at least ", min_items, " items)"), ".\n",
      "The most any respondent answered is ", max(n_answered), " of ",
      length(items), ".\n",
      if (nrow(split))
        paste0("These items are never answered alongside another item in the ",
               "battery, which usually means a split ballot: ",
               paste(split$item, collapse = ", "), ".\n") else "",
      "Choose items asked of the same respondents.",
      call. = FALSE)
  }

  item_levels = purrr::map(item_dat[in_analysis, ],
                           function(x) sort(unique(x[!is.na(x)])))
  cats = purrr::map_int(item_levels, length)

  item_dat = item_dat |>
    dplyr::mutate(dplyr::across(dplyr::everything(),
                                function(x) match(x, item_levels[[dplyr::cur_column()]])))

  list(item_dat = item_dat, items = items, cats = cats,
       item_levels = item_levels, n_answered = n_answered,
       in_analysis = in_analysis, min_items = min_items,
       dictionary = build_item_dictionary(raw, item_map, item_levels))
}

# Question wording and response labels in item_levels order, so the response
#   text lines up with the fitted category indices. This is what the labelling
#   prompt reads.
build_item_dictionary <- function(raw, item_map, item_levels) {
  tibble::tibble(item = names(item_map), variable = unname(item_map)) |>
    dplyr::mutate(
      question = purrr::map_chr(variable, function(v) {
        lab = attr(raw[[v]], "label", exact = TRUE)
        if (is.character(lab) && length(lab) == 1 && nzchar(lab)) lab else v
      }),
      responses = purrr::map2(variable, item, function(v, it) {
        vl = attr(raw[[v]], "labels", exact = TRUE)
        key = if (length(vl)) rlang::set_names(names(vl), as.character(unname(vl)))
              else character(0)
        vals = as.character(item_levels[[it]])
        unname(dplyr::if_else(vals %in% names(key), key[vals], vals))
      }))
}


# Section 3 is what the analyst reads before committing to a battery. Variation
#   is the thing to look for: an item everyone answers the same way carries no
#   information about who differs from whom, and it will pass every fit
#   statistic while contributing nothing.
#______________________________________________________________________________

item_summary <- function(frame) {
  cov = item_coverage(frame$item_dat)

  purrr::map(frame$items, function(it) {
    x = frame$item_dat[[it]]
    tab = table(x)
    tibble::tibble(
      item = it,
      categories = frame$cats[[it]],
      answered = sum(!is.na(x)),
      missing_pct = round(100 * mean(is.na(x)), 1),
      # An item nobody answered has no modal category; max() of an empty table
      #   returns -Inf with a warning, which is worse than saying so.
      modal_pct = if (length(tab)) round(100 * max(tab) / sum(tab), 1)
                  else NA_real_)
  }) |>
    purrr::list_rbind() |>
    dplyr::left_join(dplyr::select(cov, item, min_shared), by = "item") |>
    dplyr::mutate(flag = dplyr::case_when(
      is.na(modal_pct) ~ "no valid answers",
      min_shared == 0 ~ "never answered alongside another item",
      modal_pct >= 95 ~ "almost no variation",
      modal_pct >= 85 ~ "little variation",
      missing_pct >= 20 ~ "high item nonresponse",
      TRUE ~ NA_character_)) |>
    dplyr::arrange(dplyr::desc(modal_pct))
}

# The stacked bar of raw responses, missing included. Reuses the engine plot so
#   the app and the report show the same picture.
plot_items <- function(frame, title = "Response distribution") {
  plot_item_stack(frame$item_dat, frame$items, title, show_missing = TRUE)
}


# Section 4 hands the battery to the model. R computes every number; the model
#   reads them alongside the analyst's stated goal and argues once. It does not
#   decide, and the analyst's choice stands either way.
#______________________________________________________________________________

# The persona the model writes as is in www/reflexes/svymeasurement.md (ai_persona(),
#   ai_reflexes_prompt() in ai_reflexes.R).

# Every code that means "no answer" for THIS variable: the global list the
#   analyst ticked at the Items stage, plus whatever the file declares for this
#   column specifically.
# The global list is assembled by detect_na_codes() over the BATTERY candidate
#   variables and nothing else, so a demographic whose refusal code is 888888
#   while the battery's is 8 was never covered by it. read_survey() uses
#   user_na = TRUE, which keeps user-missing values live on purpose, so those
#   codes arrived at the recode screen as ordinary labelled categories, were
#   given group names, and became levels of a perfectly valid factor. One
#   question with four real answers came out with ten.
# na_range is read as well as na_values. SPSS declares "9990 THRU HIGHEST" as a
#   range rather than a list, and reading only na_values misses every code in
#   it.
demo_na_codes <- function(x, na_codes = numeric(0)) {
  v        = suppressWarnings(as.numeric(unclass(x)))
  declared = suppressWarnings(as.numeric(attr(x, "na_values", exact = TRUE)))
  rng      = suppressWarnings(as.numeric(attr(x, "na_range",  exact = TRUE)))

  in_range = if (length(rng) == 2L && all(is.finite(rng)))
    unique(v[!is.na(v) & v >= min(rng) & v <= max(rng)]) else numeric(0)

  unique(c(as.numeric(na_codes), declared[!is.na(declared)], in_range))
}

# Nonresponse on a domain variable is a level, not a hole.

# Refused, don't know, no answer and system missing are small one at a time,
#   so they are grouped into one level, placed last. Dropping them instead made
#   every domain table an estimate among the people who answered that question,
#   and the composition table a share of those people rather than of the
#   population -- with nothing on the page to say so.
# It covers nonresponse only. A substantive category the analyst chose to leave
#   blank (the recode example below blanks one gender category) stays excluded:
#   that is a decision about the domain, not a respondent declining to answer.
NOT_STATED <- "Not stated"

# The one place a domain variable becomes a factor. Its categories are the
#   values present in the data, in the order the source declares them.
# A level the file remembers and the data does not have is not a category: it
#   is a row with nobody in it, which the report would print as a phantom
#   group. droplevels() after the
#   factor() is belt and braces -- intersect() should have removed them
#   already, and if it has not, this is where it shows rather than three
#   screens later.
# Not stated is appended last, and only when someone is in it. An empty
#   level is exactly the phantom this function exists to prevent.
domain_factor <- function(val, lv) {
  lv = setdiff(intersect(lv, unique(val[!is.na(val)])), NOT_STATED)
  if (!length(lv))
    stop("No level survived the recode: every value was mapped to blank or to ",
         "a nonresponse code.", call. = FALSE)
  if (NOT_STATED %in% val) lv = c(lv, NOT_STATED)
  droplevels(factor(val, levels = lv))
}

# A variable's own distribution, which is all the recode step shows: one row
#   per value in code order, with interviews and the weighted share of the
#   whole file. Nonresponse values are marked; they become "Not stated".
value_table <- function(x, w, na_codes = numeric(0)) {
  v = as.numeric(unclass(x))
  tibble::tibble(code = v, value = as.character(haven::as_factor(x)), w = w) |>
    dplyr::filter(!is.na(code)) |>
    dplyr::group_by(code, value) |>
    dplyr::summarise(n = dplyr::n(), weighted = sum(w), .groups = "drop") |>
    dplyr::mutate(weighted = weighted / sum(w),
                  nonresponse = code %in% demo_na_codes(x, na_codes)) |>
    dplyr::arrange(code)
}

# A cut written as a map, so one check covers both: each substantive value is
#   given the band its number falls in. A value outside the breaks maps to ""
#   and check_map() names it.
cut_map <- function(x, breaks, labels, na_codes = numeric(0)) {
  vt = dplyr::filter(value_table(x, rep(1, length(x)), na_codes), !nonresponse)
  band = as.character(cut(vt$code, breaks = breaks, labels = labels))
  rlang::set_names(dplyr::coalesce(band, ""), vt$value)
}

# A working convention, not a statistical rule: below about thirty interviews
#   a level's mean carries an interval too wide to report.
RECODE_MIN_N <- 30L

# Values in the order given, a run of three or more neighbouring numbers written as a range:
#   "16", "17", "18", "21" gives "16 to 18", "21". all is every value, in order.
value_ranges <- function(v, all = v) {
  if (!length(v)) return(character(0))
  pos = match(v, all)
  v = v[order(pos)]; pos = sort(pos, na.last = TRUE)
  num = grepl("^-?[0-9.]+$", v)
  new = c(TRUE, dplyr::coalesce(diff(pos) != 1L, TRUE) | !num[-1] | !utils::head(num, -1L))
  unlist(purrr::map(unname(split(v, cumsum(new))), function(r)
    if (length(r) > 2L) paste(r[1], "to", r[length(r)]) else r))
}

# What is wrong with the cut points and band names as typed, in words, before any value is
#   put in a band. codes: the variable's values. character(0) when nothing is.
typed_list <- function(x) {
  x = trimws(strsplit(paste0(x %||% "", " "), ",", fixed = TRUE)[[1]])
  if (length(x) && !nzchar(x[length(x)])) x[-length(x)] else x
}
cut_problems <- function(breaks, bands, codes) {
  b = typed_list(breaks); nm = typed_list(bands)
  num = suppressWarnings(as.numeric(b))
  if (!length(b)) return("Give the cut points first, separated by commas, for example: -Inf, 29, 44, 59, Inf.")
  if (anyNA(num)) return(paste0("Not a number among the cut points: ", paste(shQuote(b[is.na(num)]), collapse = ", "), "."))
  if (is.unsorted(num, strictly = TRUE)) return("The cut points must go up, from the lowest to the highest.")
  if (length(num) < 3L) return("Two groups need at least three cut points: the lowest end, a cut between them, and the highest end.")
  out = sort(unique(codes[codes <= num[1] | codes > num[length(num)]]))
  c(if (length(nm) != length(num) - 1L) paste0("The number of band names is wrong: ", length(num), " cut points make ",
      length(num) - 1L, " bands, and ", n_verb(length(nm), "name was", "names were"), " given. Separate the names with commas."),
    if (!all(nzchar(nm))) "A band name is empty.",
    if (anyDuplicated(tolower(nm[nzchar(nm)]))) "Two bands have the same name.",
    if (length(out)) paste0("These values fall outside the cut points: ",
      paste(value_ranges(as.character(out), as.character(sort(unique(codes)))), collapse = ", "),
      ". Start with -Inf and end with Inf to take in every value."))
}

# The recode's checks: every failure, in words the analyst can act on; none means the map may
#   be applied. The six rules: every value has one group or is excluded; nonresponse stays
#   apart; only neighbours merge when the values are in order; group names are distinct; no
#   respondent is lost; every group has min_n interviews and somebody in every replicate.
#   map is named by value_table()'s labels; NA
#   excludes a value on purpose, "" is an empty box. rep_w: the design's
#   replicate weights; keep: the scored rows, which the last rule counts. "Not
#   stated" is exempt from it: nonresponse makes it, and it cannot be merged.
check_map <- function(map, x, na_codes, w, rep_w, ordered = FALSE,
                      min_n = RECODE_MIN_N, keep = rep(TRUE, length(x))) {
  vt = value_table(x, w, na_codes)
  sub = vt$value[!vt$nonresponse]
  nr = vt$value[vt$nonresponse]
  excl = names(map)[is.na(map)]
  map[is.na(map)] = ""; map = trimws(map)   # coalesce() would drop the NA's name
  fail = function(what, vals, then = NULL) if (length(vals))
    paste(c(paste0(what, ": ", paste(value_ranges(vals, unique(c(sub, vals))), collapse = ", "), "."), then), collapse = " ")

  given = map[names(map) %in% setdiff(sub, excl)]
  tgt = given[nzchar(given)]
  pos = match(names(tgt), sub)
  runs = purrr::keep(split(pos, tgt), function(p) max(p) - min(p) + 1L != length(p))
  blank = names(given)[!nzchar(given) & !grepl(NA_LABEL_PATTERNS, tolower(names(given)))]
  folded = split(unique(tgt), tolower(unique(tgt)))

  # Rules 5 and 6 need the map applied; a map rule 1 rejects cannot be.
  #   Excluded respondents come back NA and stay in the data and the design.
  m = rlang::set_names(ifelse(names(map) %in% excl, NA_character_, map), names(map))
  out = tryCatch(apply_map(x, m[!duplicated(names(m))], na_codes),
                 error = function(e) NULL)
  src = as.character(haven::as_factor(x))
  kept = !is.na(out %||% NA) | src %in% excl
  lv = if (is.null(out)) character(0) else setdiff(unique(tgt), NOT_STATED)
  small = purrr::keep(lv, function(l) sum(out == l & keep, na.rm = TRUE) < min_n)
  empty = purrr::keep(lv, function(l)
    any(colSums(rep_w[out %in% l & keep, , drop = FALSE]) <= 0))

  bad = c(
    fail("These values have no group name yet", union(setdiff(sub, names(map)), blank), "Give each one a group, or exclude it."),
    fail("These values are given a group more than once", unique(names(map)[duplicated(names(map))])),
    fail("These are not values of this variable", setdiff(names(map), vt$value)),
    fail("Don't know, refused and no answer stay apart as Not stated, so these cannot be put in a group",
         names(map)[names(map) %in% nr & nzchar(map)]),
    if (ordered) fail("The values are in order, and these groups join values that are not neighbours", names(runs)),
    fail("These group names differ only in capitals or spaces", unlist(purrr::keep(folded, function(f) length(f) > 1))),
    if (NOT_STATED %in% tgt) paste0("No group may be called ", NOT_STATED, ": that name is kept for people who gave no answer."))
  # These follow from any of the above, so they are said only when they are the reason.
  if (length(bad)) return(bad)
  c(if (!is.null(out) && !length(lv)) "Every value is excluded, so there is nothing to compare.",
    if (!is.null(out) && (sum(kept) != length(x) || !isTRUE(all.equal(sum(w[kept]), sum(w)))))
      paste0("The groups and the excluded values do not add up to the whole file: ", sum(kept), " of ",
             length(x), " interviews and ", sprintf("%.1f%%", 100 * sum(w[kept]) / sum(w)), " of the weight."),
    fail(paste("These groups have fewer than", min_n, "interviews in the analysis"), small, "Merge each with another, or exclude it."),
    fail("These groups have nobody in at least one replicate of the sample", empty, "Merge each with another, or exclude it."))
}


# Section 2 applies a specification. A spec is one entry per target variable:
#
#   list(source = "q1tc_r", kind = "map",
#        map = c("Hombre/masculino" = "Male", "Mujer/femenino" = "Female",
#                "No se identifica como hombre ni como mujer" = NA))
#
#   list(source = "q2", kind = "cut",
#        breaks = c(15, 29, 44, 59, Inf),
#        labels = c("16-29", "30-44", "45-59", "60+"))
#
# reference names the level that later contrasts are read against; the rest
#   follow in order of size.
#______________________________________________________________________________

apply_map <- function(x, map, na_codes) {
  v = as.numeric(unclass(x))
  src = as.character(haven::as_factor(x))
  # System missing and every declared or ticked nonresponse code.
  nonresp = is.na(v) | v %in% demo_na_codes(x, na_codes)
  src[nonresp] = NA_character_

  known = src %in% names(map) | is.na(src)
  unmatched = unique(src[!known])
  if (length(unmatched))
    stop("Source labels with no rule: ",
         paste(shQuote(unmatched), collapse = ", "),
         ". Every observed label must be given a group or left blank.",
         call. = FALSE)

  out = rep(NA_character_, length(src))
  hit = !is.na(src)
  out[hit] = unname(map[src[hit]])
  blank = !is.na(out) & !nzchar(out)
  out[blank] = NA_character_

  # A category left blank whose label reads as nonresponse (an undeclared DK
  #   or refusal code the analyst saw on the recode screen) is nonresponse.
  #   NA is a category excluded from this comparison on purpose: those
  #   respondents are carried as missing, never dropped.
  undeclared = blank & grepl(NA_LABEL_PATTERNS, tolower(src))
  out[nonresp | undeclared] = NOT_STATED
  out
}

# cut() turns anything outside the breaks into NA without a word, and with
#   right-closed intervals that includes a value sitting exactly on the lowest
#   break, so such values would vanish from every domain table. They stop the
#   run with the values named instead, because the fix -- widen the breaks, or
#   declare the code as nonresponse -- is the analyst's to choose.
apply_cut <- function(x, breaks, labels, na_codes) {
  v = as.numeric(unclass(x))
  nonresp = is.na(v) | v %in% demo_na_codes(x, na_codes)
  v[nonresp] = NA_real_
  out = as.character(cut(v, breaks = breaks, labels = labels))

  lost = !nonresp & is.na(out)
  if (any(lost))
    stop(sum(lost), if (sum(lost) == 1L) " value falls" else " values fall", " outside the cut points (",
         min(breaks), ", ", max(breaks), "]: ",
         paste(utils::head(sort(unique(v[lost])), 5), collapse = ", "),
         ". Widen the breaks (use -Inf or Inf at the ends), or declare those ",
         "codes as nonresponse.", call. = FALSE)

  out[nonresp] = NOT_STATED
  out
}

build_demo_frame <- function(raw, specs, na_codes = numeric(0)) {
  cols = purrr::imap(specs, function(s, nm) {
    val = switch(s$kind,
      map = apply_map(raw[[s$source]], s$map, na_codes),
      cut = apply_cut(raw[[s$source]], s$breaks, s$labels, na_codes),
      stop("Unknown recode kind: ", s$kind, call. = FALSE))

    # Levels in the order the source variable declares them: for a mapping,
    #   the order of the underlying codes (value_table() sorts on code);
    #   for a cut, the order of the bands. That is the reader's order on
    #   anything ordinal -- least to most education, worst to best -- and it is
    #   arbitrary but stable on anything nominal.

    # Frequency order was the previous rule and it scrambled every ordinal
    #   variable in the report: an education table running incomplete-primary,
    #   complete-secondary, incomplete-secondary is unreadable and the figure
    #   is worse.

    # The reference is not moved to the front. Nothing computes against it --
    #   every pair is tested against every other pair -- so moving it would buy
    #   only a display convention at the cost of the ordering. It is recorded
    #   in the spec and read from there.
    lv = switch(s$kind,
      map = unique(unname(s$map[!is.na(s$map) & nzchar(s$map)])),
      cut = s$labels)
    domain_factor(val, lv)
  })

  tibble::as_tibble(cols)
}


# Section 3 is the audit. Read once per dataset, before anything is fitted.
#______________________________________________________________________________

recode_audit <- function(raw, demo_dat, specs) {
  purrr::imap(specs, function(s, nm) {
    tibble::tibble(
      variable = nm,
      source_label = as.character(haven::as_factor(raw[[s$source]])),
      recoded = as.character(demo_dat[[nm]]))
  }) |>
    purrr::list_rbind() |>
    dplyr::count(variable, source_label, recoded, name = "n") |>
    dplyr::arrange(variable, dplyr::desc(n))
}


# Section 4 hands the observed labels to the model. It sees label text and
#   counts, never a respondent record, and it proposes groupings for the
#   analyst to accept or rewrite.
#______________________________________________________________________________

prompt_demo_grouping <- function(variable, label, levels_tbl, context,
                                 ordered = FALSE, failures = NULL) {
  rows = stringr::str_glue_data(levels_tbl, "  {value} (n = {n})")
  stringr::str_glue(
    "ANALYST CONTEXT\n{context}\n\n",
    "VARIABLE\n  {variable}: {label}\n\n",
    "OBSERVED CATEGORIES\n{paste(rows, collapse = '\n')}\n\n",
    "TASK\nPropose a grouping of these categories for use as a domain in",
    " survey estimation. Combine categories that are substantively similar,",
    " and combine any category too small to estimate within -- under ",
    RECODE_MIN_N, " respondents -- into a larger one where that is defensible.",
    " Give every category listed a group; none may be left out. Don't know,",
    " refused and no answer are not listed: they become 'Not stated'",
    " automatically, and no group may be called that.",
    "{if (ordered) ' The categories are in order: merge only neighbours.' else ''}",
    " Group names should be short, distinct and in English.\n\n",
    "{if (length(failures)) paste0('YOUR PREVIOUS GROUPING FAILED THESE CHECKS\n',
      paste0('  ', failures, collapse = '\n'), '\nFix every one.\n\n') else ''}",
    "Return only valid JSON, no prose and no markdown fences:\n",
    '{{"groups": [{{"source": "...", "group": "..."}}]}}')
}

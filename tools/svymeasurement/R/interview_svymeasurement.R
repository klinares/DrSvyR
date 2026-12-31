# interview_svymeasurement.R: what svymeasurement hands the shared interview
#   (R/chat.R): its five stages, what the tool adds to each stage's summary, the
#   step each Approve starts, and what a start over resets. Each Approve calls
#   apply_fields(), and the survey's also run_search()
#   (R/apply_svymeasurement.R). Function definitions and constants only.

# The stages, in the order they first appear in APP_FIELDS, with the words the
#   summary's heading uses.
MEAS_STAGES <- c(design = "the survey and its design", survey = "the battery and the search", model = "the structure",
                 items = "the items", groups = "the names and the comparison")

# A field's own inputs on a working card are drawn only on the hand route
#   (hand_route(), opened on the setup cards); the results stay.
meas_hand_open <- function(state) isTRUE(state$hand_open)

# Whether a stage's Approve still holds.
meas_step_ok <- function(state, stage) approval_holds(state, APP_FIELDS, stage)

# Whether the report can be made: every step before the groups is approved, and the names and
#   the classification are the ones approved. A comparison being added is not in the report
#   yet, so it does not hold it back.
meas_report_ready <- function(state) {
  a = state$approvals$groups$snapshot
  own = c("names", "classification")
  !is.null(a) && !is.null(state$scored) && meas_step_ok(state, "items") &&
    identical(a[own], rlang::set_names(purrr::map(own, function(id) field_value(state, id)), own))
}

meas_n <- function(x) format(x, big.mark = ",")

# A rough duration in words.
meas_eta_words <- function(s) if (s < 90) paste(max(5, 5 * round(s / 5)), "seconds") else paste(round(s / 60), "minutes")

# ---- what the tool adds to each summary (mod_chat_server(summary_extra =)) -------------
# Words only, from the fields' values (the one in use, or the proposal Approve would put
#   in use) and the caches the checks fill, so the same values always give the same words.
#   An element named with a field id replaces that field's value; the rest are findings.

meas_summary <- function(state, stage)
  tryCatch(switch(stage, design = summary_design_stage(state), survey = summary_survey(state), model = summary_model(state),
                  items = summary_items(state), groups = summary_groups(state), character(0)),
           error = function(e) paste("The tool could not describe this step:", conditionMessage(e)))

# The first stage: the file, the survey's details and the design, approved on their own, so
#   the design is never left waiting for the battery.
summary_design_stage <- function(state) {
  raw = meas_raw(state)
  dv = field_slot(state, "design")$value
  c(if (!is.null(raw)) c(data = paste0(field_value(state, "data"), ": ", meas_n(nrow(raw)), " respondents and ",
                                       meas_n(ncol(raw)), " variables")),
    if (!is.null(dv) && !is.null(raw)) summary_design(state, dv),
    "Approve puts this design in use; the battery and the search come next.")
}

summary_survey <- function(state) {
  bv = field_slot(state, "battery")$value
  kr = field_value(state, "k_range")
  c(if (!is.null(bv) && !is.null(meas_raw(state))) summary_battery(state, bv),
    if (!is.null(kr)) c(k_range = range_words(kr), summary_search(state, kr, bv)))
}

# The design in words: its kind, documented in the file or assumed, the columns, the
#   quota box, the replicate method, and the checks.
summary_design <- function(state, v) {
  p = design_parts(v)
  d = meas_design(state, v)
  if (inherits(d, "error")) return(paste("The design could not be built:", conditionMessage(d)))
  w = design_words(p$kind, p$quota, n_psus(d$dd), dplyr::n_distinct(d$dd$strata))
  few = design_few_words(n_psus(d$dd), w$units, d$degf)
  c(design = paste0(DESIGN_KINDS[[p$kind]], ", ",
         if (identical(p$kind, "documented")) "as the file documents it" else "assumed: the file holds no strata and sampling units",
         "; ", paste(tolower(DESIGN_ROLE_LABELS[names(p$map)]), p$map, collapse = ", "),
         ". Selected by quota: ", if (p$quota) "yes" else "no", ". The intervals come from ", w$method,
         " and are ", w$estimator, ".", if (nzchar(w$caveat)) paste0(" ", w$caveat),
         " ", checked_words(d$checks)),
    if (!is.null(few)) paste("Read this before you approve.", few))
}

# The design's checks in one line, for the card and the summary: the warnings named.
checked_words <- function(checks) {
  bad = dplyr::filter(checks, status != "ok")
  if (!nrow(bad)) return("Checked: nothing to warn about.")
  paste0("Checked: ", n_verb(nrow(bad), "warning", "warnings"), " to read (", paste0(bad$check, ": ", bad$value, collapse = "; "), ").")
}

# The battery and its check: how the answers are treated, who qualifies, and the items flagged.
summary_battery <- function(state, v) {
  p = battery_parts(v)
  b = meas_battery(state, v)
  if (inherits(b, "error")) return(paste("The battery could not be summarised:", conditionMessage(b)))
  fr = b$frame
  fl = filter(b$summary, !is.na(flag))
  complete = fr$min_items >= length(fr$items)
  c(battery = paste0(length(p$items), " items (", paste(p$items, collapse = ", "), "); answer codes read as ",
           "don't know or refused: ", if (length(p$na_codes)) paste(p$na_codes, collapse = ", ") else "none",
           "; the answers are treated as ", tolower(MEAS_SCALES[[b$scale]]),
           if (b$scale == b$recommended) ", as recommended for these items" else paste0(
             "; the tool recommends ", tolower(MEAS_SCALES[[b$recommended]]), " for these items"),
           "; ", if (complete) "respondents who answered every item are used" else "respondents who answered at least one item are used",
           ". The check: ", meas_n(sum(fr$in_analysis)), " of ", meas_n(nrow(fr$item_dat)), " respondents qualify",
           if (nrow(fl)) paste0("; flagged: ", paste0(fl$item, " (", fl$flag, ")", collapse = ", ")), "."),
    if (b$scale == "ordinal" && !is.null(state$design_dat)) merged_preview(state, v, fr))
}

# Which answers will be counted together, before the battery is approved.
merged_preview <- function(state, v, fr) {
  key = paste0("merged:", digest::digest(list(meas_path(state, field_value(state, "data")), battery_parts(v),
                                              state$design_map, state$design_kind)))
  got = meas_cache(state, key, function() {
    d = state$design_dat
    use = fr$in_analysis & !is.na(d$wt) & d$wt > 0
    col = collapse_sparse(fr$item_dat[use, ], fr$items, d$psu[use], d$strata[use])
    merged_words(structure(label_merged(col$merged, fr$dictionary), unit = design_unit(state$design_kind)))
  })
  if (inherits(got, "error")) conditionMessage(got) else got
}

# The factor counts to explore and the search's time estimate.
summary_search <- function(state, kr, bv) {
  r = k_range_parts(kr)
  b = if (!is.null(bv)) meas_battery(state, bv)
  ok = !is.null(b) && !inherits(b, "error")
  p = if (ok) length(b$frame$items)
  use = if (ok) explorable_range(r$range, p) else r$range
  R = if (!is.null(state$design_dat)) n_psus(state$design_dat) else 80L
  paste0("The search: it compares the answers with random data and explores from ", min(use), " to ", max(use),
         if (max(use) == 1) " factor" else " factors",
         if (ok && !identical(as.integer(use), as.integer(r$range)))
           paste0(" (", p, " items cannot tell more than ", max_explorable(p), " apart)"),
         if (ok) paste0(", in about ", meas_eta_words(search_seconds(p, R, use))),
         ". Approve starts it, unless it has already run on exactly these settings, and the page does not respond while it runs.")
}

# The structure proposed or in use, in words, beside what the search found.
summary_model <- function(state) {
  v = field_slot(state, "model")$value
  if (is.null(state$search)) return("The search has not run.")
  if (is.null(v)) return(search_sentences(state$search))
  spec = spec_parts(v)$spec
  k = length(spec$factors)
  sol = filter(solution_rows(state$search), Factors == k)
  c(model = spec_words(spec),
    search_sentences(state$search)[1],
    if (nrow(sol)) paste0("The exploratory solution with ", k, if (k == 1) " factor: " else " factors: ", sol$Solution, "."),
    spec_notes(spec, state$cfg$items),
    paste0("Approve fits this structure and refits it on every replicate of the sample for the intervals, in about ",
           meas_eta_words(model_seconds(length(state$cfg$items), state$analysis$replicates,
                                        gaps = !state$cfg$ordered && !state$cfg$complete_cases)),
           "; the page does not respond while it runs."))
}

# The items kept and dropped, with the reason.
summary_items <- function(state) {
  kept = as.character(unlist(field_slot(state, "keep_items")$value))
  drop = setdiff(battery_items_now(state), kept)
  if (!length(drop)) return(c(
    if (!is.null(state$model)) fit_sentences(state$model, state$measure, state$model_check),
    if (!is.null(state$model)) model_cautions(state$model, state$measure, state$model_check, labels = factor_labels(state)),
    "Every item is kept. Approve accepts the model; the names come next."))
  why = format_value(field_value(state, "drop_reason"))
  c(paste0("Kept: ", paste(kept, collapse = ", "), ". Dropped: ", paste(drop, collapse = ", "), ", because: ",
           if (nzchar(why)) sub("([^.!?])$", "\\1.", trimws(why)) else "no reason given."),
    paste("Approve removes them from the battery and logs the round. The search, the structure and everything after",
          "them are cleared, and the tool shows the survey again: its Approve runs the search on the items kept."))
}

# The names, the comparison and its hypothesis, and any recode.
summary_groups <- function(state) {
  nm = field_value(state, "names")
  dom = field_value(state, "domain")
  rv = field_slot(state, "recode")$value
  cb = state$codebook %||% meas_codebook(state)
  lab = if (!is.null(dom)) coalesce(cb$label[match(dom, cb$variable)], dom)
  c(if (!is.null(nm)) c(names = names_words(nm)),
    if (!is.null(dom)) c(domain = paste0(dom, if (!identical(lab, dom)) paste0(" (", lab, ")"))),
    if (!is.null(rv)) c(recode = recode_words(rv)),
    if (length(state$domains)) paste0("Compared already: ", paste(names(state$domains), collapse = ", "), "."),
    if (!is.null(rv)) paste0("Approve compares the groups, refitting the model with the groups in it on every replicate, in about ",
                             meas_eta_words(comparison_seconds(state)), ", and adds the result to card 4.")
    else "Approve unlocks the report.")
}

# ---- the step after each Approve (mod_chat_server(approved =)) -------------------------
# Each applies the fields at once (apply_fields() acts only on what changed, so the page's
#   observer changes nothing when it runs next) and returns the tool's line.

meas_approved <- function(stage, state) switch(stage,
  design = approved_design(state), survey = approved_survey(state), model = approved_model(state),
  items = approved_items(state), groups = approved_groups(state), NULL)

SEE_MESSAGE <- "see the message on the page."

approved_design <- function(state) {
  apply_fields(state)
  if (is.null(state$design_dat)) return(paste("Approved, but the tool could not build the design:", SEE_MESSAGE))
  # A design changed after the battery was approved: the search rests on the design, so it
  #   runs again here rather than wait for an Approve that already holds.
  if (meas_step_ok(state, "survey") && !is.null(state$cfg) && !search_current(state)) {
    if (!isTRUE(run_search(state))) return(paste("Approved, but the search on the new design did not finish:", SEE_MESSAGE))
    return("Approved. The design is in use, and the search was run again on it: its results are on card 1 of the Measurement tab.")
  }
  "Approved. The design is in use; the battery comes next."
}

approved_survey <- function(state) {
  apply_fields(state)
  if (is.null(state$cfg)) return(paste("Approved, but the battery could not be put in use, so the search did not run:", SEE_MESSAGE))
  if (search_current(state)) return("Approved. The search on these settings has already run, so it was not run again: its results are on card 1 of the Measurement tab.")
  if (!isTRUE(run_search(state))) return(paste("Approved, but the search did not finish:", SEE_MESSAGE))
  paste("Approved. The search has run: its results are on card 1 of the Measurement tab.", search_sentences(state$search)[1])
}

approved_model <- function(state) {
  apply_fields(state)
  if (is.null(state$model)) return(paste("Approved, but the tool could not fit this structure:", SEE_MESSAGE))
  if (!state$model_check$ok)
    return(paste0("Approved and fitted, but this model cannot be accepted, because ", unacceptable_words(state$model_check), ". ",
                 paste(state$model_check$problems, collapse = " "), " ",
                 "It is on card 2 of the Measurement tab, without intervals. Choose another structure, or remove an item."))
  paste0("Approved. The structure is fitted, with intervals from ", state$measure$replicates,
         " replicates: the results are on card 2 of the Measurement tab.")
}

approved_items <- function(state) {
  kept = as.character(unlist(field_value(state, "keep_items")))
  drop = setdiff(battery_items_now(state), kept)
  apply_fields(state)
  if (!length(drop)) return("Approved. Every item is kept and the model is accepted.")
  paste0("Approved. ", paste(drop, collapse = ", "), " left the battery and the round is logged. The search, the structure ",
         "and the cards after them are cleared: the tool shows the survey again, and its Approve runs the search on the items kept.")
}

approved_groups <- function(state) {
  before = names(state$domains)
  asked = !is.null(field_value(state, "recode"))
  apply_fields(state)
  if (!is.null(field_value(state, "names")) && is.null(state$scored))
    return(paste("Approved, but the respondents could not be placed on the factors:", SEE_MESSAGE))
  added = setdiff(names(state$domains), before)
  if (length(added))
    return(paste0("Approved. The comparison by ", state$domains[[added[1]]]$label, " is on card 4 of the Measurement tab. ",
                  if (!isTRUE(state$domains[[added[1]]]$latent$admissible))
                    paste0("No pair of groups was tested, because ", groups_model_words(state$domains[[added[1]]]), ". "),
                  "The report can be downloaded from the strip on the Measurement tab, or name another variable to compare by."))
  if (asked) return(paste("Approved, but the comparison did not finish:", SEE_MESSAGE))
  "Approved. The report can be downloaded from the strip on the Measurement tab. To compare groups, name a variable to compare by."
}

# ---- start over ---------------------------------------------------------------------------
# After the analyst's start over (state$restarts, raised by the shared fields_restart(),
#   which empties the fields at once). This runs before the observer that applies the
#   fields (priority 10 over its 0), so the results are still there:
#   1. What the cards show and what the report would hold are kept as display text, in
#      state$before_restart. Nothing computes from it.
#   2. The results are emptied through the existing path (apply_fields() with every field
#      empty), and each card that held one says it was cleared because the analyst started
#      over. What was drafted for the report from them is cleared with them.
#   The decision log keeps every earlier decision.
meas_restarted <- function(state) isolate({
  before = tryCatch(meas_before_restart(state), error = function(e) NULL)
  if (length(before$cards) || !is.null(before$report)) state$before_restart <- before
  decided = c(c1 = !is.null(state$model), c2 = isTRUE(state$items_decided),
              c3 = !is.null(state$scored), c4 = length(state$domains) > 0)
  apply_fields(state)
  cl = state$ws_cleared %||% list()
  cl[names(decided)[decided]] = "you started over"
  state$ws_cleared <- if (length(cl)) cl
  null_slots(state, c("domain_reads", "report_summary", "report_not_answered", "report_briefs", "report_evidence",
                      "report_summary_for", "prose_reviewed", "names_draft", "open_domain", "open_card"))
})

MEAS_BEFORE_LINE <- "From before you started over, and no longer current. A new result on this card replaces it."
MEAS_BEFORE_FILE <- "report_before_start_over.html"

# What is on the page at a start over, as display text: one HTML string per working card
#   that shows a result (its charts as PNG data URIs, its tables), and the report as the
#   report functions build it then, marked as earlier. state$meas_report_ok is whether the
#   groups' Approve held just before (kept by the working cards; the approvals are already gone).
meas_before_restart <- function(state) isolate({
  time = format(Sys.time(), "%Y-%m-%d %H:%M")
  report = if (!is.null(state$scored)) tryCatch({
    dest = wise_path("output", MEAS_BEFORE_FILE)
    fs::file_copy(build_report_html(state, current_prose(state, "report_summary"), current_prose(state, "report_not_answered"), meas_classification(state)),
                  dest, overwrite = TRUE)
    meas_mark_report(dest, paste0(
      "Earlier results, from before you started over (", time, "). They are no longer current: the analysis was ",
      "started over after this report was built. ",
      if (isTRUE(state$meas_report_ok)) "Every step in it had been approved when you started over."
      else "Not every step in it had been approved when you started over: read it as a draft."))
    dest
  }, error = function(e) NULL)
  list(time = time, cards = meas_snapshot_cards(state), report = report)
})

# A line at the top of a report file, under its title bar, in a box of its own.
meas_mark_report <- function(path, text) {
  h = paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  box = paste0("<div class=\"meas-before-report\" style=\"border:2px solid #b40404; padding:8px 12px; margin:0 0 1rem 0;\">",
               "<strong>", htmltools::htmlEscape(text), "</strong></div>")
  writeLines(sub("(<main[^>]*>)", paste0("\\1", box), h, perl = TRUE), path, useBytes = TRUE)
  invisible(path)
}

# The results each working card shows, as tables. A card with no result, or one that cannot
#   be drawn, is left out.
meas_snapshot_cards <- function(state) isolate({
  # The cards' own table, so a number reads the same here as it did there.
  tab = function(d) ws_table(d)
  one = function(f) tryCatch(as.character(f()), error = function(e) NULL)
  labs = factor_labels(state)
  dict = state$analysis$dictionary
  shown = function() loading_rows(state$model, state$measure, dict) |>
    transmute(Factor = factor_label(factor, labs), Item = item, Question = question, Loading = shown)
  purrr::compact(list(
    c1 = if (!is.null(state$search)) one(function() tagList(
      map(search_sentences(state$search), tags$p), tab(ws_index(mutate(solution_rows(state$search), Factors = as.integer(Factors)))))),
    c2 = if (!is.null(state$model)) one(function() tagList(
      tags$p(spec_words(state$spec, labs)), map(fit_sentences(state$model, state$measure, state$model_check), tags$p),
      tab(shown()))),
    c3 = if (!is.null(state$scored)) one(function() tab(
      transmute(state$labels, Factor = Label, Description, `High means` = High_end))),
    c4 = if (length(state$domains)) one(function() tagList(imap(state$domains, function(e, v) tags$div(
      class = "border-top pt-2", tags$h6(aux_heading(state, v)), tags$p(class = "small", tags$em("Hypothesis: "), e$hypothesis),
      tab(filter(e$dom, estimator == "Latent") |>
            transmute(Factor = factor_label(factor, labs), Group = level, `Group mean` = shown, Interviews = n)),
      tags$h6("Pairs found to differ"), tags$pre(class = "small", resolved_pairs(e, v, labs))))))))
})

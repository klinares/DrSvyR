# interview_svysegment.R: what svysegment hands the shared interview (R/chat.R,
#   phase T8): its five stages, what R adds to each stage's summary, the step
#   each Approve starts, and what a start over resets. The computing itself is
#   untouched: each Approve calls the functions the stage's Fit or Confirm
#   called before, apply_fields() and run_search() (R/apply_svysegment.R).
#   Function definitions and constants only.

# The stages, in the order they first appear in APP_FIELDS, with the words the
#   summary's heading uses.
SEG_STAGES <- c(design = "the survey and its design", survey = "the battery and the search", count = "the number of segments",
                items = "the items", groups = "the names and the comparison")

# A field's own inputs on a Workspace card are drawn only on the hand route
#   (hand_route(), opened on the setup cards); the results stay.
seg_hand_open <- function(state) isTRUE(state$hand_open)

# Whether a stage's Approve still holds.
seg_step_ok <- function(state, stage) approval_holds(state, APP_FIELDS, stage)

seg_n <- function(x) format(x, big.mark = ",")

# A search's rough duration, in the words card 1 used.
seg_eta_words <- function(s) if (s < 90) paste(round(s), "seconds") else paste(round(s / 60), "minutes")

# ---- what R adds to each summary (mod_chat_server(summary_extra =)) -------------------
# Words only, from the fields' values (the one in use, or the proposal Approve would put
#   in use) and the caches R's checks fill, so the same values always give the same words.
#   An element named with a field id replaces that field's value; the rest are R's findings.

seg_summary <- function(state, stage)
  tryCatch(switch(stage, design = summary_design_stage(state), survey = summary_survey(state), count = summary_count(state),
                  items = summary_items(state), groups = summary_groups(state), character(0)),
           error = function(e) paste("The tool could not describe this step:", conditionMessage(e)))

# The first stage (since the user's T8 review): the file, the survey's details and the
#   design, approved on their own, so the design is never left waiting for the battery.
summary_design_stage <- function(state) {
  raw = seg_raw(state)
  dv = field_slot(state, "design")$value
  c(if (!is.null(raw)) c(data = paste0(field_value(state, "data"), ": ", seg_n(nrow(raw)), " respondents and ",
                                       seg_n(ncol(raw)), " variables")),
    if (!is.null(dv) && !is.null(raw)) summary_design(state, dv),
    "Approve puts this design in use; the battery and the search come next.")
}

summary_survey <- function(state) {
  raw = seg_raw(state)
  bv = field_slot(state, "battery")$value
  kr = field_value(state, "k_range")
  c(if (!is.null(bv) && !is.null(raw)) summary_battery(state, bv),
    if (!is.null(kr)) summary_search(state, kr, bv))
}

# The design in words: its kind, documented in the file or assumed, the columns, the
#   quota box, the replicate method, and R's checks.
summary_design <- function(state, v) {
  p = design_parts(v)
  d = seg_design(state, v)
  if (inherits(d, "error")) return(paste("The design could not be built:", conditionMessage(d)))
  w = design_words(p$kind, p$quota, dplyr::n_distinct(d$dd$psu), dplyr::n_distinct(d$dd$strata))
  chk = d$checks
  flagged = dplyr::filter(chk, status != "ok")
  paste0("The design: ", DESIGN_KINDS[[p$kind]], ", ",
         if (identical(p$kind, "documented")) "as the file documents it" else "assumed: the file holds no strata and sampling units",
         "; ", paste(DESIGN_ROLE_LABELS[names(p$map)], p$map, collapse = ", "),
         ". Selected by quota: ", if (p$quota) "yes" else "no", ". The intervals come from ", w$method,
         " and are ", w$estimator, ".", if (nzchar(w$caveat)) paste0(" ", w$caveat),
         " The checks: stops ", sum(chk$status == "stop"), ", warnings ", sum(chk$status == "warn"),
         if (nrow(flagged)) paste0(" (", paste0(flagged$check, " ", flagged$value, collapse = "; "), ")"), ".")
}

# The battery and R's check of it: who qualifies, and the items R flags.
summary_battery <- function(state, v) {
  p = battery_parts(v)
  b = seg_battery(state, v)
  if (inherits(b, "error")) return(paste("The battery could not be summarised:", conditionMessage(b)))
  fr = b$frame
  fl = dplyr::filter(b$summary, !is.na(flag))
  paste0("The battery: ", length(p$items), " items (", paste(p$items, collapse = ", "), "); answer codes read as ",
         "don't know or refused: ", if (length(p$na_codes)) paste(p$na_codes, collapse = ", ") else "none",
         "; ", if (p$complete) "fitted on item-complete cases only" else "fitted on every respondent with enough answers",
         ". The check: ", seg_n(sum(fr$in_analysis)), " of ", seg_n(nrow(fr$item_dat)), " respondents qualify",
         if (nrow(fl)) paste0("; flagged: ", paste0(fl$item, " (", fl$flag, ")", collapse = ", ")), ".")
}

# The counts to fit and the search's time estimate (card 1's, fit_seconds()).
summary_search <- function(state, kr, bv) {
  r = k_range_parts(kr)
  b = if (!is.null(bv)) seg_battery(state, bv)
  eta = if (!is.null(b) && !inherits(b, "error"))
    paste0(", roughly ", seg_eta_words(fit_seconds(r$range, sum(b$frame$in_analysis), length(b$frame$items))))
  paste0("The search: it fits from ", r$from, " to ", r$to, " segments", eta, ". Approve starts it, unless it has ",
         "already run on exactly these settings, and the page does not respond while it runs.")
}

# The count chosen, beside what the search found at each count.
summary_count <- function(state) {
  s = state$search
  if (is.null(s)) return("The search has not run.")
  k = suppressWarnings(as.integer(unlist(field_slot(state, "k")$value))[1])
  f = size_facts(s$stats, sum(state$item_frame$in_analysis))
  row = dplyr::filter(f, Segments == k)
  c(paste0("The search fitted ", min(f$Segments), " to ", max(f$Segments), " segments; rank on BIC by count (1 is the lowest BIC): ",
           paste0(f$Segments, ": ", f$`Rank on BIC`, collapse = "; "), "."),
    if (nrow(row)) paste0("At ", k, " segments: rank ", row$`Rank on BIC`, " on BIC; the smallest segment is ",
                          row$`Smallest segment`, "; converged: ", row$Converged, "."),
    "Approve uses this fit from the search and refits it in every replicate for the intervals.")
}

# The items kept and dropped, with the reason.
summary_items <- function(state) {
  kept = as.character(unlist(field_slot(state, "keep_items")$value))
  drop = setdiff(battery_items_now(state), kept)
  if (!length(drop)) return("Every item is kept. Approve accepts the model; the names come next.")
  why = format_value(field_value(state, "drop_reason"))
  c(paste0("Kept: ", paste(kept, collapse = ", "), ". Dropped: ", paste(drop, collapse = ", "), ", because: ",
           if (nzchar(why)) why else "no reason given", "."),
    paste("Approve removes them from the battery and logs the round. The search, the count and everything after",
          "them are cleared, and the tool shows the survey again: its Approve runs the search on the items kept."))
}

# The names, the comparison and its hypothesis, and any recode.
summary_groups <- function(state) {
  nm = field_value(state, "names")
  dom = field_value(state, "domain")
  hyp = field_value(state, "hypothesis")
  rv = field_slot(state, "recode")$value
  cb = state$codebook %||% seg_codebook(state)
  lab = if (!is.null(dom)) dplyr::coalesce(cb$label[match(dom, cb$variable)], dom)
  recode = if (!is.null(rv)) local({
    m = recode_parts(rv, list())$map
    g = split(names(m)[!is.na(m)], m[!is.na(m)])
    paste0("The recode: ", paste0(names(g), " gets ", purrr::map_chr(g, paste, collapse = ", "), collapse = "; "),
           if (anyNA(m)) paste0("; left out: ", paste(names(m)[is.na(m)], collapse = ", ")), ".")
  })
  c(if (!is.null(nm)) c(names = paste0(names_table(nm)$target, ". ", names_table(nm)$Label, collapse = "; ")),
    if (!is.null(dom)) paste0("The comparison: ", dom, " (", lab, "). Hypothesis: ",
                              if (is.null(hyp)) "not given yet." else sub("([^.!?])$", "\\1.", trimws(format_value(hyp)))),
    recode,
    if (length(state$domains)) paste0("Compared already: ", paste(names(state$domains), collapse = ", "), "."),
    if (!is.null(rv)) "Approve runs the comparison on the replicates and adds it to card 4."
    else "Approve unlocks the report.")
}

# ---- the step after each Approve (mod_chat_server(approved =)) -------------------------
# Each calls what the stage's button called before, with the same arguments, in the same
#   order: Fit (survey) was apply_fields() and then run_search() over the applied range,
#   under the same progress bar; Confirm on k, keep_items and recode confirmed the field,
#   and the observer then ran apply_fields(), which these call at once (apply_fields()
#   acts only on what changed, so the observer's next run changes nothing). Returns R's line.

seg_approved <- function(stage, state) switch(stage,
  design = approved_design(state), survey = approved_survey(state), count = approved_count(state),
  items = approved_items(state), groups = approved_groups(state), NULL)

# The search starts on the survey's Approve (Kevin's decision, T8): no Fit button. A search
#   already run on exactly these settings (search_current()) is not run again, so an
#   Approve after a change that does not touch the search (the notes, the design's kind)
#   keeps it and what follows from it, as a design change kept it before.
approved_design <- function(state) {
  apply_fields(state)
  if (is.null(state$design_dat)) return("Approved, but the tool could not build the design: see the message on the page.")
  # A design changed after the search: the battery and the search were approved already and
  #   still hold, so the configuration is written again and the search kept, not run again.
  if (seg_step_ok(state, "survey") && !is.null(state$search))
    return("Approved. The design is in use; the battery and the search you approved still hold, so the search was not run again.")
  "Approved. The design is in use; the battery comes next."
}

approved_survey <- function(state) {
  apply_fields(state)
  if (is.null(state$cfg)) return("Approved, but the configuration could not be written, so the search did not run: see the message on the page.")
  if (search_current(state)) return("Approved. The search on these settings has already run, so it was not run again: its results are on card 1 of the Segments tab.")
  n = length(state$cfg$K_range)
  ok = withProgress(message = "Fitting", value = 0,
                    run_search(state, function(k) incProgress(1 / n, detail = paste(k, "segments"))))
  if (!isTRUE(ok)) return("Approved, but the search did not finish: see the message on the page.")
  paste0("Approved. The search fitted ", min(state$cfg$K_range), " to ", max(state$cfg$K_range),
         " segments: its results are on card 1 of the Segments tab.")
}

approved_count <- function(state) {
  apply_fields(state)
  if (is.null(state$dimension)) return("Approved, but the tool could not use this count: see the message on the page.")
  paste0("Approved. Using ", state$dimension, " segments: their profiles, with intervals from every replicate, ",
         "are on cards 2 and 3 of the Segments tab.")
}

approved_items <- function(state) {
  kept = as.character(unlist(field_value(state, "keep_items")))
  drop = setdiff(battery_items_now(state), kept)
  apply_fields(state)
  if (!length(drop)) return("Approved. Every item is kept and the model is accepted.")
  paste0("Approved. ", paste(drop, collapse = ", "), " left the battery and the round is logged. The search, the count ",
         "and the cards after them are cleared: the tool shows the survey again, and its Approve runs the search on the items kept.")
}

approved_groups <- function(state) {
  before = names(state$domains)
  apply_fields(state)
  added = setdiff(names(state$domains), before)
  if (length(added))
    return(paste0("Approved. The comparison by ", state$domains[[added[1]]]$label, " is on card 4 of the Segments tab. ",
                  "The report can be downloaded from the strip on the Segments tab, or name another variable to compare by."))
  "Approved. The report can be downloaded from the strip on the Segments tab. To compare groups, name a variable to compare by."
}

# ---- start over ---------------------------------------------------------------------------
# After the analyst's start over (state$restarts, raised by the shared fields_restart()).
#   fields_restart() empties the fields at once, inside the strip's click, but svysegment's
#   results are emptied only when the observer that applies the fields runs, at the next
#   flush; this runs first (priority 10 over its 0), so the results are still there:
#   1. What the cards show and what the report would hold are kept as display text, in
#      state$before_restart (seg_before_restart()). Nothing computes from it: it is HTML
#      and a report file, read only by the cards' stale panels and the downloads.
#   2. The results are emptied through the existing path (apply_fields() with every field
#      empty), and each card that held one says it was cleared because the analyst started
#      over. What was drafted for the report from them is cleared with them.
#   The decision log keeps every earlier decision.
seg_restarted <- function(state) isolate({
  before = tryCatch(seg_before_restart(state), error = function(e) NULL)
  if (length(before$cards) || !is.null(before$report)) state$before_restart <- before
  decided = c(c1 = !is.null(state$measure), c2 = isTRUE(state$items_decided),
              c3 = !is.null(state$scored), c4 = length(state$domains) > 0)
  apply_fields(state)
  cl = state$ws_cleared %||% list()
  cl[names(decided)[decided]] = "you started over"
  state$ws_cleared <- if (length(cl)) cl
  null_slots(state, c("domain_reads", "report_summary", "report_not_answered", "report_evidence",
                      "report_summary_for", "report_briefs", "prose_reviewed", "names_draft", "open_domain", "open_card"))
})

SEG_BEFORE_LINE <- "From before you started over, and no longer current. A new result on this card replaces it."
SEG_BEFORE_FILE <- "report_before_start_over.html"

# What is on the page at a start over, as display text: one HTML string per Workspace card
#   that shows a result (its charts as PNG data URIs, its tables), and the report as the
#   report functions build it then, marked as earlier. state$seg_report_ok is whether the
#   groups' Approve held just before (kept by the Workspace; the approvals are already gone).
seg_before_restart <- function(state) isolate({
  time = format(Sys.time(), "%Y-%m-%d %H:%M")
  report = if (!is.null(state$scored)) tryCatch({
    dest = wise_path("output", SEG_BEFORE_FILE)
    fs::file_copy(build_report_html(state, state$report_summary, state$report_not_answered, seg_classification(state)),
                  dest, overwrite = TRUE)
    seg_mark_report(dest, paste0(
      "Earlier results, from before you started over (", time, "). They are no longer current: the analysis was ",
      "started over after this report was built. ",
      if (isTRUE(state$seg_report_ok)) "Every step in it had been approved when you started over."
      else "Not every step in it had been approved when you started over: read it as a draft."))
    dest
  }, error = function(e) NULL)
  list(time = time, cards = seg_snapshot_cards(state), report = report)
})

# A line at the top of a report file, under its title bar, in a box of its own.
seg_mark_report <- function(path, text) {
  h = paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  box = paste0("<div class=\"seg-before-report\" style=\"border:2px solid #b40404; padding:8px 12px; margin:0 0 1rem 0;\">",
               "<strong>", htmltools::htmlEscape(text), "</strong></div>")
  writeLines(sub("(<main[^>]*>)", paste0("\\1", box), h, perl = TRUE), path, useBytes = TRUE)
  invisible(path)
}

# The results each Workspace card shows, drawn as they are on the page: card 1's sizes and
#   facts, card 2's profiles and item ranks, card 3's named profiles and shares, card 4's
#   domains. A card with no result, or one that cannot be drawn, is left out.
seg_snapshot_cards <- function(state) isolate({
  img = function(g, h) tags$img(style = "max-width:100%;", src = plot_data_uri(screen_figure(g), 6.4, h, bg = APP_PLOT_BG))
  one = function(f) tryCatch(as.character(f()), error = function(e) NULL)
  labs = state$labels$Label %||% paste("Group", seq_along(state$model$fit$pi))
  purrr::compact(list(
    c1 = if (!is.null(state$search)) one(function() tagList(
      img(plot_sizes(state$search, APP_PLOT_ACCENT, APP_PLOT_BG), 3.4),
      if (!is.null(state$dimension)) tags$p("Used ", state$dimension, " segments."),
      ws_table(size_facts(state$search$stats, sum(state$item_frame$in_analysis))))),
    c2 = if (!is.null(state$measure$profile) && !is.null(state$model)) one(function() {
      ord = state$model$diag$discrimination$item
      tagList(img(plot_profiles_ci(dplyr::mutate(state$measure$profile, item = factor(item, levels = ord)),
                                   title = "Items in order of how far they separate the segments"), 4.4),
              tags$ul(class = "small", purrr::map(item_ranks(state$model$diag)$items, tags$li)),
              if (isTRUE(state$items_decided)) tags$p("Kept ", length(state$cfg$items), " items."))
    }),
    c3 = if (!is.null(state$scored)) one(function() tagList(
      img(plot_profiles_ci(state$measure$profile, labels = labs), 4.4),
      ws_table(dplyr::transmute(state$shares, Group = labs[segment], n, `Assigned share` = assigned,
                                `Model prevalence` = prevalence, Gap = gap)))),
    c4 = if (length(state$domains)) one(function() {
      dw = cfg_design_words(state)
      tagList(purrr::imap(state$domains, function(e, v) tags$div(class = "border-top pt-2",
        tags$h6(aux_heading(state, v)), tags$p(class = "small", tags$em("Hypothesis: "), e$hypothesis),
        img(plot_domain(e$dom, v, labs, e$levels, estimator_label = dw$estimator_label),
            plot_domain_height(e$dom, v, labs, e$levels)),
        tags$h6("Pairs found to differ"), tags$pre(class = "small", resolved_pairs(e, v, labs)))))
    })))
})

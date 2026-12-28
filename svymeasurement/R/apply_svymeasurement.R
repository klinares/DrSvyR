# apply_svymeasurement.R: what the applied fields do. Function definitions and
#   constants only.
#
# Every state slot the computing code reads is written in exactly one function
#   below, and each of those functions takes its input from field_value()
#   (directly, or through the slots an earlier one wrote from it). The search
#   is the one exception in kind: it is an action, run by the survey's Approve
#   (run_search()), from the applied configuration. apply_fields() runs the writers
#   in the order the screens ran; the setup and working-card modules call it from
#   one observer, and the contract test calls it through a field's prepare.
#
# A writer whose field is empty or withdrawn empties its slots, on every pass
#   (cheap). A writer whose field holds a value acts only when that value
#   changed since it last acted (state$applied remembers), because acting is
#   slow (a search, a replicate refit, a comparison).

# The fields after each decision: a decision that changes clears these, in
#   order. A new design, battery or file also empties the search, whose
#   intervals and merged categories rest on all three.
MEAS_AFTER <- list(
  search = c("model", "keep_items", "drop_reason", "names", "domain", "hypothesis", "recode"),
  model = c("keep_items", "drop_reason", "names", "domain", "hypothesis", "recode"))

# TRUE when what's value differs from the last one acted on, and remembers it.
apply_once <- function(state, what, v) {
  env = isolate(state$applied)
  if (exists(what, envir = env, inherits = FALSE) && identical(get(what, envir = env), v)) return(FALSE)
  assign(what, v, envir = env)
  TRUE
}

# Empties fields that followed from a decision that changed, each logged.
clear_fields <- function(state, ids, why)
  purrr::walk(ids, function(id) field_clear(state, APP_FIELDS, id, why))

# Sets slots to NULL, touching only those that are not already.
null_slots <- function(state, nms)
  purrr::walk(nms, function(nm) if (!is.null(isolate(state[[nm]]))) state[[nm]] <- NULL)

# ---- the one writer of each group of slots ----------------------------------------

# ws_cleared: why a working card was emptied, shown on the card. from is the
#   card index after which decided cards are noted (0: all of them).
note_cleared <- function(state, from, why) {
  decided = isolate(c(c1 = !is.null(state$model), c2 = isTRUE(state$items_decided),
                      c3 = !is.null(state$scored), c4 = length(state$domains) > 0))
  gone = names(decided)[seq_along(decided) > from & decided]
  if (!length(gone)) return(invisible())
  cl = isolate(state$ws_cleared) %||% list()
  cl[gone] = why
  state$ws_cleared <- cl
}

# work_dir: the per-session temporary folder (open_session_folder(), core.R).
ensure_work_dir <- function(state) {
  if (!is.null(isolate(state$work_dir))) return(invisible(isolate(state$work_dir)))
  res = wise_try(open_session_folder(), "Opening the work folder")
  if (wise_failed(res)) return(invisible(NULL))
  state$work_dir <- as.character(res)
  invisible(isolate(state$work_dir))
}

# format, data_file, upload_path, raw, codebook: from the data field.
apply_data <- function(state, v) {
  if (!apply_once(state, "data", v) || is.null(v)) return()
  if (is.null(ensure_work_dir(state))) return()
  raw = meas_raw(state)
  state$format <- survey_format(raw)
  state$data_file <- v
  state$upload_path <- meas_path(state, v)
  state$raw <- raw
  state$codebook <- meas_codebook(state)
}

# survey, context, question: the survey details as the prompts read them;
#   not known is left out.
apply_context <- function(state, ctx) {
  if (!apply_once(state, "context", ctx)) return()
  given = function(x) { x = format_value(x); if (x %in% c(MEAS_NOT_GIVEN, MEAS_NO_QUESTION)) "" else x }
  info = purrr::map(ctx[names(SURVEY_FIELDS)], given)
  state$survey <- info
  state$context <- survey_context_text(info)
  state$question <- given(ctx$question)
}

# design_map, design_kind, design_quota, design_dat, design_checks: from the
#   design field. A design proposed in place of a confirmed one is not used
#   until it is confirmed (field_value() is NULL meanwhile), so what followed
#   from the old one is cleared now.
apply_design <- function(state, v) {
  ch = apply_once(state, "design", v)
  if (is.null(v)) {
    if (!is.null(isolate(state$design_dat))) design_changed(state)
    null_slots(state, c("design_dat", "design_checks"))
    return()
  }
  if (!ch) return()
  p = design_parts(v)
  d = meas_design(state, v)
  # A different design is a different replicate set, and its kind and quota
  #   box are frozen in the configuration.
  if (!identical(list(p$map, p$kind, p$quota),
                 isolate(list(state$design_map, state$design_kind, state$design_quota))))
    design_changed(state)
  state$design_map <- p$map
  state$design_kind <- p$kind
  state$design_quota <- p$quota
  state$design_dat <- d$dd
  state$design_checks <- d$checks
}

# A design change empties the search and every field after it (their writers
#   then empty their slots), and the working cards say why.
design_changed <- function(state) {
  if (!is.null(isolate(state$search))) note_cleared(state, 0, "the design changed on its card")
  put_search(state)
  clear_fields(state, MEAS_AFTER$search, "the design changed")
}

# item_frame, item_summary, na_codes, scale: from the battery field.
apply_battery <- function(state, v) {
  ch = apply_once(state, "battery", v)
  if (is.null(v)) return(null_slots(state, c("item_frame", "item_summary", "scale")))
  if (!ch) return()
  b = meas_battery(state, v)
  state$item_frame <- b$frame
  state$item_summary <- b$summary
  state$scale <- b$scale
  # Carried forward: card 4 needs the same codes, so a "don't know" is
  #   missing in a demographic exactly as it is in an item.
  state$na_codes <- battery_parts(v)$na_codes
}

# cfg, cfg_paths, analysis: written once the design and the battery are both
#   applied, with the counts to explore from k_range. analysis is the rows the
#   model is fitted on and the replicate design (prepare_analysis(), R/model.R).
#   A new design, battery or file empties the search and every field after it;
#   a new range only updates the configuration, and the search it asks for is
#   run by the survey's Approve.
write_config <- function(state) {
  design = field_value(state, "design"); battery = field_value(state, "battery")
  data = field_value(state, "data"); kr = field_value(state, "k_range")
  ready = !is.null(design) && !is.null(battery) && !is.null(isolate(state$design_dat)) &&
    !is.null(isolate(state$item_frame))
  if (!ready) {
    if (!is.null(isolate(state$cfg))) clear_fields(state, MEAS_AFTER$search, "the configuration was withdrawn")
    put_search(state)
    null_slots(state, c("cfg", "cfg_paths", "analysis"))
    apply_once(state, "config", NULL); apply_once(state, "config_range", NULL)
    return()
  }
  new_setup = apply_once(state, "config", list(design, battery, data))
  new_range = apply_once(state, "config_range", kr)
  if (!new_setup && !new_range) return()
  k_range = if (is.null(kr)) NULL else k_range_parts(kr)$range
  if (!new_setup) {
    cf = isolate(state$cfg)
    if (is.null(cf)) return()   # the setup could not be written; the range changes nothing
    cf$k_range = explorable_range(k_range %||% MEAS_FIXED$k_range, length(cf$items))
    write_cfg(cf, wise_path("output", "cfg.R"))
    state$cfg <- cf
    return()
  }
  # What followed from the previous configuration is not this one's.
  put_search(state)
  clear_fields(state, MEAS_AFTER$search, "the configuration was written again")
  null_slots(state, c("cfg", "cfg_paths", "analysis"))
  stamp = format(Sys.time(), "%Y-%m-%d %H:%M")
  res = wise_try(isolate({
    assert_design_ok(state$design_checks)
    cf = build_cfg(state, k_range, state$scale)
    an = prepare_analysis(cf, state$design_dat, state$item_frame)
    p1 = write_cfg(cf, wise_path("output", "cfg.R"))
    log_decision("scope", "Analysis configured",
                 decision = paste0("Battery of ", length(cf$items), " items, treated as ",
                                   tolower(MEAS_SCALES[[cf$scale]]), ", fitted on ", sum(an$keep), " respondents."),
                 evidence = md_table(config_summary(state, cf)), stamp = stamp)
    if (NROW(an$merged))
      log_decision("scope", "Answers counted together", decision = paste(merged_words(an$merged), collapse = " "),
                   evidence = md_table(an$merged), stamp = stamp)
    log_decision("design", "Design confirmed",
                 decision = paste0(paste(names(state$design_map), "=", state$design_map, collapse = ", "),
                                   ". Variance: ", cfg_design_words(list(cfg = cf, design_dat = state$design_dat))$method,
                                   "."),
                 evidence = md_table(state$design_checks), stamp = stamp)
    list(cfg = cf, analysis = an, paths = p1)
  }), "Writing the configuration")
  if (wise_failed(res)) return()
  state$cfg <- res$cfg
  state$analysis <- res$analysis
  state$cfg_paths <- res$paths
}

# search, search_key: the one writer, called by run_search() and, with nothing,
#   wherever what the search rests on changes.
put_search <- function(state, res = NULL, key = NULL) {
  if (is.null(res)) return(null_slots(state, c("search", "search_key")))
  state$search <- res
  state$search_key <- key
}

# Whether the search was run on this configuration, design, battery and file.
search_current <- function(state) isolate(
  !is.null(state$search) && !is.null(state$cfg) && !is.null(state$analysis) &&
    identical(search_key_of(state$cfg, state$analysis), state$search_key))

# The structure search over the applied range. Every field from the structure on
#   is emptied. A search already run this session on the same settings is read
#   back from the session's folder.
run_search <- function(state) {
  cfg = isolate(state$cfg); an = isolate(state$analysis)
  if (is.null(cfg) || is.null(an) || is.null(field_value(state, "k_range"))) return(invisible(FALSE))
  key = search_key_of(cfg, an)
  res = isolate(wise_try(with_bar("Exploring the structure", function(tick)
    cached("search", key, function() run_structure_search(cfg, an, tick))), "The search"))
  if (wise_failed(res)) return(invisible(FALSE))
  note_cleared(state, 0, "a new search was run")
  clear_fields(state, MEAS_AFTER$search, "a new search was run")
  put_search(state, res, key)
  log_decision("structure", "Structure search",
               decision = paste(search_sentences(res), collapse = " "), evidence = md_table(solution_rows(res)))
  # The writers of what was just cleared empty their slots now, not at the page's next pass.
  apply_fields(state)
  invisible(TRUE)
}

# spec, model, model_key, measure, model_check, specs_tried: from the model
#   field. The structure is fitted and refitted in every replicate. A fit that
#   stops empties the field and says why; an impossible solution is kept and
#   shown, with no intervals, and cannot be accepted (check_keep()).
#   specs_tried has one row per structure fitted, and starts again with a new file.
apply_model <- function(state, v) {
  if (apply_once(state, "tried_data", field_value(state, "data"))) null_slots(state, "specs_tried")
  ch = apply_once(state, "model", v)
  if (is.null(v)) {
    clear_summary(state)
    return(null_slots(state, c("spec", "model", "model_key", "measure", "model_check", "names_draft")))
  }
  if (!ch) return()
  spec = spec_parts(v)$spec
  cfg = isolate(state$cfg); an = isolate(state$analysis)
  if (is.null(an)) return(invisible(apply_once(state, "model", NULL)))
  key = model_key_of(cfg, an, spec)
  res = isolate(wise_try(with_bar("Fitting the structure", function(tick)
    cached("model", key, function() fit_structure(an, spec, tick))), "Fitting this structure"))
  if (wise_failed(res)) {
    apply_once(state, "model", NULL)
    null_slots(state, c("spec", "model", "model_key", "measure", "model_check"))
    field_clear(state, APP_FIELDS, "model", "The tool could not fit this structure")
    return()
  }
  note_cleared(state, 1, "the structure changed on card 1")
  clear_fields(state, MEAS_AFTER$model, "the structure changed on card 1")
  # Another structure may have the same factor names: the summary is not of its results.
  clear_summary(state)
  # Names drafted for the old factors are not these factors'.
  null_slots(state, "names_draft")
  state$spec <- spec
  state$model <- res$model
  state$model_key <- key
  state$measure <- res$measure
  state$model_check <- res$check
  tried = isolate(state$specs_tried)
  row = mutate(tried_row(spec, res$check), key = key)
  if (!key %in% tried$key) state$specs_tried <- bind_rows(tried, row)
  log_decision("structure", paste0("Structure fitted: ", CFA_TYPES[[spec$type]]),
    decision = paste(c(spec_words(spec), model_cautions(res$model, res$measure, res$check)), collapse = " "),
    evidence = md_table(sibling_rows(res$check)))
}

# items_decided, model_accepted, item_drops: from keep_items. Every item kept
#   accepts the model; fewer takes them out of the battery (its field is set and
#   confirmed for the analyst, who confirmed this), which empties the search and
#   what follows. item_drops is emptied when the file changes.
apply_keep <- function(state, v) {
  if (apply_once(state, "keep_data", field_value(state, "data"))) null_slots(state, "item_drops")
  ch = apply_once(state, "keep", v)
  if (is.null(v)) return(null_slots(state, c("items_decided", "model_accepted")))
  if (!ch) return()
  cfg = isolate(state$cfg)
  kept = as.character(unlist(v))
  drop = setdiff(cfg$items, kept)
  ranked = isolate(select(item_rows(state$model, state$measure), rank, item, explained_shown, pairs_left_over))
  if (!length(drop)) {
    state$items_decided <- TRUE
    state$model_accepted <- TRUE
    log_decision("structure", "Model accepted",
      decision = paste0(isolate(spec_words(state$spec)), " Accepted after ", isolate(iteration_count(state)),
                        if (isolate(iteration_count(state)) == 1L) " round" else " rounds", " of item removal and ",
                        n_verb(NROW(isolate(state$specs_tried)), "structure", "structures"), " fitted."),
      evidence = md_table(ranked))
    return()
  }
  why = format_value(field_value(state, "drop_reason"))
  log_decision("iterations", paste0("Round ", isolate(iteration_count(state)) + 1, ": removed ", paste(drop, collapse = ", ")),
               decision = why, evidence = md_table(ranked))
  state$item_drops <- bind_rows(isolate(state$item_drops), tibble(
    items = paste(drop, collapse = ", "), reason = why, structure_before = isolate(spec_words(state$spec))))
  nb = as.list(field_value(state, "battery"))
  nb$items = setdiff(battery_parts(nb)$items, drop)
  # The scale the analyst approved stays, whatever the remaining items would recommend.
  nb$scale = cfg$scale
  note_cleared(state, 0, "the items changed on card 2")
  cl = isolate(state$ws_cleared) %||% list()
  cl$c1 = "the items changed on card 2"
  state$ws_cleared <- cl
  put_search(state)
  apply_once(state, "keep", NULL)
  clear_fields(state, MEAS_AFTER$search, "the items changed on card 2")
  why = "the items kept changed on card 2"
  p = c(field_set(state, APP_FIELDS, "battery", nb, by = "R", why = why),
        field_confirm(state, APP_FIELDS, "battery", by = "R", why = why))
  if (length(p)) tell_page(paste(p, collapse = " "))
  # The battery's writers have already run in this pass.
  apply_battery(state, field_value(state, "battery"))
  write_config(state)
  null_slots(state, c("spec", "model", "model_key", "measure", "model_check"))
  apply_once(state, "model", NULL)
}

# labels, labels_source, labels_edited, scored, coverage: from the names field.
#   Names change nothing computed, so a renaming keeps the scores and the
#   comparisons; scoring runs the first time. Emptied names empty all of these
#   and the comparisons.
apply_names <- function(state, v) {
  ch = apply_once(state, "names", v)
  if (is.null(v)) {
    null_slots(state, c("labels", "labels_source", "labels_edited", "scored", "coverage"))
    if (!is.null(isolate(state$domains))) put_domains(state, NULL)
    return()
  }
  if (!ch) return()
  edited = names_table(v)
  edited = edited[match(isolate(spec_factors(state$spec)), edited$factor), ]
  draft = isolate(state$names_draft)
  src = if (is.null(draft)) "analyst" else draft$source %||% "drafted"
  was = draft$labels[match(edited$factor, draft$labels$factor), ]
  changed = src == "analyst" || !identical(edited$Label, was$Label) ||
    !identical(edited$Description, was$Description) || !identical(edited$High_end, was$High_end)
  # A summary uses the names, and says so in its own words.
  if (!identical(isolate(state$labels), edited)) clear_summary(state)
  state$labels <- edited
  state$labels_source <- src
  state$labels_edited <- changed
  write_labels(edited, isolate(state$model_key), edited = changed, source = src)
  log_decision("labels", "Names settled",
    decision = if (src == "analyst") "The analyst wrote the names; none were drafted."
      else if (changed) "The analyst edited the drafted names."
      else "The analyst accepted every drafted name unchanged.",
    evidence = md_table(edited))
  if (!is.null(isolate(state$scored))) return()
  res = isolate(wise_try(with_bar("Scoring", function(tick) score_model(state$model, state$analysis)),
                         "Scoring respondents"))
  if (wise_failed(res)) return()
  state$scored <- res$scored
  state$coverage <- res$coverage
  log_decision("labels", "Respondents scored",
    decision = paste0(res$coverage$n[2], " of ", res$coverage$n[1], " respondents are in the analysis and scored."),
    evidence = md_table(res$coverage))
}

# domain_draft: from the domain and hypothesis fields, the variable's values as card 4
#   shows them. domains_examined, which apply_recode() raises, counts every comparison
#   computed, removed ones included, and starts again here with a new file.
apply_domain_draft <- function(state, domain, hyp) {
  if (apply_once(state, "draft_data", field_value(state, "data"))) state$domains_examined <- 0L
  ch = apply_once(state, "draft", list(domain, hyp))
  if (is.null(domain) || is.null(hyp)) return(null_slots(state, "domain_draft"))
  if (!ch) return()
  x = isolate(state$raw[[domain]])
  vt = value_table(x, meas_weights(state), meas_na(state))
  state$domain_draft <- list(variable = domain, label = attr(x, "label", exact = TRUE) %||% domain,
                             hypothesis = format_value(hyp), values = vt, cut = sum(!vt$nonresponse) > 30)
  log_decision("recodes", paste0("Hypothesis for ", domain), decision = format_value(hyp))
}

# Card 4's Cancel: the variable being added goes, before anything was computed for it, so it
#   is not counted as a comparison made. The log keeps that it was started.
cancel_domain <- function(state) {
  v = isolate(field_value(state, "domain"))
  if (is.null(v)) return(invisible(FALSE))
  clear_fields(state, c("recode", "hypothesis", "domain"), "cancelled on card 4")
  apply_domain_draft(state, NULL, NULL)
  log_decision("recodes", paste0("Comparison cancelled: ", v), decision = "Cancelled by the analyst before anything was computed.")
  invisible(TRUE)
}

meas_na <- function(state) as.numeric(isolate(state$na_codes) %||% numeric(0))
meas_weights <- function(state) isolate(state$design_dat[[state$cfg$weight]])

# domains: the one writer. Called by apply_recode() to add a domain, by card
#   4's Remove, and with NULL when the names are emptied.
#   A reading written for a comparison goes when the comparison does, or when the same
#   variable is compared again with other groups. The summary is of every comparison, so
#   any change empties it.
put_domains <- function(state, doms) {
  was = isolate(state$domains)
  state$domains <- if (length(doms)) doms
  same = keep(names(doms), function(v) identical(was[[v]], doms[[v]]))
  if (length(same) == length(was) && length(same) == length(doms)) return(invisible())
  clear_summary(state)
  reads = isolate(state$domain_reads)
  if (length(reads)) state$domain_reads <- compact(reads[intersect(names(reads), same)])
  rev = isolate(state$prose_reviewed)
  stay = keep(names(rev), function(k) sub("[|].*$", "", k) %in% same)
  if (length(stay) < length(rev)) state$prose_reviewed <- rev[stay]
}

# The report's drafted summary, with its evidence and its reviewed marks. The page writes
#   them (R/ui_workspace.R); this only empties them, when what they describe has changed.
clear_summary <- function(state) {
  null_slots(state, c("report_summary", "report_not_answered", "report_briefs", "report_evidence", "report_summary_for"))
  rev = isolate(state$prose_reviewed)
  own = SUMMARY_FIELDS
  if (any(own %in% names(rev))) state$prose_reviewed <- rev[setdiff(names(rev), own)]
}

# A confirmed recode is the comparison's map: its estimates are added to the list
#   (put_domains()) and the three domain fields are emptied for the next one.
apply_recode <- function(state, v) {
  ch = apply_once(state, "recode", v)
  if (is.null(v) || !ch) return()
  d = isolate(state$domain_draft)
  if (is.null(d)) return()
  r = recode_parts(v, d)
  by = field_slot(state, "recode")$by
  vname = d$variable
  label = if (nzchar(r$label)) r$label else d$label
  recode = rlang::set_names(list(list(source = vname, kind = "map", map = r$map, label = label)), vname)
  res = isolate(wise_try(with_bar("Comparing the groups", function(tick) {
    x = build_demo_frame(state$raw, recode, meas_na(state))[[vname]]
    out = estimate_comparison(state$model, state$analysis, state$scored, x, vname, tick)
    c(out, list(label = label, hypothesis = d$hypothesis, levels = levels(droplevels(x)), cut = d$cut,
                map = r$map, proposed_by = if (identical(by, "chat")) "model, approved by the analyst" else "analyst",
                excluded = filter(d$values, value %in% names(r$map)[is.na(r$map)]) |> select(value, n, weighted),
                audit = recode_audit(state$raw, tibble(!!vname := x), recode)))
  }), "Comparing these groups"))
  if (wise_failed(res)) {
    apply_once(state, "recode", NULL)
    field_clear(state, APP_FIELDS, "recode", "The tool could not make this comparison")
    return()
  }
  state$domains_examined <- (isolate(state$domains_examined) %||% 0L) + 1L
  doms = isolate(state$domains) %||% list()
  doms[[vname]] = res
  put_domains(state, doms)
  log_decision("recodes", paste0("Comparison added: ", label, " (", vname, ")"),
               decision = paste0("Hypothesis: ", d$hypothesis, " Recode proposed by the ",
                                 res$proposed_by, ".",
                                 if (nrow(res$excluded)) paste0(" Excluded from this comparison: ",
                                   paste0(res$excluded$value, " (", res$excluded$n, ")", collapse = ", "), ".")),
               evidence = md_table(res$audit))
  apply_once(state, "recode", NULL)
  clear_fields(state, c("recode", "hypothesis", "domain"), paste("added to the list:", vname))
  # Its writer has already run in this pass: the finished draft goes now.
  apply_domain_draft(state, NULL, NULL)
}

# Every writer, in order, each reading its field when it runs (an earlier
#   one may have emptied it).
apply_fields <- function(state) isolate({
  apply_data(state, field_value(state, "data"))
  apply_context(state, rlang::set_names(purrr::map(MEAS_CONTEXT, function(id) field_value(state, id)), MEAS_CONTEXT))
  apply_design(state, field_value(state, "design"))
  apply_battery(state, field_value(state, "battery"))
  write_config(state)
  apply_model(state, field_value(state, "model"))
  apply_keep(state, field_value(state, "keep_items"))
  apply_names(state, field_value(state, "names"))
  apply_domain_draft(state, field_value(state, "domain"), field_value(state, "hypothesis"))
  apply_recode(state, field_value(state, "recode"))
})

# What the observer that calls apply_fields() depends on: every field's value.
fields_now <- function(state) purrr::map(APP_FIELDS, function(f) field_value(state, f$id))

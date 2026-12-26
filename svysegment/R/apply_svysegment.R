# apply_svysegment.R: what the applied fields do. Function definitions and
#   constants only.
#
# Every state slot the computing code reads is written in exactly one function
#   below, and each of those functions takes its input from field_value()
#   (directly, or through the slots an earlier one wrote from it). The search
#   is the one exception in kind: it is an action, run by the Fit button
#   (run_search()), from the applied k_range. apply_fields() runs the writers
#   in the order the screens ran; the setup and Workspace modules call it from
#   one observer, and the contract test calls it through a field's prepare.
#
# A writer whose field is empty or withdrawn empties its slots, on every pass
#   (cheap). A writer whose field holds a value acts only when that value
#   changed since it last acted (state$applied remembers), because acting is
#   slow (a design, a replicate refit, scoring, a domain's estimates).

# The fields after each decision: a decision that changes clears these, in
#   order, as the Workspace's clear_from() did. The search itself is kept.
SEG_AFTER <- list(
  config = c("k", "keep_items", "drop_reason", "names", "domain", "hypothesis", "recode"),
  search = c("k", "keep_items", "drop_reason", "names", "domain", "hypothesis", "recode"),
  k = c("keep_items", "drop_reason", "names", "domain", "hypothesis", "recode"))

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

# ws_cleared: why a Workspace card was emptied, shown on the card. from is the
#   card index after which decided cards are noted (0: all of them).
note_cleared <- function(state, from, why) {
  decided = isolate(c(c1 = !is.null(state$measure), c2 = isTRUE(state$items_decided),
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
  raw = seg_raw(state)
  state$format <- survey_format(raw)
  state$data_file <- v
  state$upload_path <- seg_path(state, v)
  state$raw <- raw
  state$codebook <- seg_codebook(state)
}

# survey, context, question: the survey details as the prompts read them;
#   not known is left out.
apply_context <- function(state, ctx) {
  if (!apply_once(state, "context", ctx)) return()
  given = function(x) { x = format_value(x); if (x %in% c(SEG_NOT_GIVEN, SEG_NO_QUESTION)) "" else x }
  info = purrr::map(ctx[names(SURVEY_FIELDS)], given)
  state$survey <- info
  state$context <- survey_context_text(info)
  state$question <- given(ctx$question)
}

# design_map, design_kind, design_quota, design_dat, design_checks: from the
#   design field. A design proposed in place of a confirmed one is not used
#   until it is confirmed (field_value() is NULL meanwhile), so what followed
#   from the old one is cleared now: when today's Check design cleared it.
#   The search is kept.
apply_design <- function(state, v) {
  ch = apply_once(state, "design", v)
  if (is.null(v)) {
    if (!is.null(isolate(state$design_dat))) design_changed(state)
    null_slots(state, c("design_dat", "design_checks"))
    return()
  }
  if (!ch) return()
  p = design_parts(v)
  d = seg_design(state, v)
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

# Today's clearing on a design change: the Workspace cards say why, and every
#   field from the count on is emptied (their writers then empty their slots).
design_changed <- function(state) {
  if (!is.null(isolate(state$measure))) note_cleared(state, 0, "the design changed on its card")
  clear_fields(state, SEG_AFTER$config, "the design changed")
}

# item_frame, item_summary, na_codes: from the battery field.
apply_battery <- function(state, v) {
  ch = apply_once(state, "battery", v)
  if (is.null(v)) return(null_slots(state, c("item_frame", "item_summary")))
  if (!ch) return()
  b = seg_battery(state, v)
  state$item_frame <- b$frame
  state$item_summary <- b$summary
  # Carried forward: card 4 needs the same codes, so a "don't know" is
  #   missing in a demographic exactly as it is in an item.
  state$na_codes <- battery_parts(v)$na_codes
}

# cfg, cfg_paths: written once the design and the battery are both applied,
#   as the Review screen's Approve wrote them, with the counts to fit from
#   k_range. A new design, battery or file clears every field from the count
#   on; a new range only updates the configuration (the Fit that set it clears
#   the rest).
write_config <- function(state) {
  design = field_value(state, "design"); battery = field_value(state, "battery")
  data = field_value(state, "data"); kr = field_value(state, "k_range")
  ready = !is.null(design) && !is.null(battery) && !is.null(isolate(state$design_dat)) &&
    !is.null(isolate(state$item_frame))
  if (!ready) {
    if (!is.null(isolate(state$cfg))) clear_fields(state, SEG_AFTER$config, "the configuration was withdrawn")
    null_slots(state, c("cfg", "cfg_paths"))
    apply_once(state, "config", NULL); apply_once(state, "config_range", NULL)
    return()
  }
  new_setup = apply_once(state, "config", list(design, battery, data))
  new_range = apply_once(state, "config_range", kr)
  if (!new_setup && !new_range) return()
  K_range = if (is.null(kr)) NULL else k_range_parts(kr)$range
  if (!new_setup) {
    cf = isolate(state$cfg)
    cf$K_range = K_range %||% WISE_FIXED$K_range
    write_cfg(cf, wise_path("output", "cfg.R"))
    state$cfg <- cf
    return()
  }
  cf = isolate(build_cfg(state, K_range))
  stamp = format(Sys.time(), "%Y-%m-%d %H:%M")
  if (wise_failed(wise_try(assert_design_ok(isolate(state$design_checks)), "Writing the configuration"))) return()
  paths = wise_try(isolate({
    p1 = write_cfg(cf, wise_path("output", "cfg.R"))
    log_decision("scope", "Analysis configured",
                 decision = paste0("Battery of ", length(cf$items), " items, fitted on ",
                                   sum(state$item_frame$in_analysis), " respondents."),
                 evidence = md_table(config_summary(state, cf)), stamp = stamp)
    log_decision("design", "Design confirmed",
                 decision = paste0(paste(names(state$design_map), "=", state$design_map, collapse = ", "),
                                   ". Variance: ", cfg_design_words(list(cfg = cf, design_dat = state$design_dat))$method,
                                   "."),
                 evidence = md_table(state$design_checks), stamp = stamp)
    p1
  }), "Writing the configuration")
  if (wise_failed(paths)) return()
  # A model fitted under the previous configuration is not this one's.
  clear_fields(state, SEG_AFTER$config, "the configuration was written again")
  state$cfg <- cf
  state$cfg_paths <- paths
}

# search, search_key: the one writer, called by run_search() and, with NULL,
#   by a refit on card 2.
put_search <- function(state, res = NULL, key = NULL) {
  state$search <- res
  state$search_key <- key
}

# The analysis rows: the design frame beside the items, item-complete rows.
analysis_dat <- function(state) isolate(
  dplyr::bind_cols(state$design_dat, state$item_frame$item_dat)[state$item_frame$in_analysis, ])

# Whether the search was run on this configuration, battery and file.
search_current <- function(state) isolate(
  !is.null(state$search) && !is.null(state$cfg) &&
    identical(model_key(state$cfg, state$cfg$items, 0L, analysis_dat(state)), state$search_key))

# The Fit button: the search over the applied range. Every field from the count
#   on is emptied, as a new search emptied card 1 and the cards after it.
run_search <- function(state, tick = NULL) {
  cfg = isolate(state$cfg)
  if (is.null(cfg) || is.null(field_value(state, "k_range"))) return(invisible(FALSE))
  dat = analysis_dat(state)
  res = wise_try(search_sizes(cfg, dat, tick), "The search")
  if (wise_failed(res)) return(invisible(FALSE))
  note_cleared(state, 0, "a new search was run on card 1")
  clear_fields(state, SEG_AFTER$search, "a new search was run on card 1")
  put_search(state, res, model_key(cfg, cfg$items, 0L, dat))
  invisible(TRUE)
}

# dimension, model, model_key, model_dat, measure: from the k field. Card 1's
#   Use: the fit at K from the search, its diagnostics and the replicate
#   intervals (use_count()).
apply_k <- function(state, v) {
  ch = apply_once(state, "k", v)
  if (is.null(v)) return(null_slots(state, c("dimension", "model", "model_key", "model_dat", "measure")))
  if (!ch) return()
  K = as.integer(v)
  res = isolate(wise_try(withProgress(message = "Refitting in every replicate", value = 0.3,
    use_count(state$cfg, state$design_dat, state$item_frame, state$search, state$search_key, K)),
    "Using this count"))
  if (wise_failed(res)) {
    apply_once(state, "k", NULL)
    field_clear(state, APP_FIELDS, "k", "The tool could not use this count")
    return()
  }
  note_cleared(state, 1, "the count changed on card 1")
  clear_fields(state, SEG_AFTER$k, "the count changed on card 1")
  state$dimension <- K
  state$model <- res$model
  state$model_key <- res$key
  state$model_dat <- res$dat
  state$measure <- res$measure
  log_decision("dimension", paste0("Number of groups: ", K),
    decision = paste0("The analyst chose ", K, " groups, before any ",
                      "interpretation of the evidence was offered."),
    evidence = md_table(isolate(state$search$stats)))
}

# items_decided, model_accepted, item_drops: from keep_items. Every item kept is
#   card 2's Keep; fewer is its Refit: the battery loses those items (its field
#   is set and confirmed for the analyst, who confirmed this), the search is
#   emptied and the analyst goes back to card 1. item_drops is emptied when the
#   file changes.
apply_keep <- function(state, v) {
  if (apply_once(state, "keep_data", field_value(state, "data"))) null_slots(state, "item_drops")
  ch = apply_once(state, "keep", v)
  if (is.null(v)) return(null_slots(state, c("items_decided", "model_accepted")))
  if (!ch) return()
  cfg = isolate(state$cfg)
  kept = as.character(unlist(v))
  drop = setdiff(cfg$items, kept)
  if (!length(drop)) {
    state$items_decided <- TRUE
    state$model_accepted <- TRUE
    log_decision("dimension", "Model accepted",
      decision = paste0(isolate(state$dimension), " groups accepted after ", iteration_count(),
                        " round(s) of item removal."),
      evidence = md_table(isolate(state$model$diag$discrimination)))
    return()
  }
  why = format_value(field_value(state, "drop_reason"))
  log_decision("iterations", paste0("Round ", iteration_count() + 1, ": removed ", paste(drop, collapse = ", ")),
               decision = why, evidence = md_table(isolate(state$model$diag$discrimination)))
  state$item_drops <- dplyr::bind_rows(isolate(state$item_drops), tibble::tibble(
    items = paste(drop, collapse = ", "), reason = why, count_before = isolate(state$dimension)))
  b = battery_parts(field_value(state, "battery"))
  nb = list(items = setdiff(b$items, drop), na_codes = b$na_codes, complete = if (b$complete) "yes" else "no")
  note_cleared(state, 0, "the items changed on card 2")
  cl = isolate(state$ws_cleared) %||% list()
  cl$c1 = "the items changed on card 2"
  state$ws_cleared <- cl
  put_search(state)
  apply_once(state, "keep", NULL)
  clear_fields(state, c("keep_items", SEG_AFTER$search), "the items changed on card 2")
  why = "the items kept changed on card 2"
  p = c(field_set(state, APP_FIELDS, "battery", nb, by = "R", why = why),
        field_confirm(state, APP_FIELDS, "battery", by = "R", why = why))
  if (length(p)) shiny::showNotification(paste(p, collapse = " "), type = "error", duration = NULL)
}

# labels, labels_source, labels_edited, scored, score_design, coverage,
#   quality, shares: from the names field. Names change nothing computed, so
#   a renaming keeps the scores (and the domains); scoring runs the first
#   time. Emptied names empty all of these and the domains.
apply_names <- function(state, v) {
  ch = apply_once(state, "names", v)
  if (is.null(v)) {
    null_slots(state, c("labels", "labels_source", "labels_edited", "scored", "score_design", "coverage",
                        "quality", "shares"))
    if (!is.null(isolate(state$domains))) put_domains(state, NULL)
    return()
  }
  if (!ch) return()
  edited = names_table(v)
  draft = isolate(state$names_draft)
  src = if (is.null(draft)) "analyst" else draft$source %||% "drafted"
  changed = src == "analyst" || !identical(edited$Label, draft$labels$Label) ||
    !identical(edited$Description, draft$labels$Description)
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
  res = isolate(wise_try(withProgress(message = "Scoring", value = 0.5, score_all(state)), "Scoring respondents"))
  if (wise_failed(res)) return()
  state$scored <- res$scored
  state$score_design <- res$design
  state$coverage <- res$coverage
  state$quality <- res$quality
  state$shares <- res$shares
  log_decision("labels", "Respondents scored",
    decision = paste0(res$coverage$n[3], " of ", res$coverage$n[1],
                      " respondents scored; the measurement model was fitted on ",
                      res$coverage$n[2], "."),
    evidence = md_table(res$coverage))
}

# domain_draft, domains_examined: from the domain and hypothesis fields, the
#   variable's values as card 4 shows them. domains_examined counts every
#   domain started, removed ones included, and starts again with a new file.
apply_domain_draft <- function(state, domain, hyp) {
  if (apply_once(state, "draft_data", field_value(state, "data"))) state$domains_examined <- 0L
  ch = apply_once(state, "draft", list(domain, hyp))
  if (is.null(domain) || is.null(hyp)) return(null_slots(state, "domain_draft"))
  if (!ch) return()
  x = isolate(state$raw[[domain]])
  vt = value_table(x, seg_weights(state), seg_na(state))
  state$domains_examined <- (isolate(state$domains_examined) %||% 0L) + 1L
  state$domain_draft <- list(variable = domain, label = attr(x, "label", exact = TRUE) %||% domain,
                             hypothesis = format_value(hyp), values = vt, cut = sum(!vt$nonresponse) > 30)
  log_decision("recodes", paste0("Hypothesis for ", domain), decision = format_value(hyp))
}

seg_na <- function(state) as.numeric(isolate(state$na_codes) %||% numeric(0))
seg_weights <- function(state) isolate(state$design_dat[[state$cfg$weight]])

# domains: the one writer. Called by apply_recode() to add a domain, by card
#   4's Remove, and with NULL when the names are emptied.
put_domains <- function(state, doms) state$domains <- doms

# A confirmed recode is the domain's map: its estimates are added to the list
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
  spec = rlang::set_names(list(list(source = vname, kind = "map", map = r$map, label = label)), vname)
  res = isolate(wise_try(withProgress(message = "Estimating", value = 0, {
    x = build_demo_frame(state$raw, spec, seg_na(state))[[vname]]
    out = estimate_domain(state$scored, state$score_design, x, vname, state$dimension,
                          state$cfg$weight, function(what) incProgress(1 / 4, detail = what))
    c(out, list(label = label, hypothesis = d$hypothesis, levels = levels(x), cut = d$cut,
                map = r$map, proposed_by = if (identical(by, "chat")) "model, approved by the analyst" else "analyst",
                excluded = dplyr::filter(d$values, value %in% names(r$map)[is.na(r$map)]) |>
                  dplyr::select(value, n, weighted),
                audit = recode_audit(state$raw, tibble::tibble(!!vname := x), spec)))
  }), "Estimating this domain"))
  if (wise_failed(res)) return()
  doms = isolate(state$domains) %||% list()
  doms[[vname]] = res
  put_domains(state, doms)
  log_decision("recodes", paste0("Domain added: ", label, " (", vname, ")"),
               decision = paste0("Hypothesis: ", d$hypothesis, " Recode proposed by the ",
                                 res$proposed_by, ".",
                                 if (nrow(res$excluded)) paste0(" Excluded from this comparison: ",
                                   paste0(res$excluded$value, " (", res$excluded$n, ")", collapse = ", "), ".")),
               evidence = md_table(res$audit))
  apply_once(state, "recode", NULL)
  clear_fields(state, c("recode", "hypothesis", "domain"), paste("added to the list:", vname))
}

# Every writer, in order, each reading its field when it runs (an earlier
#   one may have emptied it).
apply_fields <- function(state) isolate({
  apply_data(state, field_value(state, "data"))
  apply_context(state, rlang::set_names(purrr::map(SEG_CONTEXT, function(id) field_value(state, id)), SEG_CONTEXT))
  apply_design(state, field_value(state, "design"))
  apply_battery(state, field_value(state, "battery"))
  write_config(state)
  apply_k(state, field_value(state, "k"))
  apply_keep(state, field_value(state, "keep_items"))
  apply_names(state, field_value(state, "names"))
  apply_domain_draft(state, field_value(state, "domain"), field_value(state, "hypothesis"))
  apply_recode(state, field_value(state, "recode"))
})

# What the observer that calls apply_fields() depends on: every field's value.
fields_now <- function(state) purrr::map(APP_FIELDS, function(f) field_value(state, f$id))

# ui_workspace.R for DrSvyR
# The four working cards on the Segments tab -- how many segments, items,
#   names, compare groups -- below the status strip, each waiting until the one
#   before it is decided. Each decision is a field (R/fields_svysegment.R);
#   what an applied one does is in R/apply_svysegment.R. The chat is the
#   shared one; card_facts() and chat_decisions() are what it is told here.
#   Since phase T8 the chat fills the fields and R shows them
#   for the analyst's Approve; a card's own inputs are drawn only on the hand
#   route (seg_hand_open()), and its results always.

# ---- the steps, as plain functions ------------------------------------------
# The cards call these and tests/smoke.R calls the same ones, so what the test
#   reproduces is what the page runs.

# One return is permitted from card 2 to card 1. A model narrating diagnostics
#   is an engine for plausible reasons to drop things, and an unbounded loop
#   ends with a battery selected to fit rather than one that measures. Every
#   round is logged and the count appears in the report.
MAX_REFITS <- 1L

# Rough seconds for a search: the default range, 2 to 10, takes about two
#   minutes on the demo (1,516 respondents, six items), and each count costs
#   roughly in proportion to itself.
fit_seconds <- function(K_range, n, n_items)
  120 * sum(K_range) / sum(2:10) * (n / 1516) * (n_items / 6)

# One row per count fitted, facts only: rank on BIC (1 = lowest), the smallest
#   segment as a share and as roughly how many interviews, and convergence.
size_facts <- function(stats, n) {
  dplyr::transmute(stats,
    Segments = K,
    `Rank on BIC` = paste(rank(BIC, ties.method = "min"), "of", dplyr::n()),
    `Smallest segment` = sprintf("%.0f%% (about %s interviews)", 100 * smallest_group,
                                 format(round(smallest_group * n), big.mark = ",")),
    Converged = dplyr::if_else(converged, "yes", "no"))
}

# Segment sizes at each count, as point estimates: one dot per segment.
plot_sizes <- function(search, accent = wise_accent(), ring = "white") {
  d = purrr::imap(search$fits, function(f, k)
    tibble::tibble(K = factor(as.integer(k)), share = f$pi)) |>
    purrr::list_rbind()
  ggplot2::ggplot(d, ggplot2::aes(K, share)) +
    ggplot2::geom_point(size = 3.4, shape = 21, fill = accent, colour = ring, stroke = 0.9, alpha = 0.9) +
    ggplot2::scale_y_continuous(limits = c(0, NA),
                                labels = function(x) paste0(round(100 * x), "%")) +
    ggplot2::labs(x = "Number of segments", y = "Share of the population",
                  caption = fig_caption("One dot per segment. Point estimates;",
                                        "intervals come with the count you use.")) +
    wise_theme()
}

# Card 1's Use: the fit at K from the search (never refitted), refused if the
#   search no longer matches the battery and file, then its diagnostics and
#   the replicate intervals. The design is built on the whole frame and
#   restricted with an index, never rebuilt on the item-complete rows, so the
#   degrees of freedom are the sample's (SURV701: subset the design, not the
#   data).
use_count <- function(cfg, design_dat, item_frame, search, search_key, K) {
  full = dplyr::bind_cols(design_dat, item_frame$item_dat)
  dat = full[item_frame$in_analysis, ]
  if (!identical(model_key(cfg, cfg$items, 0L, dat), search_key))
    stop("The battery or the file has changed since the search ran, so the ",
         "facts this count was chosen from no longer describe this analysis. ",
         "Fit again.", call. = FALSE)
  fit = search$fits[[as.character(K)]]
  if (is.null(fit))
    stop("The search holds no fit at ", K, " segments. Fit again.", call. = FALSE)
  key = model_key(cfg, cfg$items, K, dat)
  des = build_rep_design(full, cfg)
  list(model = list(fit = fit,
                    diag = cached("diag", key, function() diagnose_model(fit, cfg, dat))),
       key = key, dat = dat,
       measure = measurement_se(cfg, dat, fit, des$rep_des, item_frame$in_analysis))
}

# Card 3's accept: every respondent who answered enough is placed. The design
#   is built on the WHOLE scored frame and carried with an index saying which
#   rows the estimates run over, for the same reason as above.
score_all <- function(state) {
  sc = score_respondents(state)
  reached = !is.na(sc$segment)
  des = build_rep_design(sc, state$cfg)
  des$keep = reached
  list(scored = sc, design = des, coverage = score_coverage(sc),
       quality = assignment_quality(sc),
       shares = group_shares(sc[reached, ], state$labels,
                             subset(des$rep_des, !is.na(segment)),
                             state$model$fit$pi))
}

# Card 2's findings: ranks and pairs, no thresholds and no verdicts.
item_ranks <- function(diag, top = 3L) {
  d = diag$discrimination
  list(items = paste0(d$item, " ranks ", seq_len(nrow(d)), " of ", nrow(d)),
       pairs = utils::head(paste(diag$bvr$item_a, "and", diag$bvr$item_b), top))
}

# Every paragraph a model drafted for the report, with the evidence it was
#   drafted from: the summary, what it does not answer, the briefs on the first
#   page, and each domain's reading.
prose_items <- function(state) {
  item = function(key, heading, text, evidence)
    if (nzchar(text %||% "")) list(list(key = key, heading = heading, text = text,
                                        evidence = evidence))
  doms = purrr::imap(state$domain_reads %||% list(), function(r, v) c(
    item(paste0(v, "|finding"), aux_heading(state, v), r$finding, r$evidence),
    item(paste0(v, "|caution"), paste0(aux_heading(state, v), ": what the design changed"),
         r$caution, r$evidence)))
  briefs = purrr::imap(REPORT_BRIEFS, function(title, k)
    item(paste0("brief_", k), paste("Brief on the first page:", title), state$report_briefs[[k]], state$report_evidence))
  c(item("summary", "Summary", state$report_summary, state$report_evidence),
    item("not_answered", "What this does not answer", state$report_not_answered,
         state$report_evidence),
    unlist(unname(briefs), recursive = FALSE),
    unlist(unname(doms), recursive = FALSE))
}

# The layout of every card: chart left, findings and decision right, the
#   evidence underneath behind a disclosure.
ws_card <- function(note, chart, findings, evidence)
  tagList(note,
          bslib::layout_columns(col_widths = c(7, 5), fill = FALSE, chart, findings),
          tags$details(class = "ws-ev", tags$summary("Show the evidence"), evidence))

ws_table <- function(df) HTML(knitr::kable(df, format = "html",
                                           table.attr = "class='table table-sm'"))

WS_CARDS <- c(c1 = "1. How many segments", c2 = "2. Items", c3 = "3. Names",
              c4 = "4. Compare groups")

# ---- what the chat is told on these cards -------------------------------------

# Card 4's facts print and test the design-based shares: the chat is told so, and the engine's hedge is dropped.
CHAT_HEDGE <- " The estimates printed above may come from a different estimator; where they do, this line says which was tested."
CHAT_ESTIMATOR <- c("WHICH ESTIMATOR", "  The shares and intervals above are the design-based estimates: each respondent counted in their most probable segment, not corrected for wrong placements.",
  "  The pairwise tests were run on the same design-based estimates.")

# What R knows about a card, from the evidence the app already builds for its
#   prompts, so the chat sees what the naming and reading calls see and no
#   more: no standard error, no respondent row, no free-text column. During
#   the recode step, card 4 is the variable alone, with nothing about segments.
card_facts <- function(state, card, domain = NULL) {
  lines = function(...) paste(c(...), collapse = "\n")
  if (identical(card, "c1") && !is.null(state$search))
    return(lines("ONE ROW PER COUNT FITTED (point estimates; rank 1 on BIC is the lowest BIC)",
                 md_table(size_facts(state$search$stats, sum(state$item_frame$in_analysis)))))
  if (identical(card, "c2") && !is.null(state$model)) {
    r = item_ranks(state$model$diag)
    return(lines("HOW FAR EACH ITEM SEPARATES THE SEGMENTS (rank 1 separates them most, the last rank least)", paste0("  ", r$items),
                 "PAIRS THE SEGMENTS ACCOUNT FOR LEAST WELL", paste0("  ", r$pairs),
                 "LEVEL AGAINST PATTERN", md_table(state$model$diag$ratio)))
  }
  if (identical(card, "c3") && !is.null(state$model))
    return(lines(purrr::map_chr(seq_along(state$model$fit$pi), function(k) paste0(
      format_segment_block(state$model$fit, k, state$item_frame$dictionary, state$cfg$items), "\n"))))
  d = state$domain_draft
  if (identical(card, "c4") && !is.null(d))
    return(lines(paste0("VARIABLE BEING RECODED\n  ", d$variable, ": ", d$label),
                 "ITS VALUES (interviews in the file)",
                 paste0("  ", d$values$value, " (n = ", d$values$n, ")",
                        ifelse(d$values$nonresponse, " [nonresponse: becomes Not stated]", ""))))
  if (identical(card, "c4") && length(domain))
    return(lines(sub(CHAT_HEDGE, "", sub("\nTASK\n.*$", "", domain_prompt(state, domain)), fixed = TRUE),
      estimator_words(CHAT_ESTIMATOR, cfg_design_words(state))))
  if (identical(card, "c4") && length(state$domains))
    return(paste("No domain is open. Domains added:", paste(names(state$domains), collapse = ", ")))
  "Nothing has been computed on this card yet."
}

# The choices made so far, one line each. The survey context and research
#   question are the analyst's own text, carried as data like the rest.
chat_decisions <- function(state) {
  labs = state$labels$Label
  out = c(
    "Intervals are 95 percent intervals.",
    if (nzchar(state$context %||% "")) paste("Survey context:", state$context),
    if (nzchar(state$question %||% "")) paste("Research question:", state$question),
    if (!is.null(state$cfg)) with(cfg_design_words(state),
                                  paste0("Design: ", name, ". The estimates are ", estimator, ".")),
    if (!is.null(state$search)) paste0("Counts fitted: ", min(state$cfg$K_range), " to ",
                                       max(state$cfg$K_range), "."),
    if (!is.null(state$dimension)) paste0("Count used: ", state$dimension, " segments."),
    if (NROW(state$item_drops)) paste0("Dropped on card 2: ", state$item_drops$items,
                                       ". Reason given: ", state$item_drops$reason),
    if (isTRUE(state$items_decided)) paste0("Items kept: ", paste(state$cfg$items, collapse = ", "), "."),
    if (!is.null(state$scored)) paste0("Names accepted: ", paste0(seq_along(labs), ". ", labs,
                                                                  collapse = "; "), "."),
    unlist(purrr::imap(state$domains %||% list(), function(e, v)
      paste0("Domain added: ", e$label, " (", v, "). Hypothesis: ", e$hypothesis))))
  paste(out, collapse = "\n")
}

# A recode's before and after, beside its Confirm.
recode_evidence <- function(d, map) {
  after = dplyr::filter(d$values, !nonresponse) |>
    dplyr::mutate(Becomes = dplyr::coalesce(unname(map[value]), SEG_EXCLUDED))
  ns_n = sum(d$values$n[d$values$nonresponse])
  tagList(
    tags$h6("Before and after"),
    ws_table(dplyr::transmute(after, Value = value, Interviews = n,
                              `Weighted share` = sprintf("%.1f%%", 100 * weighted), Becomes)),
    if (ns_n > 0)
      tags$p(class = "small text-muted", "Nonresponse values become ", NOT_STATED, " (",
             ns_n, " interviews). It is shown but not tested."),
    if (anyNA(map)) tags$p(class = "small text-muted", "Excluded respondents stay in the design, carried as missing on this variable."))
}

# "name:2" -> list(what = "name", k = 2): what a chat draft is for.
draft_target <- function(target) {
  t = tolower(trimws(as.character(target %||% "")[1]))
  list(what = sub(":.*$", "", t), k = suppressWarnings(as.integer(sub("^[^:]*:?", "", t))))
}

# ---- the page ---------------------------------------------------------------

mod_workspace_ui <- function(id) {
  ns <- NS(id)
  tagList(
    # A click on a card makes it the chat's open card; the chat's point
    #   scrolls to a card, opens its details and marks the rows that start
    #   with the given text.
    tags$script(HTML(paste0("Shiny.addCustomMessageHandler('ws-open', function(m) {
      var c = document.getElementById('seg-card-' + m.card);
      if (!c) return;
      c.querySelectorAll('details').forEach(function(d) { d.open = true; });
      c.scrollIntoView({behavior: 'smooth', block: 'start'});
      document.querySelectorAll('.ws-mark').forEach(function(e) { e.classList.remove('ws-mark'); });
      if (m.row) c.querySelectorAll('tr, li').forEach(function(e) {
        if (e.textContent.trim().toLowerCase().indexOf(m.row.toLowerCase()) === 0) e.classList.add('ws-mark'); });
    });
    document.addEventListener('mousedown', function(ev) {
      var c = ev.target.closest('.seg-card');
      if (c) Shiny.setInputValue('", ns("cards"), "', c.dataset.card);
    });"))),
    uiOutput(ns("gate")),
    div(class = "ws-strip",
        uiOutput(ns("strip"), inline = TRUE),
        div(class = "ms-auto", uiOutput(ns("download_before"), inline = TRUE), uiOutput(ns("download"), inline = TRUE))),
    # Under each card, what it showed before a start over, marked stale, until a new
    #   result replaces it (state$before_restart, R/interview_svysegment.R).
    div(class = "ws-cards", purrr::map(names(WS_CARD_OF), function(card)
      seg_card_div(card, uiOutput(ns(paste0("card_ui_", WS_CARD_OF[[card]]))),
                   uiOutput(ns(paste0("before_", WS_CARD_OF[[card]])))))))
}

# Each card's body: the outputs the server fills.
ws_card_body <- function(ns, k) switch(k,
  c1 = ws_card(uiOutput(ns("note_c1")), hover_plot(ns("sizes"), "320px"),
               tagList(uiOutput(ns("fit_ui")), uiOutput(ns("facts_ui")), uiOutput(ns("use_ui"))),
               tagList(hover_plot(ns("bic"), "300px"), tableOutput(ns("stats")))),
  c2 = ws_card(uiOutput(ns("note_c2")), hover_plot(ns("items_plot"), "420px"), uiOutput(ns("items_ui")),
               uiOutput(ns("items_ev"))),
  c3 = ws_card(uiOutput(ns("note_c3")), hover_plot(ns("names_plot"), "420px"),
               tagList(uiOutput(ns("names_draft_ui")), uiOutput(ns("names_ui"))), uiOutput(ns("names_ev"))),
  c4 = ws_card(uiOutput(ns("note_c4")), tagList(uiOutput(ns("dom_list")), uiOutput(ns("reading_draft_ui"))),
               tagList(uiOutput(ns("add_ui")), uiOutput(ns("recode_ui"))),
               uiOutput(ns("dom_ev"))))

# A Workspace card's state, from its fields: waiting until its first field's
#   needs are applied; then the shared card_state() over the fields that can
#   be filled. Card 4 adds domains one after another, so it stays open.
seg_card_state <- function(state, card) {
  fs = purrr::keep(APP_FIELDS, function(f) identical(f$card, card))
  if (!field_needs_met(fs[[1]], state)) return("waiting")
  s = card_state(card, purrr::keep(APP_FIELDS, function(f) field_needs_met(f, state)), state)
  if (identical(card, "groups") && identical(s, "confirmed")) "open" else s
}

mod_workspace_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    fns <- NS(SETUP_FIELDS_NS)
    fld <- function(id) field_by_id(APP_FIELDS, id)
    calls0 <- .llm_state$calls   # the counter is per process; this session's share
    keyed <- reactive({ state$key_ok; llm_key_available() })
    names_now <- reactive(state$labels %||% state$names_draft$labels)
    labs <- reactive(names_now()$Label %||% paste("Group", seq_along(state$model$fit$pi)))
    notify <- function(p) if (length(p)) showNotification(paste(p, collapse = " "), type = "warning", duration = 12)

    output$gate <- renderUI({
      if (is.null(state$cfg))
        tags$p(class = "text-muted", "Approve the design and the battery first, under the summary in the chat; the four cards follow.")
    })

    # ---- cards ----------------------------------------------------------------

    decided <- reactive(c(c1 = !is.null(state$measure), c2 = isTRUE(state$items_decided),
                          c3 = !is.null(state$scored), c4 = length(state$domains) > 0))

    summary_of <- function(i) {
      d = decided(); k = names(WS_CARDS)[i]
      what = if (i > 1 && !d[[i - 1]]) paste("Waiting on step", i - 1)
      else switch(k,
        c1 = if (d[[1]]) paste0(state$dimension, " segments, from counts ",
                                min(state$cfg$K_range), " to ", max(state$cfg$K_range))
             else if (!is.null(state$search)) "Fitted; choose a count." else "Not fitted yet.",
        c2 = if (d[[2]]) paste0("Kept ", length(state$cfg$items), " items.")
             else "Keep or refit.",
        c3 = if (d[[3]]) paste(labs(), collapse = ", ") else "Name the segments.",
        c4 = if (d[[4]]) paste(length(state$domains), "compared.") else "Add a variable.")
      cleared = state$ws_cleared[[k]]
      if (!is.null(cleared) && !d[[i]]) paste0(what, " (cleared: ", cleared, ")") else what
    }

    # Redrawn only when the card's state or summary line changes: a redraw
    #   recreates the outputs inside it.
    purrr::walk(seq_along(WS_CARDS), function(i) {
      k = names(WS_CARDS)[i]
      card = names(WS_CARD_OF)[i]
      key = settled(function() list(state = seg_card_state(state, card), summary = summary_of(i)))
      output[[paste0("card_ui_", k)]] <- renderUI({
        x = key()
        app_card(WS_CARDS[[k]], x$summary, if (x$state != "waiting") ws_card_body(ns, k), x$state)
      })
    })

    # ---- what the cards showed before a start over ---------------------------------
    # Display text only (seg_before_restart()): no computing reads it. A card's stale
    #   panel goes once the card shows a result of its own again.
    replaced <- reactive(c(c1 = !is.null(state$cfg) && !is.null(state$search), c2 = !is.null(state$measure),
                           c3 = !is.null(state$scored), c4 = length(state$domains) > 0))
    purrr::walk(names(WS_CARDS), function(k) output[[paste0("before_", k)]] <- renderUI({
      b = state$before_restart
      h = b$cards[[k]]
      if (is.null(h) || replaced()[[k]]) return(NULL)
      div(class = "seg-before mb-3",
          warn_box(tags$strong("Stale. "), SEG_BEFORE_LINE, " (", b$time, ")"),
          HTML(h))
    }))

    purrr::walk(names(WS_CARDS), function(k) output[[paste0("note_", k)]] <- renderUI({
      why = state$ws_cleared[[k]]
      if (!is.null(why) && !decided()[[k]])
        warn_box(tags$strong("Cleared."), " This card was emptied because ", why, ".")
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

    # A draft for a name, a description or a reading waits on its card for the
    #   analyst to accept or edit. Accepting puts it in the boxes (a name) or
    #   the reading; nothing is applied until the analyst does that.
    handled <- reactiveVal(NULL)
    draft_now <- reactive({
      rep = state$chat_last
      if (!identical(rep$type, "draft") || identical(rep, handled())) return(NULL)
      t = draft_target(rep$target)
      ok = (t$what %in% c("name", "description") && isTRUE(t$k %in% seq_along(state$model$fit$pi)) &&
              isTRUE(state$items_decided)) ||
        (t$what == "reading" && length(state$open_domain) > 0)
      if (ok) c(rep, list(t = t, domain = state$open_domain))
    })
    editing <- reactiveVal(FALSE)
    draft_box <- function(dr) div(class = "seg-draft mb-2",
      tags$strong(switch(dr$t$what, name = paste("Name of segment", dr$t$k),
                         description = paste("Description of segment", dr$t$k),
                         paste("Reading of", dr$domain)), " (drafted by the chat)"),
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
                                  evidence = paste(chat_system_prompt(), tool_facts(state)))
        state$domain_reads <- reads
        state$prose_reviewed <- purrr::list_modify(state$prose_reviewed %||% list(),
                                                   !!paste0(dr$domain, "|finding") := FALSE)
      } else {
        lab = names_boxes()
        lab[[if (dr$t$what == "name") "Label" else "Description"]][dr$t$k] = val
        state$names_draft <- list(labels = lab, source = state$names_draft$source %||% "drafted")
      }
      log_decision(if (dr$t$what == "reading") "recodes" else "labels",
                   paste0("Chat draft accepted (", dr$target, ")"),
                   decision = paste0(if (editing()) "Edited by the analyst: " else "Unchanged: ", val))
      handled(state$chat_last); editing(FALSE)
    })

    # ---- status strip -------------------------------------------------------

    strip_degf <- reactive(design_degf(state$design_dat))   # not rebuilt on every tick
    output$strip <- renderUI({
      req(state$cfg, state$item_frame)
      invalidateLater(4000)
      dw = cfg_design_words(state)
      item = function(k, v) tags$span(tags$strong(k), " ", v, class = "me-3")
      tagList(
        item("File", fs::path_file(state$data_file %||% "")),
        item("Respondents", paste(format(sum(state$item_frame$in_analysis), big.mark = ","),
                                  "in the analysis")),
        item("Design", paste0(dw$name, ", ", dplyr::n_distinct(state$design_dat$psu), " ",
                              dw$units, ", ", strip_degf(), " degrees of freedom, ", dw$estimator)),
        item("Model calls", paste(.llm_state$calls - calls0, "this session")))
    })

    # The report waits for the groups' Approve, which holds only while every
    #   earlier Approve does (seg_step_ok()).
    report_ok <- reactive(decided()[["c3"]] && seg_step_ok(state, "groups"))
    # Kept for a start over, which runs after the approvals are gone (seg_before_restart()).
    observe(state$seg_report_ok <- report_ok())

    # The report from before a start over, as it was built then: a separate file, marked
    #   at its top as earlier and no longer current.
    output$download_before <- renderUI(
      if (!is.null(state$before_restart$report))
        downloadButton(ns("report_before"), "Earlier report (before the restart)", class = "btn-sm btn-outline-secondary me-2"))
    output$report_before <- downloadHandler(
      filename = function() paste0("svysegment_earlier_", format(Sys.Date(), "%Y%m%d"), ".html"),
      content = function(file) {
        req(state$before_restart$report)
        fs::file_copy(state$before_restart$report, file, overwrite = TRUE)
      }, contentType = "text/html")
    output$download <- renderUI(
      actionButton(ns("review"), "Download report", class = paste(
        "btn-sm", if (report_ok()) "btn-success" else "btn-secondary disabled")))

    # The one thing that leaves the session. Download opens a review of every
    #   paragraph a model drafted: with a key, any domain not read yet is read
    #   and the summary written first (the same calls as before), then each
    #   paragraph is shown, editable, and number-checked when saved. What the
    #   analyst has not confirmed is marked in the report.
    draft_prose <- function() {
      if (!keyed()) return()
      if (length(state$domains))
        withProgress(message = "Reading the domains", value = 0.2,
                     walk(setdiff(names(state$domains), names(state$domain_reads)), read_one))
      # With groups compared and none read, there is nothing yet to summarise.
      if (length(state$domains) && !length(state$domain_reads)) return()
      # Written again when the readings or the segments' names are no longer the ones it saw.
      seen = list(sort(names(state$domain_reads)), state$labels$Label, state$labels$Description)
      if (!is.null(state$report_summary) && identical(state$report_summary_for, seen)) return()
      prompt = prompt_report_summary(state)
      s = try(withProgress(message = "Writing the summary", value = 0.6,
                           llm_write(prompt, SUMMARY_FIELDS, max_tokens = SUMMARY_MAX_TOKENS)), silent = TRUE)
      if (wise_failed(s, "Summary skipped: ")) return()
      state$report_summary <- s$summary
      state$report_not_answered <- s$not_answered
      state$report_briefs <- purrr::set_names(purrr::map(names(REPORT_BRIEFS), function(k) s[[paste0("brief_", k)]]),
                                              names(REPORT_BRIEFS))
      state$report_evidence <- paste(ai_reflexes_prompt(), prompt)
      state$report_summary_for <- seen
      state$prose_reviewed <- purrr::list_modify(state$prose_reviewed %||% list(), summary = FALSE, not_answered = FALSE,
        !!!purrr::set_names(rep(list(FALSE), length(REPORT_BRIEFS)), paste0("brief_", names(REPORT_BRIEFS))))
    }

    prose_checks <- reactiveVal(NULL)

    observeEvent(input$review, {
      req(state$scored, report_ok())
      draft_prose()
      items = prose_items(state)
      prose_checks(NULL)
      showModal(modalDialog(
        title = "Review the drafted prose", size = "l", easyClose = TRUE,
        if (!length(items))
          tags$p("Nothing in this report was drafted by AI. Every table and figure is in it.")
        else tagList(
          tags$p(class = "small", "Each paragraph was drafted by AI. Edit it if it needs it ",
                 "and tick Reviewed. The tool checks every number in it against the figures it ",
                 "was drafted from. A paragraph not reviewed, or whose numbers fail, is ",
                 "marked \u201cdrafted by AI, not reviewed\u201d in the report."),
          purrr::imap(items, function(it, i) div(class = "border-top pt-2",
            tags$h6(it$heading),
            textAreaInput(ns(paste0("prose_", i)), NULL, it$text, rows = 4, width = "100%"),
            checkboxInput(ns(paste0("ok_", i)), "Reviewed",
                          isTRUE(state$prose_reviewed[[it$key]])))),
          uiOutput(ns("prose_out"))),
        footer = tagList(modalButton("Close"),
                         if (length(items)) actionButton(ns("check_prose"), "Save and check"),
                         downloadButton(ns("report"), "Download report", class = "btn-success"))))
    })

    # The edits are saved into state; reviewed only if ticked and every number
    #   is in the figures. Returns the problems found.
    save_prose <- function() {
      items = prose_items(state)
      rev = state$prose_reviewed %||% list()
      probs = purrr::imap(items, function(it, i) {
        txt = input[[paste0("prose_", i)]] %||% it$text
        bad = unknown_numbers(txt, it$evidence %||% "")
        set_prose(it$key, txt)
        rev[[it$key]] <<- isTRUE(input[[paste0("ok_", i)]]) && !length(bad)
        if (length(bad)) paste0(it$heading, ": not in the figures it was drafted from: ",
                                paste(bad, collapse = ", "))
      })
      state$prose_reviewed <- rev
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
      else warn_box(tags$strong("Saved, but these are not marked reviewed:"),
                    tags$ul(purrr::map(r[[1]], tags$li)))
    })

    output$report <- downloadHandler(
      filename = function() paste0("svysegment_", fs::path_ext_remove(fs::path_file(
        state$data_file %||% "survey")), "_", format(Sys.Date(), "%Y%m%d"), ".html"),
      content = function(file) {
        req(state$scored, report_ok())
        save_prose()
        path = build_report_html(state, state$report_summary, state$report_not_answered,
                                 seg_classification(state))
        if (!is.null(state$before_restart$report))
          seg_mark_report(path, paste0("An earlier report, from before you started over (", state$before_restart$time,
                                       "), is a separate download beside this one: Earlier report, on the strip."))
        n_rev = sum(unlist(state$prose_reviewed %||% list()))
        log_decision("labels", "Report downloaded",
                     decision = paste0(length(state$domains), " domain(s) in the report; ",
                                       length(prose_items(state)), " drafted paragraph(s), ",
                                       n_rev, " reviewed by the analyst."))
        fs::file_copy(path, file, overwrite = TRUE)
      }, contentType = "text/html")

    # ---- card 1: how many segments ------------------------------------------
    # k_range is set on the setup cards (the counts to fit); the search, an
    #   action and not a field, starts on the survey's Approve in the chat
    #   (seg_approved(), R/interview_svysegment.R), with the calls Fit made. k is
    #   card 1's Use: proposed here or by the chat, applied by the count's Approve.

    output$fit_ui <- renderUI({
      req(state$cfg)
      tagList(help_box("search"),
              tags$p(class = "small", if (is.null(state$search))
                       "The search starts when you press Approve under the summary of the survey, in the chat."
                     else paste0("Counts fitted: ", min(state$cfg$K_range), " to ", max(state$cfg$K_range), ".")))
    })

    # A chart and the label at the pointer: g is a reactive ggplot, label turns
    #   the nearest row of its data into text. Every chart is a PNG, drawn in
    #   the app's theme (screen_figure()); the report draws its own on white.
    hover_chart <- function(name, g, label) {
      output[[name]] <- renderPlot(screen_figure(g()), bg = APP_PLOT_BG, res = 96)
      output[[paste0(name, "_tip")]] <- renderUI(
        hover_tip(input[[paste0(name, "_hover")]], g()$data, label))
    }
    profile_label <- function(r) sprintf("%s, %s: %.2f (%.2f to %.2f)", as.character(r$group), as.character(r$item), r$value, r$lo, r$hi)

    hover_chart("sizes", reactive({ req(state$search); results_shown(state); plot_sizes(state$search, APP_PLOT_ACCENT, APP_PLOT_BG) }), function(r)
      sprintf("%s segments: one is %.0f%% of the population", as.character(r$K), 100 * r$share))

    output$facts_ui <- renderUI({
      req(state$search)
      tagList(tags$hr(),
              tags$p(class = "small text-muted", "Intervals are computed for the count ",
                     "you use, not for every count fitted."),
              ws_table(size_facts(state$search$stats, sum(state$item_frame$in_analysis))))
    })

    output$use_ui <- renderUI({
      req(state$search)
      if (!seg_hand_open(state))
        return(if (!is.null(state$dimension)) tags$p(class = "text-success", "Using ", state$dimension, " segments."))
      grid = state$cfg$K_range
      s = field_slot(state, "k")
      facts = size_facts(state$search$stats, sum(state$item_frame$in_analysis))
      field_ui(fns, fld("k"), state,
        evidence = if (identical(s$status, "proposed")) ws_table(dplyr::filter(facts, Segments == as.integer(s$value))),
        control = tagList(
          help_box("dimension_choice"),
          div(class = "d-flex gap-2 align-items-end",
              numericInput(ns("k"), "Count to use", value = if (!is.null(s$value)) s$value else NA,
                           min = min(grid), max = max(grid), step = 1, width = "120px"),
              actionButton(ns("use"), "Use this count", class = "btn-primary mb-3")),
          if (!is.null(state$dimension))
            tags$p(class = "text-success", "Using ", state$dimension, " segments.")))
    })

    observeEvent(input$use, {
      req(state$search, !is.na(input$k))
      notify(field_set(state, APP_FIELDS, "k", as.numeric(input$k), by = "analyst"))
    })

    hover_chart("bic", reactive({ req(state$search); plot_bic(state$search$stats) }), function(r)
      sprintf("%s at %s segments: %s", r$criterion, r$K, format(round(r$value), big.mark = ",")))
    output$stats <- renderTable({
      req(state$search)
      state$search$stats |> mutate(across(where(is.logical), as.character),
                                   flag = coalesce(flag, ""))
    }, width = "100%")

    # ---- card 2: items ------------------------------------------------------
    # keep_items: every item is Keep; fewer, with a reason, is the one Refit.

    hover_chart("items_plot", reactive({
      req(state$measure$profile, state$model)
      ord = state$model$diag$discrimination$item
      plot_profiles_ci(dplyr::mutate(state$measure$profile, item = factor(item, levels = ord)),
                       title = "Items in order of how far they separate the segments")
    }), profile_label)

    output$items_ui <- renderUI({
      req(state$model, state$measure)
      r = item_ranks(state$model$diag)
      used = iteration_count()
      s = field_slot(state, "keep_items")
      kept = if (!is.null(s$value)) as.character(unlist(s$value)) else state$cfg$items
      drop = setdiff(state$cfg$items, kept)
      tagList(
        tags$h6("How far each item separates the segments"),
        tags$ul(class = "small", purrr::map(r$items, tags$li)),
        tags$h6("Pairs the segments account for least well"),
        tags$ul(class = "small", purrr::map(r$pairs, tags$li)),
        tags$hr(),
        if (!seg_hand_open(state)) {
          if (isTRUE(state$items_decided)) tags$p(class = "text-success", "Kept ", length(state$cfg$items), " items.")
        } else field_ui(fns, fld("keep_items"), state,
          evidence = if (identical(s$status, "proposed"))
            tags$p(class = "small", if (length(drop))
              paste0("Removes ", paste(drop, collapse = ", "), " and rebuilds the battery: the search, the ",
                     "count and everything after it are cleared, and you fit again on card 1.")
              else "Keeps every item: the model is accepted and the names come next."),
          control = tagList(
            help_box("refit"),
            checkboxGroupInput(ns("keep_items"), "Items", choices = state$cfg$items, selected = kept, inline = TRUE),
            if (used < MAX_REFITS)
              tagList(textInput(ns("why"), "Why remove them (one line, logged)",
                                value = format_value(field_value(state, "drop_reason")), width = "100%"),
                      actionButton(ns("refit"), "Refit without the unticked items"))
            else tags$p(class = "text-muted", "The one round of removal has been used."),
            actionButton(ns("keep"), "Keep these items", class = "btn-primary"))))
    })

    observeEvent(input$refit, {
      req(state$model, iteration_count() < MAX_REFITS)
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
      if (length(setdiff(state$cfg$items, input$keep_items)))
        return(showNotification("Some items are unticked. Tick them all to keep them, or press Refit.",
                                type = "warning"))
      notify(field_set(state, APP_FIELDS, "keep_items", state$cfg$items, by = "analyst"))
    })

    output$items_ev <- renderUI({
      req(state$model, state$measure)
      d = state$model$diag
      tagList(
        help_box("diagnostics"),
        tags$p(tags$strong("Separation: "), round(d$entropy, 3)),
        hover_plot(ns("disc_plot"), "320px"),
        ws_table(d$discrimination),
        tags$h6("Residual pairs"), ws_table(d$bvr),
        help_box("level_pattern"), ws_table(d$ratio),
        help_box("measurement_variance"),
        tags$p(class = "text-muted", "From ", state$measure$replicates, " replicates, one refit each."),
        ws_table(transmute(state$measure$shares, Group = group, Share = share, SE = se,
                           `95% interval` = paste0("[", lo, ", ", hi, "]"))))
    })

    hover_chart("disc_plot", reactive({
      req(state$model$diag$discrimination)
      plot_discrimination(state$model$diag$discrimination, rail = "#3e5a5f")
    }), function(r) sprintf("%s, %s: %.2f", as.character(r$item), tolower(as.character(r$measure)), r$value))

    # ---- card 3: names ------------------------------------------------------
    # The boxes hold a draft (state$names_draft: drafted, saved, or a chat draft
    #   accepted); Accept the names sets the names field, which is applied at
    #   once and scores the respondents the first time.

    # Saved names written for this model come back into the boxes.
    observeEvent(state$model_key, {
      state$names_draft <- NULL
      saved = try(read_labels(state$model_key, length(state$model$fit$pi)), silent = TRUE)
      if (inherits(saved, "try-error") || is.null(saved)) return()
      state$names_draft <- list(labels = select(saved, target, Label, Description),
                                source = saved$source[1] %||% "drafted")
    })

    # What the boxes hold now: typed edits, else the draft or the names applied.
    names_boxes <- function() {
      n = length(state$model$fit$pi)
      base = names_now() %||% tibble(target = as.character(seq_len(n)), Label = paste("Group", seq_len(n)),
                                     Description = "")
      cur = function(id, col, i) input[[paste0(id, i)]] %||% base[[col]][i] %||% ""
      tibble(target = as.character(seq_len(n)),
             Label = purrr::map_chr(seq_len(n), function(i) cur("lab_", "Label", i)),
             Description = purrr::map_chr(seq_len(n), function(i) cur("desc_", "Description", i)))
    }

    hover_chart("names_plot", reactive({
      req(state$measure$profile)
      plot_profiles_ci(state$measure$profile, labels = labs())
    }), profile_label)

    output$names_ui <- renderUI({
      req(state$items_decided, state$measure)
      lab = names_now() %||% tibble(target = as.character(seq_along(state$model$fit$pi)),
                                    Label = paste("Group", target), Description = "")
      sh = state$measure$shares
      st = list(cfg = state$cfg, item_frame = state$item_frame, model = state$model,
                measure = state$measure)
      # The names are the analyst's own words (an own box): their boxes are always on the card,
      #   filled with the chat's drafts, and Accept the names sets them.
      field_ui(fns, fld("names"), state, control = tagList(
        help_box("labels"),
        if (keyed()) actionButton(ns("draft"), "Draft the names", class = "mb-2"),
        purrr::map(seq_len(nrow(lab)), function(i) div(class = "border-top pt-2",
          textInput(ns(paste0("lab_", i)), NULL, value = lab$Label[i], width = "100%"),
          textAreaInput(ns(paste0("desc_", i)), NULL, value = lab$Description[i], rows = 2,
                        width = "100%"),
          tags$p(class = "small text-muted mb-1", sprintf("%.0f%% of the population [%.0f, %.0f]",
                 100 * sh$share[i], 100 * sh$lo[i], 100 * sh$hi[i])),
          tags$ul(class = "small", purrr::map(segment_evidence(st, i), tags$li)))),
        help_box("labels_check"),
        actionButton(ns("accept"), "Accept the names", class = "btn-primary")))
    })

    observeEvent(input$draft, {
      res = wise_try(withProgress(message = "Drafting", value = 0, {
        n = length(state$model$fit$pi)
        resolve_collisions(draft_labels(state, function(k) incProgress(1 / n, detail = k)))
      }), "Drafting the names")
      if (wise_failed(res)) return()
      state$names_draft <- list(labels = res$labels, source = "drafted")
      write_labels(res$labels, state$model_key, edited = FALSE, source = "drafted")
    })

    observeEvent(input$accept, {
      req(state$measure, state$items_decided)
      b = names_boxes()
      if (!all(nzchar(trimws(b$Label))) || anyDuplicated(trimws(b$Label)))
        return(showNotification("Every segment needs a name, and no two the same.", type = "warning"))
      v = rlang::set_names(purrr::map(seq_len(nrow(b)), function(i) c(trimws(b$Label[i]), b$Description[i])),
                           b$target)
      notify(field_set(state, APP_FIELDS, "names", v, by = "analyst"))
    })

    output$names_ev <- renderUI({
      req(state$coverage)
      tagList(
        tags$h6("Who was reached"),
        ws_table(transmute(state$coverage, Respondents = group,
                           n = format(n, big.mark = ","), `%` = percent)),
        help_box("shares"),
        ws_table(transmute(state$shares, Group = labs()[segment], n,
                           `Assigned share` = assigned, `Model prevalence` = prevalence, Gap = gap)),
        help_box("quality"),
        hover_plot(ns("quality_plot"), "280px"),
        ws_table(state$quality))
    })

    hover_chart("quality_plot", reactive({ req(state$quality); plot_assignment_quality(state$quality, APP_PLOT_ACCENT) }),
                function(r) sprintf("%s items answered: certainty %.2f, %s respondents",
                                    r$n_items_answered, r$mean_certainty, format(r$n, big.mark = ",")))

    # ---- card 4: compare groups ---------------------------------------------
    # domain and hypothesis are set by Add; the recode is proposed from the
    #   boxes (or by the chat, or by Suggest), checked by R on the replicates,
    #   and applied by Confirm, which adds the domain to the list and empties
    #   the three fields for the next one.

    output$add_ui <- renderUI({
      req(state$scored, state$codebook)
      ch = field_choices(fld("domain"), state)
      cb = dplyr::filter(state$codebook, variable %in% ch)
      d = state$domain_draft
      if (!is.null(d))
        return(tags$p(class = "small", "Adding ", tags$strong(d$variable), ". ", tags$em("Hypothesis: "),
                      d$hypothesis))
      if (!seg_hand_open(state)) return(NULL)
      tagList(
        selectizeInput(ns("var"), "Variable to compare by", width = "100%",
                       choices = rlang::set_names(cb$variable, paste0(cb$variable, " — ",
                                                                      dplyr::coalesce(cb$label, ""))),
                       selected = field_slot(state, "domain")$value,
                       options = list(placeholder = "Any variable in the file")),
        help_box("hypothesis"),
        textInput(ns("hyp"), "Hypothesis", value = format_value(field_slot(state, "hypothesis")$value),
                  width = "100%"),
        actionButton(ns("add"), "Add"))
    })

    observeEvent(input$add, {
      req(state$scored, nzchar(input$var %||% ""))
      hyp = trimws(input$hyp %||% "")
      if (!nzchar(hyp)) return(showNotification("Write the hypothesis first; it is logged.", type = "warning"))
      p = field_set(state, APP_FIELDS, "domain", input$var, by = "analyst")
      if (!length(p)) p = field_set(state, APP_FIELDS, "hypothesis", hyp, by = "analyst")
      notify(p)
    })

    # What the boxes say, as a recode field value.
    boxes_value <- function() {
      d = state$domain_draft
      sub = dplyr::filter(d$values, !nonresponse)
      meta = list(.label = trimws(input$dom_label %||% d$label), .ordered = if (isTRUE(input$ordered)) "yes" else "no")
      if (d$cut) {
        brk = suppressWarnings(as.numeric(trimws(strsplit(input$breaks %||% "", ",")[[1]])))
        bands = trimws(strsplit(input$bands %||% "", ",")[[1]])
        m = if (length(brk) < 2 || anyNA(brk) || length(bands) != length(brk) - 1)
          rlang::set_names(rep("", nrow(sub)), sub$value)
        else cut_map(state$raw[[d$variable]], brk, bands, seg_na(state))
        return(c(as.list(m), meta))
      }
      # An excluded value is SEG_EXCLUDED, never a blank box.
      c(rlang::set_names(purrr::map(seq_len(nrow(sub)), function(i)
          if (isTRUE(input[[paste0("excl_", i)]])) SEG_EXCLUDED else input[[paste0("map_", i)]] %||% ""),
        sub$value), meta)
    }

    check_failed <- reactiveVal(NULL)
    observeEvent(state$domain_draft, check_failed(NULL), ignoreNULL = FALSE)

    output$recode_ui <- renderUI({
      d = state$domain_draft
      req(d)
      s = field_slot(state, "recode")
      cur = if (!is.null(s$value)) recode_parts(s$value, d)
      sub = dplyr::filter(d$values, !nonresponse)
      if (!seg_hand_open(state))
        return(tagList(tags$hr(), tags$h6(d$variable, " — ", d$label),
                       div(style = "max-height: 240px; overflow-y: auto;", ws_table(transmute(d$values,
                         Value = value, Interviews = n, `Weighted share` = sprintf("%.1f%%", 100 * weighted),
                         Nonresponse = if_else(nonresponse, "yes", ""))))))
      field_ui(fns, fld("recode"), state,
        evidence = if (identical(s$status, "proposed")) recode_evidence(d, cur$map),
        control = tagList(
          tags$hr(),
          tags$h6(d$variable, " — ", d$label),
          tags$p(class = "small", tags$em("Hypothesis: "), d$hypothesis),
          div(style = "max-height: 240px; overflow-y: auto;", ws_table(transmute(d$values,
            Value = value, Interviews = n, `Weighted share` = sprintf("%.1f%%", 100 * weighted),
            Nonresponse = if_else(nonresponse, "yes", "")))),
          textInput(ns("dom_label"), "Name in the report",
                    value = if (nzchar(cur$label %||% "")) cur$label else d$label, width = "100%"),
          help_box("recode"),
          if (d$cut) tagList(
            textInput(ns("breaks"), "Cut points", placeholder = "-Inf, 29, 44, 59, Inf", width = "100%"),
            textInput(ns("bands"), "Band names", placeholder = "one fewer than cut points", width = "100%"))
          else tagList(
            checkboxInput(ns("ordered"), "The values are in order: merge only neighbours", isTRUE(cur$ordered)),
            # A proposal that passed the checks fills the boxes.
            purrr::map(seq_len(nrow(sub)), function(i) {
              f = if (is.null(cur)) sub$value[i] else unname(cur$map[sub$value[i]])
              div(textInput(ns(paste0("map_", i)), sub$value[i], value = dplyr::coalesce(f, sub$value[i]),
                            width = "100%"),
                  checkboxInput(ns(paste0("excl_", i)), "Exclude from this comparison", !is.null(cur) && is.na(f)))
            }),
            if (keyed()) actionButton(ns("suggest"), "Suggest groupings")),
          if (length(check_failed()))
            warn_box(tags$strong("This recode was refused:"), tags$ul(purrr::map(check_failed(), tags$li))),
          actionButton(ns("check"), "Check and propose this recode", class = "btn-primary")))
    })

    observeEvent(input$check, {
      req(state$domain_draft)
      p = field_set(state, APP_FIELDS, "recode", boxes_value(), by = "analyst")
      check_failed(p)
    })

    # One call, and if the map fails the checks, one more with the failures. A
    #   passing map is proposed for the analyst to confirm, as the model's.
    observeEvent(input$suggest, {
      d = state$domain_draft
      req(d, !d$cut)
      sub = dplyr::filter(d$values, !nonresponse)
      meta = list(.label = trimws(input$dom_label %||% d$label), .ordered = if (isTRUE(input$ordered)) "yes" else "no")
      ask = function(failures) {
        res = seg_llm_json(prompt_demo_grouping(d$variable, d$label, sub, state$context %||% "",
                                                isTRUE(input$ordered), failures),
                           role = "pm", system_prompt = ai_persona(),
                           validate = validate_fields("groups"))
        c(rlang::set_names(purrr::map(res$groups, function(g) as.character(g$group %||% "")),
                           purrr::map_chr(res$groups, function(g) as.character(g$source %||% ""))), meta)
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
    observeEvent(input$read_dom, read_one(input$read_dom))

    observeEvent(input$remove_dom, {
      v = input$remove_dom
      doms = state$domains
      doms[[v]] = NULL
      put_domains(state, if (length(doms)) doms)
      reads = state$domain_reads
      reads[[v]] = NULL
      state$domain_reads <- reads
      log_decision("recodes", paste0("Domain removed: ", v), decision = "Removed by the analyst.")
    })

    # Buttons inside the rows set one input each, so no observer is made per row.
    row_button <- function(id, v, label, cls = "btn-sm btn-outline-secondary")
      tags$button(class = paste("btn me-2", cls), label, onclick = sprintf(
        "Shiny.setInputValue('%s', '%s', {priority: 'event'})", ns(id), v))

    output$dom_list <- renderUI({
      req(state$scored)
      if (!length(state$domains))
        return(tags$p(class = "text-muted", "No groups compared yet. Add a variable on the right."))
      dw = cfg_design_words(state)
      do.call(bslib::accordion, c(list(id = ns("doms"), multiple = FALSE, open = FALSE),
        unname(purrr::imap(state$domains, function(e, v) {
          r = state$domain_reads[[v]]
          bslib::accordion_panel(aux_heading(state, v), value = v,
            tags$p(class = "small", tags$em("Hypothesis: "), e$hypothesis),
            tags$img(style = "max-width:100%;", src = plot_data_uri(
              screen_figure(plot_domain(e$dom, v, labs(), e$levels, estimator_label = dw$estimator_label)),
              6.4, plot_domain_height(e$dom, v, labs(), e$levels), bg = APP_PLOT_BG)),
            tags$h6("Pairs found to differ"),
            tags$pre(class = "small", resolved_pairs(e, v, labs())),
            if (!is.null(r)) advice_box(tags$p(r$finding),
                                        tags$p(tags$strong("What the design changed: "), r$caution)),
            if (keyed() && is.null(r)) row_button("read_dom", v, "Read this"),
            row_button("remove_dom", v, "Remove", "btn-sm btn-outline-danger"),
            tags$details(class = "ws-ev", tags$summary("Show the evidence"),
              ws_table(e$dom |> transmute(Group = labs()[segment], Level = level,
                                          Estimator = as.character(estimator),
                                          Estimate = round(p, 3), SE = round(se, 3),
                                          `95% interval` = paste0("[", round(lo, 3), ", ", round(hi, 3), "]"))),
              ws_table(marginal_table(e$marg, v))))
        }))))
    })

    output$dom_ev <- renderUI({
      req(length(state$domains) > 0)
      d = domain_rows(state, "dom")
      w = pick_estimator(d, "Unweighted") |> arrange(variable, segment, level)
      x = pick_estimator(d, "Design-based") |> arrange(variable, segment, level)
      y = pick_estimator(d, "Corrected") |> arrange(variable, segment, level)
      ratio = x$se / w$se
      dw = cfg_design_words(state)
      est = dw$estimator
      tagList(
        help_box("domains", dw), help_box("invariance"), help_box("estimator_gap", dw),
        ws_table(tibble(
          Quantity = c("Median shift from weighting", "Median shift from the correction",
                       "Largest shift from the correction",
                       paste("Median", est, "standard error"),
                       paste0(tools::toTitleCase(est), " SE against unweighted")),
          Value = c(sprintf("%.4f", median(abs(x$p - w$p), na.rm = TRUE)),
                    sprintf("%.4f", median(abs(y$p - x$p), na.rm = TRUE)),
                    sprintf("%.4f", max(abs(y$p - x$p), na.rm = TRUE)),
                    sprintf("%.4f", median(x$se, na.rm = TRUE)),
                    sprintf("%.2f times", median(ratio[is.finite(ratio)]))))),
        help_box("resolved", dw),
        tags$p(class = "small text-muted", state$domains_examined %||% 0L,
               " domain(s) examined this session, including any removed."))
    })
  })
}

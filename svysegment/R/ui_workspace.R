# ui_workspace.R for DrSvyR
# Screen 5: the workspace. A status strip, then four cards -- how many
#   segments, items, names, compare groups -- one open at a time, each locked
#   until the one before it is decided.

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
plot_sizes <- function(search) {
  d = purrr::imap(search$fits, function(f, k)
    tibble::tibble(K = factor(as.integer(k)), share = f$pi)) |>
    purrr::list_rbind()
  ggplot2::ggplot(d, ggplot2::aes(K, share)) +
    ggplot2::geom_point(size = 2.6, colour = wise_accent(), alpha = 0.8) +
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

# ---- the page ---------------------------------------------------------------

mod_workspace_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tags$style(HTML(paste(
      ".ws-row { display: flex; gap: 1rem; align-items: flex-start; }",
      ".ws-chat { flex: 0 0 auto; } .ws-chat:empty { display: none; }",
      ".ws-cards { flex: 1 1 auto; min-width: 0; }",
      "details.ws-ev > summary { cursor: pointer; color: var(--bs-primary);",
      "  margin: 0.8rem 0 0.4rem; }"))),
    uiOutput(ns("gate")),
    div(class = "d-flex flex-wrap gap-3 align-items-center border rounded p-2 mb-3 small",
        uiOutput(ns("strip"), inline = TRUE),
        div(class = "ms-auto", uiOutput(ns("download"), inline = TRUE))),
    # The left slot is empty until Phase 3 puts the chat there; the cards do
    #   not move when it fills.
    div(class = "ws-row",
      div(class = "ws-chat", id = ns("chat")),
      div(class = "ws-cards", bslib::accordion(
        id = ns("cards"), multiple = FALSE, open = "c1",
        bslib::accordion_panel(WS_CARDS[["c1"]], value = "c1", ws_card(
          uiOutput(ns("note_c1")),
          plotOutput(ns("sizes"), height = "320px"),
          tagList(uiOutput(ns("fit_ui")), uiOutput(ns("facts_ui")), uiOutput(ns("use_ui"))),
          tagList(plotOutput(ns("bic"), height = "300px"), tableOutput(ns("stats")),
                  uiOutput(ns("search_read"))))),
        bslib::accordion_panel(WS_CARDS[["c2"]], value = "c2", ws_card(
          uiOutput(ns("note_c2")),
          plotOutput(ns("items_plot"), height = "420px"),
          uiOutput(ns("items_ui")),
          uiOutput(ns("items_ev")))),
        bslib::accordion_panel(WS_CARDS[["c3"]], value = "c3", ws_card(
          uiOutput(ns("note_c3")),
          plotOutput(ns("names_plot"), height = "420px"),
          uiOutput(ns("names_ui")),
          uiOutput(ns("names_ev")))),
        bslib::accordion_panel(WS_CARDS[["c4"]], value = "c4", ws_card(
          uiOutput(ns("note_c4")),
          uiOutput(ns("dom_list")),
          tagList(uiOutput(ns("add_ui")), uiOutput(ns("recode_ui")),
                  uiOutput(ns("check_ui"))),
          uiOutput(ns("dom_ev"))))))))
}

mod_workspace_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    calls0 <- .llm_state$calls   # the counter is per process; this session's share
    keyed <- reactive({ state$key_version; llm_key_available() })
    labs <- reactive(state$labels$Label %||% paste("Group", seq_along(state$model$fit$pi)))

    output$gate <- renderUI({
      if (is.null(state$cfg))
        tags$p(class = "text-muted", "Approve the configuration on 4. Review first.")
    })

    # ---- cards: decided, locked, cleared ------------------------------------

    decided <- reactive(c(c1 = !is.null(state$measure), c2 = isTRUE(state$items_decided),
                          c3 = !is.null(state$scored), c4 = length(state$domains) > 0))

    # What a later card held is cleared when an earlier decision changes, and
    #   the card says why. step 1 clears card 1's own decision too.
    clear_from <- function(step, why) {
      had = isolate(decided())
      gone = names(WS_CARDS)[seq_along(WS_CARDS) > step & had]
      if (step <= 1) {
        state$search <- NULL; state$search_key <- NULL; state$search_reading <- NULL
      }
      if (step <= 1.5) {
        state$dimension <- NULL; state$model <- NULL; state$model_key <- NULL
        state$model_dat <- NULL; state$measure <- NULL; state$model_accepted <- NULL
      }
      state$items_decided <- NULL; state$diag_reading <- NULL
      state$labels <- NULL; state$labels_drafted <- NULL
      state$labels_edited <- NULL; state$labels_source <- NULL
      state$scored <- NULL; state$score_design <- NULL; state$coverage <- NULL
      state$quality <- NULL; state$shares <- NULL; state$domains <- NULL
      state$domain_reads <- NULL; state$domain_draft <- NULL
      cl = isolate(state$ws_cleared) %||% list()
      cl[gone] = why
      state$ws_cleared <- cl
    }

    title_of <- function(i) {
      d = decided(); k = names(WS_CARDS)[i]
      what = if (i > 1 && !d[[i - 1]]) paste("Waiting on step", i - 1)
      else switch(k,
        c1 = if (d[[1]]) paste0(state$dimension, " segments, from counts ",
                                min(state$cfg$K_range), " to ", max(state$cfg$K_range))
             else if (!is.null(state$search)) "fitted; choose a count" else "not fitted yet",
        c2 = if (d[[2]]) paste0("kept ", length(state$cfg$items), " items")
             else "keep or refit",
        c3 = if (d[[3]]) paste(labs(), collapse = ", ") else "name the segments",
        c4 = if (d[[4]]) paste(length(state$domains), "compared") else "add a variable")
      cleared = state$ws_cleared[[k]]
      paste0(WS_CARDS[[k]], " — ",
             if (!is.null(cleared) && !d[[i]]) paste0(what, " (cleared: ", cleared, ")") else what)
    }

    observe(purrr::walk(seq_along(WS_CARDS), function(i)
      bslib::accordion_panel_update("cards", target = names(WS_CARDS)[i],
                                    title = title_of(i))))

    purrr::walk(names(WS_CARDS), function(k) output[[paste0("note_", k)]] <- renderUI({
      why = state$ws_cleared[[k]]
      if (!is.null(why) && !decided()[[k]])
        warn_box(tags$strong("Cleared."), " This card was emptied because ", why, ".")
    }))

    # A locked card is closed again as soon as it is opened.
    observeEvent(input$cards, {
      i = match(input$cards[1], names(WS_CARDS))
      if (is.na(i) || i == 1 || all(decided()[seq_len(i - 1)])) return()
      j = which(!decided())[1]
      bslib::accordion_panel_set("cards", names(WS_CARDS)[j])
      showNotification(paste0("Card ", i, " opens once step ", j, " is decided."),
                       type = "message")
    })
    open_card <- function(k) bslib::accordion_panel_set("cards", k)

    # ---- status strip -------------------------------------------------------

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
                              dw$units, ", ", dw$estimator)),
        item("Model calls", paste(.llm_state$calls - calls0, "this session")))
    })

    output$download <- renderUI(
      downloadButton(ns("report"), "Download report", class = paste(
        "btn-sm", if (decided()[["c3"]]) "btn-success" else "btn-secondary disabled")))

    # The one thing that leaves the session. The report carries every table,
    #   figure, the decision log and the specification. With a key, any domain
    #   not read yet is read and the summary written first.
    output$report <- downloadHandler(
      filename = function() paste0("svysegment_", fs::path_ext_remove(fs::path_file(
        state$data_file %||% "survey")), "_", format(Sys.Date(), "%Y%m%d"), ".html"),
      content = function(file) {
        req(state$scored)
        s = NULL
        if (keyed() && length(state$domains)) {
          withProgress(message = "Reading the domains", value = 0.2,
                       walk(setdiff(names(state$domains), names(state$domain_reads)), read_one))
          s = try(withProgress(message = "Writing the summary", value = 0.6,
                               llm_write(prompt_report_summary(state),
                                         c("summary", "not_answered"))), silent = TRUE)
          if (wise_failed(s, "Summary skipped: ")) s = NULL
        }
        state$report_summary <- s$summary
        state$report_not_answered <- s$not_answered
        path = build_report_html(state, s$summary, s$not_answered, APP_CLASSIFICATION)
        log_decision("labels", "Report downloaded",
                     decision = paste0(length(state$domains), " domain(s) in the report."))
        fs::file_copy(path, file, overwrite = TRUE)
      }, contentType = "text/html")

    # ---- card 1: how many segments ------------------------------------------

    analysis_dat <- function()
      dplyr::bind_cols(state$design_dat, state$item_frame$item_dat)[state$item_frame$in_analysis, ]

    output$fit_ui <- renderUI({
      req(state$cfg)
      tagList(
        help_box("search"),
        sliderInput(ns("k_range"), "Counts to fit", min = 2, max = WISE_MAX_K,
                    value = range(state$cfg$K_range), step = 1, width = "100%"),
        textOutput(ns("eta")),
        actionButton(ns("fit"), "Fit", class = "btn-primary mt-2"))
    })

    output$eta <- renderText({
      req(input$k_range, state$item_frame)
      s = fit_seconds(seq(input$k_range[1], input$k_range[2]),
                      sum(state$item_frame$in_analysis), length(state$item_frame$items))
      paste0("Roughly ", if (s < 90) paste(round(s), "seconds") else paste(round(s / 60), "minutes"),
             ". The page does not respond while it runs.")
    })

    observeEvent(input$fit, {
      req(state$cfg, input$k_range)
      cfg = state$cfg
      cfg$K_range = seq(input$k_range[1], input$k_range[2])
      dat = analysis_dat()
      res = wise_try(withProgress(message = "Fitting", value = 0,
        search_sizes(cfg, dat, function(k)
          incProgress(1 / length(cfg$K_range), detail = paste(k, "segments")))), "The search")
      if (wise_failed(res)) return()
      clear_from(1, "a new search was run on card 1")
      state$cfg <- cfg
      write_cfg(cfg, wise_path("output", "cfg.R"))
      state$search <- res
      state$search_key <- model_key(cfg, cfg$items, 0L, dat)
    })

    output$sizes <- renderPlot({ req(state$search); plot_sizes(state$search) },
                               bg = "white", res = 120)

    output$facts_ui <- renderUI({
      req(state$search)
      tagList(tags$hr(),
              tags$p(class = "small text-muted", "Intervals are computed for the count ",
                     "you use, not for every count fitted."),
              ws_table(size_facts(state$search$stats, sum(state$item_frame$in_analysis))))
    })

    output$use_ui <- renderUI({
      req(state$search)
      grid = state$cfg$K_range
      tagList(
        help_box("dimension_choice"),
        div(class = "d-flex gap-2 align-items-end",
            numericInput(ns("k"), "Count to use", value = NA, min = min(grid),
                         max = max(grid), step = 1, width = "120px"),
            actionButton(ns("use"), "Use", class = "btn-primary mb-3")),
        if (!is.null(state$dimension))
          tags$p(class = "text-success", "Using ", state$dimension, " segments."))
    })

    observeEvent(input$use, {
      req(state$search, !is.na(input$k))
      K = as.integer(input$k)
      if (!K %in% state$cfg$K_range) {
        showNotification(paste0("Choose a count between ", min(state$cfg$K_range), " and ",
                                max(state$cfg$K_range), "."), type = "warning")
        return()
      }
      res = wise_try(withProgress(message = "Refitting in every replicate", value = 0.3,
        use_count(state$cfg, state$design_dat, state$item_frame, state$search,
                  state$search_key, K)), "Using this count")
      if (wise_failed(res)) return()
      clear_from(1.5, "the count changed on card 1")
      state$dimension <- K
      state$model <- res$model
      state$model_key <- res$key
      state$model_dat <- res$dat
      state$measure <- res$measure
      log_decision("dimension", paste0("Number of groups: ", K),
        decision = paste0("The analyst chose ", K, " groups, before any ",
                          "interpretation of the evidence was offered."),
        evidence = log_table(state$search$stats))
      open_card("c2")
    })

    output$bic <- renderPlot({ req(state$search); plot_bic(state$search$stats) },
                             bg = "white", res = 120)
    output$stats <- renderTable({
      req(state$search)
      state$search$stats |> mutate(across(where(is.logical), as.character),
                                   flag = coalesce(flag, ""))
    }, width = "100%")

    # The reading comes after the choice, and only with a key.
    output$search_read <- renderUI({
      req(state$dimension, keyed())
      tagList(help_box("search_reading"),
              actionButton(ns("read_search"), "What does the evidence say?"),
              if (!is.null(state$search_reading))
                advice_box(tags$p(state$search_reading$reading)))
    })

    observeEvent(input$read_search, {
      res = try(withProgress(message = "Reading", value = 0.5, llm_write(
        prompt_search_narration(state$search$stats, state$dimension, state$context %||% ""),
        "reading")), silent = TRUE)
      if (!wise_failed(res)) state$search_reading <- res
    })

    # ---- card 2: items ------------------------------------------------------

    output$items_plot <- renderPlot({
      req(state$measure$profile, state$model)
      ord = state$model$diag$discrimination$item
      plot_profiles_ci(dplyr::mutate(state$measure$profile, item = factor(item, levels = ord)),
                       title = "Items in order of how far they separate the segments")
    }, bg = "white", res = 120)

    output$items_ui <- renderUI({
      req(state$model, state$measure)
      r = item_ranks(state$model$diag)
      used = iteration_count()
      tagList(
        tags$h6("How far each item separates the segments"),
        tags$ul(class = "small", purrr::map(r$items, tags$li)),
        tags$h6("Pairs the segments account for least well"),
        tags$ul(class = "small", purrr::map(r$pairs, tags$li)),
        tags$hr(),
        help_box("refit"),
        checkboxGroupInput(ns("keep_items"), "Items", choices = state$cfg$items,
                           selected = state$cfg$items, inline = TRUE),
        if (used < MAX_REFITS)
          tagList(textInput(ns("why"), "Why remove them (one line, logged)", width = "100%"),
                  actionButton(ns("refit"), "Refit"))
        else tags$p(class = "text-muted", "The one round of removal has been used."),
        actionButton(ns("keep"), "Keep these items", class = "btn-primary"))
    })

    observeEvent(input$refit, {
      req(state$model, iteration_count() < MAX_REFITS)
      drop = setdiff(state$cfg$items, input$keep_items)
      why = trimws(input$why %||% "")
      if (!length(drop) || !nzchar(why)) {
        showNotification("Untick at least one item and give a one-line reason.",
                         type = "warning")
        return()
      }
      fr = state$item_frame
      item_map = rlang::set_names(fr$dictionary$variable, fr$dictionary$item)
      new_fr = wise_try(build_item_frame(state$raw, item_map[setdiff(fr$items, drop)],
                                         na_codes = state$na_codes %||% numeric(0),
                                         complete_cases = isTRUE(state$cfg$complete_cases)),
                        "Rebuilding the battery")
      if (wise_failed(new_fr)) return()
      log_decision("iterations",
                   paste0("Round ", iteration_count() + 1, ": removed ", paste(drop, collapse = ", ")),
                   decision = why, evidence = log_table(state$model$diag$discrimination))
      clear_from(1, "the items changed on card 2")
      cl = state$ws_cleared %||% list()
      cl$c1 = "the items changed on card 2"
      state$ws_cleared <- cl
      state$item_frame <- new_fr
      state$item_summary <- item_summary(new_fr)
      state$cfg <- build_cfg(state)
      write_cfg(state$cfg, wise_path("output", "cfg.R"))
      open_card("c1")
    })

    observeEvent(input$keep, {
      req(state$model)
      if (length(setdiff(state$cfg$items, input$keep_items))) {
        showNotification("Some items are unticked. Tick them all to keep them, or press Refit.",
                         type = "warning")
        return()
      }
      state$items_decided <- TRUE
      state$model_accepted <- TRUE
      log_decision("dimension", "Model accepted",
        decision = paste0(state$dimension, " groups accepted after ", iteration_count(),
                          " round(s) of item removal."),
        evidence = log_table(state$model$diag$discrimination))
      open_card("c3")
    })

    output$items_ev <- renderUI({
      req(state$model, state$measure)
      d = state$model$diag
      tagList(
        help_box("diagnostics"),
        tags$p(tags$strong("Separation: "), round(d$entropy, 3)),
        plotOutput(ns("disc_plot"), height = "320px"),
        ws_table(dplyr::select(d$discrimination, -dplyr::any_of("flag"))),
        tags$h6("Residual pairs"), ws_table(d$bvr),
        help_box("level_pattern"), ws_table(d$ratio),
        help_box("measurement_variance"),
        tags$p(class = "text-muted", "From ", state$measure$replicates, " replicates, one refit each."),
        ws_table(transmute(state$measure$shares, Group = group, Share = share, SE = se,
                           `95% interval` = paste0("[", lo, ", ", hi, "]"))),
        if (keyed()) tagList(actionButton(ns("read_diag"), "What do these say?"),
                             if (!is.null(state$diag_reading))
                               advice_box(tags$p(state$diag_reading$reading))))
    })

    output$disc_plot <- renderPlot({
      req(state$model$diag$discrimination)
      plot_discrimination(state$model$diag$discrimination)
    }, bg = "white", res = 120)

    observeEvent(input$read_diag, {
      res = try(withProgress(message = "Reading", value = 0.5, llm_write(
        prompt_diagnostics(state$model$diag, state$dimension, state$context %||% ""),
        "reading")), silent = TRUE)
      if (!wise_failed(res)) state$diag_reading <- res
    })

    # ---- card 3: names ------------------------------------------------------

    # Saved names written for this model come back when the count is used.
    observeEvent(state$model_key, {
      saved = try(read_labels(state$model_key, length(state$model$fit$pi)), silent = TRUE)
      if (inherits(saved, "try-error") || is.null(saved)) return()
      state$labels <- select(saved, target, Label, Description)
      state$labels_drafted <- state$labels
      state$labels_source <- saved$source[1] %||% "drafted"
    })

    output$names_plot <- renderPlot({
      req(state$measure$profile)
      plot_profiles_ci(state$measure$profile, labels = labs())
    }, bg = "white", res = 120)

    output$names_ui <- renderUI({
      req(state$items_decided, state$measure)
      lab = state$labels %||% tibble(target = as.character(seq_along(state$model$fit$pi)),
                                     Label = paste("Group", target), Description = "")
      sh = state$measure$shares
      st = list(cfg = state$cfg, item_frame = state$item_frame, model = state$model,
                measure = state$measure)
      tagList(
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
        actionButton(ns("accept"), "Accept the names", class = "btn-primary"))
    })

    observeEvent(input$draft, {
      res = wise_try(withProgress(message = "Drafting", value = 0, {
        n = length(state$model$fit$pi)
        resolve_collisions(draft_labels(state, function(k) incProgress(1 / n, detail = k)))
      }), "Drafting the names")
      if (wise_failed(res)) return()
      state$labels <- res$labels
      state$labels_drafted <- res$labels
      state$labels_source <- "drafted"
      write_labels(res$labels, state$model_key, edited = FALSE, source = "drafted")
    })

    observeEvent(input$accept, {
      req(state$measure, state$items_decided)
      n = length(state$model$fit$pi)
      edited = tibble(target = as.character(seq_len(n)),
                      Label = purrr::map_chr(seq_len(n), function(i) trimws(input[[paste0("lab_", i)]] %||% "")),
                      Description = purrr::map_chr(seq_len(n), function(i) input[[paste0("desc_", i)]] %||% ""))
      if (!all(nzchar(edited$Label)) || anyDuplicated(edited$Label)) {
        showNotification("Every segment needs a name, and no two the same.", type = "warning")
        return()
      }
      src = if (is.null(state$labels_drafted)) "analyst" else state$labels_source %||% "drafted"
      changed = src == "analyst" || !identical(edited$Label, state$labels_drafted$Label) ||
                !identical(edited$Description, state$labels_drafted$Description)
      state$labels <- edited
      state$labels_source <- src
      state$labels_edited <- changed
      write_labels(edited, state$model_key, edited = changed, source = src)
      log_decision("labels", "Names settled",
        decision = if (src == "analyst") "The analyst wrote the names; none were drafted."
          else if (changed) "The analyst edited the drafted names."
          else "The analyst accepted every drafted name unchanged.",
        evidence = log_table(edited))

      # Scoring has no screen of its own. Names change nothing computed, so a
      #   renaming keeps the scores and the domains already estimated.
      if (is.null(state$scored)) {
        res = wise_try(withProgress(message = "Scoring", value = 0.5, score_all(state)),
                       "Scoring respondents")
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
          evidence = log_table(res$coverage))
      }
      open_card("c4")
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
        plotOutput(ns("quality_plot"), height = "280px"),
        ws_table(state$quality))
    })

    output$quality_plot <- renderPlot({ req(state$quality); plot_assignment_quality(state$quality) },
                                      bg = "white", res = 120)

    # ---- card 4: compare groups ---------------------------------------------

    na <- function() as.numeric(state$na_codes %||% numeric(0))
    wts <- function() state$design_dat[[state$cfg$weight]]

    output$add_ui <- renderUI({
      req(state$scored, state$codebook)
      cb = dplyr::filter(state$codebook, !variable %in% c(names(state$scored), names(state$domains)))
      tagList(
        selectizeInput(ns("var"), "Variable to compare by", width = "100%",
                       choices = rlang::set_names(cb$variable, paste0(cb$variable, " — ",
                                                                      dplyr::coalesce(cb$label, ""))),
                       options = list(placeholder = "Any variable in the file")),
        help_box("hypothesis"),
        textInput(ns("hyp"), "Hypothesis", width = "100%"),
        actionButton(ns("add"), "Add"))
    })

    observeEvent(input$add, {
      req(state$scored, nzchar(input$var %||% ""))
      hyp = trimws(input$hyp %||% "")
      if (!nzchar(hyp)) {
        showNotification("Write the hypothesis first; it is logged.", type = "warning")
        return()
      }
      v = input$var
      x = state$raw[[v]]
      label = attr(x, "label", exact = TRUE) %||% v
      vt = value_table(x, wts(), na())
      state$domains_examined <- (state$domains_examined %||% 0L) + 1L
      state$domain_draft <- list(variable = v, label = label, hypothesis = hyp, values = vt,
                                 cut = sum(!vt$nonresponse) > 30, proposed = FALSE, failed = NULL)
      log_decision("recodes", paste0("Hypothesis for ", v), decision = hyp)
    })

    output$recode_ui <- renderUI({
      d = state$domain_draft
      req(d)
      sub = dplyr::filter(d$values, !nonresponse)
      tagList(
        tags$hr(),
        tags$h6(d$variable, " — ", d$label),
        tags$p(class = "small", tags$em("Hypothesis: "), d$hypothesis),
        div(style = "max-height: 240px; overflow-y: auto;", ws_table(transmute(d$values,
          Value = value, Interviews = n, `Weighted share` = sprintf("%.1f%%", 100 * weighted),
          Nonresponse = if_else(nonresponse, "yes", "")))),
        textInput(ns("dom_label"), "Name in the report", value = d$label, width = "100%"),
        help_box("recode"),
        if (d$cut) tagList(
          textInput(ns("breaks"), "Cut points", placeholder = "-Inf, 29, 44, 59, Inf", width = "100%"),
          textInput(ns("bands"), "Band names", placeholder = "one fewer than cut points", width = "100%"))
        else tagList(
          checkboxInput(ns("ordered"), "The values are in order: merge only neighbours"),
          purrr::map(seq_len(nrow(sub)), function(i)
            textInput(ns(paste0("map_", i)), sub$value[i], value = sub$value[i], width = "100%")),
          if (keyed()) actionButton(ns("suggest"), "Suggest groupings")),
        if (length(d$failed))
          warn_box(tags$strong("Could not recode this."), " The suggestion failed the checks ",
                   "twice; the boxes are as you left them.", tags$ul(purrr::map(d$failed, tags$li))),
        actionButton(ns("check"), "Check the recode", class = "btn-primary"))
    })

    # The map in the boxes, as check_map() reads it.
    current_map <- function() {
      d = state$domain_draft
      sub = dplyr::filter(d$values, !nonresponse)
      if (d$cut) {
        brk = suppressWarnings(as.numeric(trimws(strsplit(input$breaks %||% "", ",")[[1]])))
        bands = trimws(strsplit(input$bands %||% "", ",")[[1]])
        if (length(brk) < 2 || anyNA(brk) || length(bands) != length(brk) - 1)
          return(rlang::set_names(rep("", nrow(sub)), sub$value))
        return(cut_map(state$raw[[d$variable]], brk, bands, na()))
      }
      rlang::set_names(purrr::map_chr(seq_len(nrow(sub)), function(i)
        input[[paste0("map_", i)]] %||% ""), sub$value)
    }

    run_check <- function(map) {
      d = state$domain_draft
      rep_w = weights(state$score_design$rep_des, type = "analysis") * state$score_design$keep
      check_map(map, state$raw[[d$variable]], na(), wts(), rep_w,
                ordered = d$cut || isTRUE(input$ordered))
    }

    # One call, and if the map fails the checks, one more with the failures.
    #   A second failure leaves the boxes for the analyst.
    observeEvent(input$suggest, {
      d = state$domain_draft
      req(d, !d$cut)
      sub = dplyr::filter(d$values, !nonresponse)
      ask = function(failures) {
        res = llm_json(prompt_demo_grouping(d$variable, d$label, sub, state$context %||% "",
                                            isTRUE(input$ordered), failures),
                       role = "pm", system_prompt = ai_persona(),
                       validate = validate_fields("groups"))
        rlang::set_names(purrr::map_chr(res$groups, function(g) as.character(g$group %||% "")),
                         purrr::map_chr(res$groups, function(g) as.character(g$source %||% "")))
      }
      res = try(withProgress(message = "Asking", value = 0.4, {
        m = ask(NULL)
        f = run_check(m)
        if (length(f)) { m = ask(f); f = run_check(m) }
        list(map = m, failed = f)
      }), silent = TRUE)
      if (wise_failed(res)) return()
      d$failed = res$failed
      if (!length(res$failed)) {
        d$proposed = TRUE
        walk(seq_len(nrow(sub)), function(i)
          updateTextInput(session, paste0("map_", i), value = unname(res$map[sub$value[i]])))
      }
      state$domain_draft <- d
    })

    check_res <- reactiveVal(NULL)
    observeEvent(state$domain_draft, check_res(NULL), ignoreNULL = FALSE)

    observeEvent(input$check, {
      req(state$domain_draft)
      map = current_map()
      check_res(list(map = map, failed = run_check(map)))
    })

    output$check_ui <- renderUI({
      r = check_res()
      req(r, state$domain_draft)
      if (length(r$failed))
        return(warn_box(tags$strong("The recode fails these checks:"),
                        tags$ul(purrr::map(r$failed, tags$li))))
      d = state$domain_draft
      after = dplyr::filter(d$values, !nonresponse) |>
        dplyr::mutate(Becomes = unname(r$map[value]))
      tagList(
        tags$h6("Before and after"),
        ws_table(transmute(after, Value = value, Interviews = n,
                           `Weighted share` = sprintf("%.1f%%", 100 * weighted), Becomes)),
        if (any(d$values$nonresponse))
          tags$p(class = "small text-muted", "Nonresponse values become ", NOT_STATED, "."),
        actionButton(ns("apply"), "Apply", class = "btn-success"))
    })

    observeEvent(input$apply, {
      r = check_res(); d = state$domain_draft
      req(r, d, !length(r$failed))
      v = d$variable
      label = trimws(input$dom_label %||% "")
      if (!nzchar(label)) label = d$label
      spec = rlang::set_names(list(list(source = v, kind = "map", map = r$map, label = label)), v)
      res = wise_try(withProgress(message = "Estimating", value = 0, {
        x = build_demo_frame(state$raw, spec, na())[[v]]
        out = estimate_domain(state$scored, state$score_design, x, v, state$dimension,
                              state$cfg$weight, function(what) incProgress(1 / 4, detail = what))
        c(out, list(label = label, hypothesis = d$hypothesis, levels = levels(x),
                    map = r$map, proposed_by = if (d$proposed) "model, approved by the analyst"
                                              else "analyst",
                    audit = recode_audit(state$raw, tibble::tibble(!!v := x), spec)))
      }), "Estimating this domain")
      if (wise_failed(res)) return()
      doms = state$domains %||% list()
      doms[[v]] = res
      state$domains <- doms
      state$domain_draft <- NULL
      log_decision("recodes", paste0("Domain added: ", label, " (", v, ")"),
                   decision = paste0("Hypothesis: ", d$hypothesis, " Recode proposed by the ",
                                     res$proposed_by, "."),
                   evidence = log_table(res$audit))
    })

    read_one <- function(v) {
      res = try(read_domain(state, v), silent = TRUE)
      if (wise_failed(res, paste0(v, ": "))) return()
      reads = state$domain_reads %||% list()
      reads[[v]] = res
      state$domain_reads <- reads
    }
    observeEvent(input$read_dom, read_one(input$read_dom))

    observeEvent(input$remove_dom, {
      v = input$remove_dom
      doms = state$domains
      doms[[v]] = NULL
      state$domains <- doms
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
              plot_domain(e$dom, v, labs(), e$levels, estimator_label = dw$estimator_label),
              6.4, plot_domain_height(e$dom, v, labs(), e$levels))),
            tags$h6("Pairs R found to differ"),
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
      est = cfg_design_words(state)$estimator
      tagList(
        help_box("domains"), help_box("invariance"), help_box("estimator_gap"),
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
        help_box("resolved"),
        tags$p(class = "small text-muted", state$domains_examined %||% 0L,
               " domain(s) examined this session, including any removed."))
    })
  })
}

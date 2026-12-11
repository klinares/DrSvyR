# ui_workspace.R for DrSvyR
# Screen 5: the workspace. A status strip, the chat on the left, then four
#   cards -- how many segments, items, names, compare groups -- one open at a
#   time, each locked until the one before it is decided.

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
#   drafted from: the summary, what it does not answer, and each domain's
#   reading.
prose_items <- function(state) {
  item = function(key, heading, text, evidence)
    if (nzchar(text %||% "")) list(list(key = key, heading = heading, text = text,
                                        evidence = evidence))
  doms = purrr::imap(state$domain_reads %||% list(), function(r, v) c(
    item(paste0(v, "|finding"), aux_heading(state, v), r$finding, r$evidence),
    item(paste0(v, "|caution"), paste0(aux_heading(state, v), ": what the design changed"),
         r$caution, r$evidence)))
  c(item("summary", "Summary", state$report_summary, state$report_evidence),
    item("not_answered", "What this does not answer", state$report_not_answered,
         state$report_evidence),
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

# ---- the chat's facts, decisions and routing --------------------------------

# Up to three questions per card. Fixed text: nothing is sent until one is pressed.
CHAT_SUGGESTED <- list(
  c1 = c("What do these facts say about each count?", "Which count should I use?",
         "Why are intervals given only for the count I use?"),
  c2 = c("Which items separate the segments most?", "What do the residual pairs mean?",
         "What does the level against pattern ratio say?"),
  c3 = c("Draft a name for the first segment.", "What sets each segment apart?",
         "Draft a description of the second segment."),
  c4 = c("What does this comparison show?", "Propose a grouping of these values.",
         "Why can a difference be tested on another estimator?"))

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

# "name:2" -> list(what = "name", k = 2).
chat_target <- function(target) {
  t = tolower(trimws(as.character(target %||% "")[1]))
  list(what = sub(":.*$", "", t), k = suppressWarnings(as.integer(sub("^[^:]*:?", "", t))))
}

# A recode reply's map as check_map() reads it: value -> group, NA excluded.
chat_map <- function(map)
  rlang::set_names(purrr::map_chr(map %||% list(), function(g)
    if (!length(g) || is.na(g[1])) NA_character_ else as.character(g[1])), names(map))

# What R does with a checked reply before it is shown. A point to a locked
#   card, a draft for something not on screen, or a recode outside the recode
#   step is shown as an explanation. Nothing here changes state.
chat_route <- function(rep, unlocked, recode_step = FALSE, n_seg = 0L, domain = NULL) {
  plain = list(type = "explain", text = rep$text, flagged = rep$flagged)
  if (rep$type == "point") {
    k = paste0("c", gsub("\\D", "", paste(rep$card, collapse = "")))
    return(if (isTRUE(unlocked[k])) utils::modifyList(rep, list(card = k)) else plain)
  }
  t = chat_target(rep$target)
  if (rep$type == "draft" && !((t$what %in% c("name", "description") && isTRUE(t$k %in% seq_len(n_seg))) ||
                                (t$what == "reading" && length(domain) > 0)))
    return(plain)
  if (rep$type == "recode" && !recode_step) return(plain)
  rep
}

chat_bubble <- function(m)
  div(class = paste("ws-msg", m$role), if (m$role == "you") tags$strong("You: "), m$text,
      if (isTRUE(m$flagged)) div(class = "small text-danger", "Contains figures that could not be checked."),
      if (!is.null(m$note)) div(class = "small text-muted", m$note))

# ---- the page ---------------------------------------------------------------

# The Workspace's own chat, beside its four cards on the Segments tab (the
#   shared chat is docked on the right). Same module as the cards, so its ids
#   are the Workspace's.
mod_workspace_chat_ui <- function(id) {
  ns <- NS(id)
  div(class = "ws-chat", id = ns("chat"),
      tags$strong(class = "ws-chat-title", "Ask the methodologist"),
      tags$p(class = "small text-muted mt-1", "It explains, points and drafts. It decides nothing ",
             "and computes nothing. It answers about the open Workspace card."),
      uiOutput(ns("chat_log")), uiOutput(ns("chat_draft_ui")), uiOutput(ns("chat_suggest")),
      textAreaInput(ns("chat_msg"), NULL, rows = 2, width = "100%", placeholder = "Ask about the open card"),
      actionButton(ns("chat_send"), "Send", class = "btn-sm btn-primary"))
}

mod_workspace_ui <- function(id) {
  ns <- NS(id)
  tagList(
    # point marks the rows of the card it opens that start with the given text;
    #   open scrolls to a card and opens its details; a click on a card makes it
    #   the one the chat answers about (input$cards).
    tags$script(HTML(paste0("Shiny.addCustomMessageHandler('ws-mark', function(m) {
      document.querySelectorAll('.ws-mark').forEach(function(e) { e.classList.remove('ws-mark'); });
      var c = document.getElementById('", ns("card_"), "' + m.card);
      if (c) c.querySelectorAll('tr, li').forEach(function(e) {
        if (e.textContent.trim().toLowerCase().indexOf(m.row.toLowerCase()) === 0) e.classList.add('ws-mark'); });
    });
    Shiny.addCustomMessageHandler('ws-open', function(m) {
      var c = document.getElementById('", ns("card_"), "' + m.card);
      if (!c) return;
      c.querySelectorAll('details.app-card-more').forEach(function(d) { d.open = true; });
      c.scrollIntoView({behavior: 'smooth', block: 'start'});
    });
    document.addEventListener('mousedown', function(ev) {
      var c = ev.target.closest('.ws-card');
      if (c) Shiny.setInputValue('", ns("cards"), "', c.dataset.card);
    });"))),
    uiOutput(ns("gate")),
    div(class = "ws-strip",
        uiOutput(ns("strip"), inline = TRUE),
        div(class = "ms-auto", uiOutput(ns("download"), inline = TRUE))),
    bslib::layout_columns(
      col_widths = c(8, 4),
      div(class = "ws-cards", purrr::map(names(WS_CARDS), function(k)
        div(id = ns(paste0("card_", k)), class = "ws-card", `data-card` = k, uiOutput(ns(paste0("card_ui_", k)))))),
      # The Workspace's own chat, on these four cards until Part B moves them
      #   to the shared chat docked on the right.
      bslib::card(class = "ws-old-chat", mod_workspace_chat_ui(id))))
}

# Each card's body, as the accordion panel held it: the outputs the server fills.
ws_card_body <- function(ns, k) switch(k,
  c1 = ws_card(uiOutput(ns("note_c1")), hover_plot(ns("sizes"), "320px"),
               tagList(uiOutput(ns("fit_ui")), uiOutput(ns("facts_ui")), uiOutput(ns("use_ui"))),
               tagList(hover_plot(ns("bic"), "300px"), tableOutput(ns("stats")))),
  c2 = ws_card(uiOutput(ns("note_c2")), hover_plot(ns("items_plot"), "420px"), uiOutput(ns("items_ui")),
               uiOutput(ns("items_ev"))),
  c3 = ws_card(uiOutput(ns("note_c3")), hover_plot(ns("names_plot"), "420px"), uiOutput(ns("names_ui")),
               uiOutput(ns("names_ev"))),
  c4 = ws_card(uiOutput(ns("note_c4")), uiOutput(ns("dom_list")),
               tagList(uiOutput(ns("add_ui")), uiOutput(ns("recode_ui")), uiOutput(ns("check_ui"))),
               uiOutput(ns("dom_ev"))))

mod_workspace_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    calls0 <- .llm_state$calls   # the counter is per process; this session's share
    keyed <- reactive({ state$key_ok; llm_key_available() })
    labs <- reactive(state$labels$Label %||% paste("Group", seq_along(state$model$fit$pi)))

    output$gate <- renderUI({
      if (is.null(state$cfg))
        tags$p(class = "text-muted", "Confirm the design and the battery above first; the four cards follow.")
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
        state$search <- NULL; state$search_key <- NULL
      }
      if (step <= 1.5) {
        state$dimension <- NULL; state$model <- NULL; state$model_key <- NULL
        state$model_dat <- NULL; state$measure <- NULL; state$model_accepted <- NULL
      }
      state$items_decided <- NULL
      state$labels <- NULL; state$labels_drafted <- NULL
      state$labels_edited <- NULL; state$labels_source <- NULL
      state$scored <- NULL; state$score_design <- NULL; state$coverage <- NULL
      state$quality <- NULL; state$shares <- NULL; state$domains <- NULL
      state$domain_reads <- NULL; state$domain_draft <- NULL
      state$report_summary <- NULL; state$report_not_answered <- NULL; chat_draft(NULL)
      cl = isolate(state$ws_cleared) %||% list()
      cl[gone] = why
      state$ws_cleared <- cl
    }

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

    # A card's state: waiting until the configuration is written and the card
    #   before is decided; confirmed once decided (card 4 stays open, since
    #   domains are added one after another); stale when it was cleared.
    state_of <- function(i) {
      d = decided(); k = names(WS_CARDS)[i]
      if (is.null(state$cfg) || (i > 1 && !d[[i - 1]])) "waiting"
      else if (d[[i]] && k != "c4") "confirmed"
      else if (!is.null(state$ws_cleared[[k]]) && !d[[i]]) "stale"
      else "open"
    }

    # Redrawn only when the card's state or summary line changes: a redraw
    #   recreates the outputs inside it.
    purrr::walk(seq_along(WS_CARDS), function(i) {
      k = names(WS_CARDS)[i]
      key = settled(function() list(state = state_of(i), summary = summary_of(i)))
      output[[paste0("card_ui_", k)]] <- renderUI({
        x = key()
        app_card(WS_CARDS[[k]], x$summary, if (x$state != "waiting") ws_card_body(ns, k), x$state)
      })
    })

    purrr::walk(names(WS_CARDS), function(k) output[[paste0("note_", k)]] <- renderUI({
      why = state$ws_cleared[[k]]
      if (!is.null(why) && !decided()[[k]])
        warn_box(tags$strong("Cleared."), " This card was emptied because ", why, ".")
    }))

    # The card the chat answers about: the one last clicked, if it is open,
    #   else the first card not yet decided.
    unlocked <- function() rlang::set_names(!is.null(state$cfg) & cumprod(c(TRUE, decided()[1:3])) == 1,
                                            names(WS_CARDS))
    focus <- reactive({
      k = input$cards[1] %||% ""
      if (isTRUE(unlocked()[k])) return(k)
      open = names(WS_CARDS)[unlocked() & !decided()]
      if (length(open)) open[1] else if (is.null(state$cfg)) "c1" else "c4"
    })
    open_card <- function(k) session$sendCustomMessage("ws-open", list(card = k))

    # ---- the chat -------------------------------------------------------------
    # One call per message, never automatic: opening a card sends nothing. A
    #   reply is checked JSON; a draft or a recode changes nothing until the
    #   analyst presses a button, and no reply can press one.
    chat_log <- reactiveVal(list())
    chat_draft <- reactiveVal(NULL)
    open_dom <- function() intersect(input$doms[1], names(state$domains))

    output$chat_log <- renderUI({
      if (!keyed()) return(tags$p(class = "small text-muted", "The chat needs a key: paste one on ",
                                  "Start here. Everything else works without one."))
      purrr::map(chat_log(), chat_bubble)
    })

    output$chat_suggest <- renderUI({
      q = CHAT_SUGGESTED[[focus()]]
      req(keyed(), q)
      div(class = "d-flex flex-column gap-1 my-2", purrr::imap(q, function(s, i)
        row_button("chat_pick", i, s, "btn-sm btn-outline-secondary text-start")))
    })

    chat_send <- function(msg) {
      msg = trimws(msg %||% "")
      if (!nzchar(msg)) return()
      if (!keyed()) return(showNotification("The chat needs a key.", type = "warning"))
      card = focus()
      facts = card_facts(state, card, open_dom())
      dec = chat_decisions(state)
      evidence = paste(facts, dec)
      prev = utils::tail(chat_log(), 2)
      prompt = ws_chat_prompt(facts, dec, if (length(prev) == 2)
        paste0("Analyst: ", prev[[1]]$text, "\nYou: ", prev[[2]]$text), msg)
      d = state$domain_draft
      rep = withProgress(message = "Asking", value = 0.5, ws_chat_reply(prompt, evidence))
      rep = chat_route(rep, unlocked(), card == "c4" && !is.null(d) && !d$cut,
                       if (isTRUE(state$items_decided)) length(state$model$fit$pi) else 0L, open_dom())
      if (rep$type == "recode") rep = chat_recode(rep, prompt, evidence)
      if (rep$type == "point") {
        open_card(rep$card)
        if (nzchar(rep$row %||% ""))
          session$sendCustomMessage("ws-mark", list(card = rep$card, row = as.character(rep$row)[1]))
      }
      if (rep$type == "draft")
        chat_draft(c(rep, list(editing = FALSE, domain = open_dom(), evidence = evidence)))
      chat_log(c(chat_log(), list(list(role = "you", text = msg), c(list(role = "chat"), rep))))
    }
    observeEvent(input$chat_send, {
      chat_send(input$chat_msg)
      updateTextAreaInput(session, "chat_msg", value = "")
    })
    observeEvent(input$chat_pick,
                 chat_send(CHAT_SUGGESTED[[focus()]][as.integer(input$chat_pick)]))

    # A proposed map goes through check_map(); if it fails, one more call with
    #   the failures, then cannot. A passing map fills the boxes and no more.
    chat_recode <- function(rep, prompt, evidence) {
      f = run_check(chat_map(rep$map))
      if (length(f)) {
        rep2 = ws_chat_reply(paste0(prompt, "\n\nYOUR MAP FAILED THESE CHECKS\n", paste(f, collapse = "\n")),
                          evidence)
        if (identical(rep2$type, "recode")) { rep = rep2; f = run_check(chat_map(rep$map)) }
      }
      if (length(f)) return(list(type = "cannot", text = paste(
        "The proposed recode failed the checks twice:", paste(f, collapse = "; "))))
      d = state$domain_draft
      d$filled = chat_map(rep$map); d$proposed = TRUE; d$failed = NULL
      state$domain_draft <- d
      c(rep, list(note = "The boxes on card 4 are filled. Press Check the recode, then Apply."))
    }

    output$chat_draft_ui <- renderUI({
      dr = chat_draft()
      req(dr)
      t = chat_target(dr$target)
      div(class = "ws-msg chat", tags$strong(switch(t$what, name = paste("Name of segment", t$k),
                                                  description = paste("Description of segment", t$k),
                                                  paste("Reading of", dr$domain)), " (draft)"),
          if (dr$editing) textAreaInput(ns("draft_value"), NULL, dr$value, rows = 3, width = "100%")
          else tags$p(class = "mb-1", dr$value),
          actionButton(ns("draft_accept"), "Accept", class = "btn-sm btn-success"),
          if (!dr$editing) actionButton(ns("draft_edit"), "Edit", class = "btn-sm"))
    })
    observeEvent(input$draft_edit, chat_draft(utils::modifyList(chat_draft(), list(editing = TRUE))))

    # Accept is the analyst's: only now does the draft reach a box or a reading.
    observeEvent(input$draft_accept, {
      dr = chat_draft()
      req(dr)
      val = trimws(if (dr$editing) input$draft_value %||% dr$value else dr$value)
      t = chat_target(dr$target)
      if (t$what == "reading") {
        req(dr$domain %in% names(state$domains))
        reads = state$domain_reads %||% list()
        reads[[dr$domain]] = list(finding = val, caution = reads[[dr$domain]]$caution %||% "",
                                  evidence = dr$evidence)
        state$domain_reads <- reads
        state$prose_reviewed <- purrr::list_modify(state$prose_reviewed %||% list(),
                                                   !!paste0(dr$domain, "|finding") := FALSE)
      } else {
        n = length(state$model$fit$pi)
        req(isTRUE(state$items_decided), t$k <= n)
        cur = function(id, col, i) input[[paste0(id, i)]] %||% state$labels[[col]][i] %||% ""
        lab = tibble(target = as.character(seq_len(n)),
                     Label = purrr::map_chr(seq_len(n), function(i) cur("lab_", "Label", i)),
                     Description = purrr::map_chr(seq_len(n), function(i) cur("desc_", "Description", i)))
        lab[[if (t$what == "name") "Label" else "Description"]][t$k] = val
        state$labels <- lab
      }
      log_decision(if (t$what == "reading") "recodes" else "labels",
                   paste0("Chat draft accepted (", dr$target, ")"),
                   decision = paste0(if (dr$editing) "Edited by the analyst: " else "Unchanged: ", val))
      chat_draft(NULL)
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

    output$download <- renderUI(
      actionButton(ns("review"), "Download report", class = paste(
        "btn-sm", if (decided()[["c3"]]) "btn-success" else "btn-secondary disabled")))

    # The one thing that leaves the session. Download opens a review of every
    #   paragraph a model drafted: with a key, any domain not read yet is read
    #   and the summary written first (the same calls as before), then each
    #   paragraph is shown, editable, and number-checked when saved. What the
    #   analyst has not confirmed is marked in the report.
    draft_prose <- function() {
      if (!keyed() || !length(state$domains)) return()
      withProgress(message = "Reading the domains", value = 0.2,
                   walk(setdiff(names(state$domains), names(state$domain_reads)), read_one))
      doms = sort(names(state$domain_reads))
      if (!is.null(state$report_summary) && identical(state$report_summary_for, doms)) return()
      prompt = prompt_report_summary(state)
      s = try(withProgress(message = "Writing the summary", value = 0.6,
                           llm_write(prompt, c("summary", "not_answered"))), silent = TRUE)
      if (wise_failed(s, "Summary skipped: ")) return()
      state$report_summary <- s$summary
      state$report_not_answered <- s$not_answered
      state$report_evidence <- paste(ai_reflexes_prompt(), prompt)
      state$report_summary_for <- doms
      state$prose_reviewed <- purrr::list_modify(state$prose_reviewed %||% list(),
                                                 summary = FALSE, not_answered = FALSE)
    }

    prose_checks <- reactiveVal(NULL)

    observeEvent(input$review, {
      req(state$scored)
      draft_prose()
      items = prose_items(state)
      prose_checks(NULL)
      showModal(modalDialog(
        title = "Review the drafted prose", size = "l", easyClose = TRUE,
        if (!length(items))
          tags$p("Nothing in this report was drafted by AI. Every table and figure is in it.")
        else tagList(
          tags$p(class = "small", "Each paragraph was drafted by AI. Edit it if it needs it ",
                 "and tick Reviewed. R checks every number in it against the figures it ",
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
        req(state$scored)
        save_prose()
        path = build_report_html(state, state$report_summary, state$report_not_answered,
                                 APP_CLASSIFICATION)
        n_rev = sum(unlist(state$prose_reviewed %||% list()))
        log_decision("labels", "Report downloaded",
                     decision = paste0(length(state$domains), " domain(s) in the report; ",
                                       length(prose_items(state)), " drafted paragraph(s), ",
                                       n_rev, " reviewed by the analyst."))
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
        evidence = md_table(state$search$stats))
      open_card("c2")
    })

    hover_chart("bic", reactive({ req(state$search); plot_bic(state$search$stats) }), function(r)
      sprintf("%s at %s segments: %s", r$criterion, r$K, format(round(r$value), big.mark = ",")))
    output$stats <- renderTable({
      req(state$search)
      state$search$stats |> mutate(across(where(is.logical), as.character),
                                   flag = coalesce(flag, ""))
    }, width = "100%")

    # ---- card 2: items ------------------------------------------------------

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
                   decision = why, evidence = md_table(state$model$diag$discrimination))
      state$item_drops <- dplyr::bind_rows(state$item_drops, tibble(
        items = paste(drop, collapse = ", "), reason = why, count_before = state$dimension))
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
        evidence = md_table(state$model$diag$discrimination))
      open_card("c3")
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

    # Saved names written for this model come back when the count is used.
    observeEvent(state$model_key, {
      saved = try(read_labels(state$model_key, length(state$model$fit$pi)), silent = TRUE)
      if (inherits(saved, "try-error") || is.null(saved)) return()
      state$labels <- select(saved, target, Label, Description)
      state$labels_drafted <- state$labels
      state$labels_source <- saved$source[1] %||% "drafted"
    })

    hover_chart("names_plot", reactive({
      req(state$measure$profile)
      plot_profiles_ci(state$measure$profile, labels = labs())
    }), profile_label)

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
        evidence = md_table(edited))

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
          evidence = md_table(res$coverage))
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
        hover_plot(ns("quality_plot"), "280px"),
        ws_table(state$quality))
    })

    hover_chart("quality_plot", reactive({ req(state$quality); plot_assignment_quality(state$quality, APP_PLOT_ACCENT) }),
                function(r) sprintf("%s items answered: certainty %.2f, %s respondents",
                                    r$n_items_answered, r$mean_certainty, format(r$n, big.mark = ",")))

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
          # A suggestion or a chat proposal that passed the checks fills the boxes.
          purrr::map(seq_len(nrow(sub)), function(i) {
            f = if (is.null(d$filled)) sub$value[i] else unname(d$filled[sub$value[i]])
            div(textInput(ns(paste0("map_", i)), sub$value[i], value = dplyr::coalesce(f, sub$value[i]),
                          width = "100%"),
                checkboxInput(ns(paste0("excl_", i)), "Exclude from this comparison", is.na(f)))
          }),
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
      # An excluded value is NA, never a blank box.
      rlang::set_names(purrr::map_chr(seq_len(nrow(sub)), function(i)
        if (isTRUE(input[[paste0("excl_", i)]])) NA_character_
        else input[[paste0("map_", i)]] %||% ""), sub$value)
    }

    run_check <- function(map) {
      d = state$domain_draft
      rep_w = weights(state$score_design$rep_des, type = "analysis") * state$score_design$keep
      check_map(map, state$raw[[d$variable]], na(), wts(), rep_w,
                ordered = d$cut || isTRUE(input$ordered), keep = state$score_design$keep)
    }

    # One call, and if the map fails the checks, one more with the failures.
    #   A second failure leaves the boxes for the analyst.
    observeEvent(input$suggest, {
      d = state$domain_draft
      req(d, !d$cut)
      sub = dplyr::filter(d$values, !nonresponse)
      ask = function(failures) {
        res = seg_llm_json(prompt_demo_grouping(d$variable, d$label, sub, state$context %||% "",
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
      if (!length(res$failed)) { d$proposed = TRUE; d$filled = res$map }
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
        dplyr::mutate(Becomes = dplyr::coalesce(unname(r$map[value]), "(excluded)"))
      ns_n = sum(d$values$n[d$values$nonresponse])
      tagList(
        tags$h6("Before and after"),
        ws_table(transmute(after, Value = value, Interviews = n,
                           `Weighted share` = sprintf("%.1f%%", 100 * weighted), Becomes)),
        if (ns_n > 0)
          tags$p(class = "small text-muted", "Nonresponse values become ", NOT_STATED, " (",
                 ns_n, " interviews). It is shown but not tested."),
        if (anyNA(r$map)) tags$p(class = "small text-muted", "Excluded respondents stay in the design, carried as missing on this variable."),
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
        c(out, list(label = label, hypothesis = d$hypothesis, levels = levels(x), cut = d$cut,
                    map = r$map, proposed_by = if (d$proposed) "model, approved by the analyst"
                                              else "analyst",
                    excluded = dplyr::filter(d$values, value %in% names(r$map)[is.na(r$map)]) |>
                      dplyr::select(value, n, weighted),
                    audit = recode_audit(state$raw, tibble::tibble(!!v := x), spec)))
      }), "Estimating this domain")
      if (wise_failed(res)) return()
      doms = state$domains %||% list()
      doms[[v]] = res
      state$domains <- doms
      state$domain_draft <- NULL
      log_decision("recodes", paste0("Domain added: ", label, " (", v, ")"),
                   decision = paste0("Hypothesis: ", d$hypothesis, " Recode proposed by the ",
                                     res$proposed_by, ".",
                                     if (nrow(res$excluded)) paste0(" Excluded from this comparison: ",
                                       paste0(res$excluded$value, " (", res$excluded$n, ")",
                                              collapse = ", "), ".")),
                   evidence = md_table(res$audit))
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
              screen_figure(plot_domain(e$dom, v, labs(), e$levels, estimator_label = dw$estimator_label)),
              6.4, plot_domain_height(e$dom, v, labs(), e$levels), bg = APP_PLOT_BG)),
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

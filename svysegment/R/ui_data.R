# ui_data.R for DrSvyR
# The setup cards on the Segments tab: the survey, the sample design and the
#   battery. Each decision is a field (R/fields_svysegment.R): the analyst's
#   own selectors and the chat both hand a value to field_set(), R checks it,
#   and the design and the battery wait for Confirm on their card. What the
#   Project, Design, Items and Review screens did once a value was chosen is
#   done here when it is applied: read the file, build the design, summarise
#   the battery, and write the configuration once the design and the battery
#   are both confirmed (Review held no setting of its own, so it is gone).

# The card's own selectors are in this module's namespace; the field buttons
#   are in "fields", which mod_fields_server() (shared) observes.
SETUP_FIELDS_NS <- "fields"

mod_setup_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("card_data")), uiOutput(ns("card_design")), uiOutput(ns("card_battery")))
}

# A reactive that changes only when its value does, so a card is redrawn when
#   its own fields change and not when any other field does (a redraw resets
#   the selectors on it).
settled <- function(expr) {
  rv = reactiveVal(NULL)
  observe({
    v = expr()
    if (!identical(v, isolate(rv()))) rv(v)
  })
  rv
}

# What a card shows depends on: its fields' slots, whether each is stale and
#   its needs met, and the card's state. The survey card holds the file and
#   the survey details, which wait for the file; it is open until then.
card_key <- function(state, card) {
  fs = purrr::keep(APP_FIELDS, function(f) identical(f$card, card))
  list(slots = purrr::map(fs, function(f) field_slot(state, f$id)),
       stale = purrr::map_lgl(fs, field_stale, state = state),
       met = purrr::map_lgl(fs, field_needs_met, state = state),
       state = card_state(card, purrr::keep(APP_FIELDS, function(f) card != "data" || field_needs_met(f, state)),
                          state))
}

mod_setup_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    fns <- NS(SETUP_FIELDS_NS)
    fld <- function(id) field_by_id(APP_FIELDS, id)

    # ---- the survey file ---------------------------------------------------------

    # A per-session temporary folder (open_session_folder() in core.R), deleted
    #   when the session ends. The report leaves as the one download.
    ensure_work_dir <- function() {
      if (!is.null(state$work_dir)) return(invisible(state$work_dir))
      res <- wise_try(open_session_folder(), "Opening the work folder")
      if (wise_failed(res)) return(invisible(NULL))
      state$work_dir <- as.character(res)
      invisible(state$work_dir)
    }

    # An upload is kept under the name the analyst recognises and chosen at
    #   once, as the Project screen did.
    observeEvent(input$upload, {
      req(input$upload)
      ext <- tolower(fs::path_ext(input$upload$name))
      if (!ext %in% c("sav", "zsav", "dta"))
        return(showNotification(paste0("That is a .", ext, " file. This reads SPSS (.sav, .zsav) ",
                                       "and Stata (.dta)."), type = "error", duration = NULL))
      files <- state$files %||% list()
      files[[input$upload$name]] <- input$upload$datapath
      state$files <- files
      p <- withProgress(message = "Reading survey file", value = 0.5,
                        field_set(state, APP_FIELDS, "data", input$upload$name, by = "analyst"))
      if (length(p)) showNotification(paste(p, collapse = " "), type = "error", duration = NULL)
    })

    data_key <- settled(function() c(card_key(state, "data"), list(files = names(seg_files(state)))))
    output$card_data <- renderUI({
      k <- data_key()
      isolate({
        raw <- seg_raw(state)
        demo <- demo_survey_path()
        body <- tagList(
          help_box("project"),
          fileInput(ns("upload"), "Upload a survey file", width = "100%", accept = c(".sav", ".zsav", ".dta"),
                    buttonLabel = "Choose file...", placeholder = "No file selected"),
          if (!is.null(demo))
            tags$p(class = "small text-muted", "No file of your own to hand? The demonstration survey that ships ",
                   "with this tool, ", tags$code(fs::path_file(demo)), ", is in the list below."),
          field_ui(fns, fld("data"), state),
          if (!is.null(raw)) tagList(
            tags$p(format(nrow(raw), big.mark = ","), " respondents, ", format(ncol(raw), big.mark = ","),
                   " variables. Nothing is written back to this file; everything is deleted when you close ",
                   "the session."),
            tags$hr(),
            tags$h6("Your survey and research question"),
            help_box("context"),
            purrr::map(c(names(SURVEY_FIELDS), "question"), function(id) field_ui(fns, fld(id), state))))
        app_card(SEG_CARDS[["data"]],
                 if (is.null(raw)) "Choose a file." else paste0("Read: ", field_value(state, "data"), "."),
                 body, k$state)
      })
    })

    # ---- the design ---------------------------------------------------------------

    nominations <- reactive({
      raw <- seg_raw(state); cb <- seg_codebook(state)
      req(raw, cb)
      group_nominations(raw, nominate_design(cb))
    })

    # The last value the analyst checked that R refused, so its checks show.
    design_tried <- reactiveVal(NULL)

    design_control <- function(v) {
      p <- design_parts(v %||% list(kind = state$design_kind %||% "documented"))
      kind <- if (p$kind %in% names(DESIGN_KINDS)) p$kind else "documented"
      cb <- seg_codebook(state)
      nom <- nominations()
      choices_for <- function(role) {
        n <- dplyr::filter(nom, role == !!role)$variable
        c(n, setdiff(cb$variable, n))
      }
      # One selector per role; a role the chosen kind does not name is hidden.
      role_input <- function(role) {
        kinds <- names(purrr::keep(DESIGN_ROLES, function(r) role %in% r))
        conditionalPanel(
          paste0("[", paste0("'", kinds, "'", collapse = ","), "].indexOf(input.kind) > -1"),
          ns = ns, class = "col-sm-3",
          selectInput(ns(role), DESIGN_ROLE_LABELS[[role]], choices_for(role),
                      selected = if (!is.null(v)) unlist(as.list(v)[[role]]), width = "100%"))
      }
      # Two candidates that cut the sample the same way are interchangeable.
      dup <- nom |> dplyr::group_by(role, group) |> dplyr::filter(dplyr::n() > 1) |>
        dplyr::summarise(vars = paste(variable, collapse = " = "), .groups = "drop")
      tagList(
        help_box("design"),
        radioButtons(ns("kind"), "How was this sample drawn?", rlang::set_names(names(DESIGN_KINDS), DESIGN_KINDS),
                     selected = kind),
        checkboxInput(ns("quota"), "Respondents were selected by quota, not at random", value = p$quota),
        do.call(fluidRow, purrr::map(names(DESIGN_ROLE_LABELS), role_input)),
        if (nrow(dup)) tags$p(class = "text-muted small", "Identical partitions, either may be used: ",
                              paste(dup$vars, collapse = "; "), "."),
        actionButton(ns("check_design"), "Check and propose this design", class = "btn-sm"))
    }

    # R's checks, as the Design screen showed them: a stop halts the design, a
    #   warning changes how the estimates are read.
    design_evidence <- function(v) {
      d <- seg_design(state, v)
      if (inherits(d, "error")) return(tags$p(class = "text-danger", conditionMessage(d)))
      p <- design_parts(v)
      chk <- d$checks
      n_stop <- sum(chk$status == "stop"); n_warn <- sum(chk$status == "warn")
      tbl <- chk |> dplyr::transmute(Check = check, Value = value,
                                     Status = recode_values(status, "ok" ~ "", "warn" ~ "warn", "stop" ~ "STOP"),
                                     Note = note)
      n_psu <- dplyr::n_distinct(d$dd$psu)
      w <- design_words(p$kind, p$quota, n_psu, dplyr::n_distinct(d$dd$strata))
      tagList(
        ws_table(tbl),
        if (n_stop > 0) tags$p(class = "text-danger", tags$strong(n_stop), " check(s) halt the design. ",
                               "Fix the specification before continuing.")
        else tagList(
          tags$p(class = "text-success", "Replicate weights will be ", w$name, " over ", tags$strong(n_psu), " ",
                 w$units, "."),
          if (nzchar(w$caveat)) tags$p(class = "text-muted", w$caveat),
          if (n_warn > 0) tags$p(class = "text-warning", tags$strong(n_warn), " warning(s) above. These do not ",
                                 "block the analysis but they change how the estimates should be read.")))
    }

    observeEvent(input$check_design, {
      kind <- input$kind %||% "documented"
      v <- c(list(kind = kind, quota = if (isTRUE(input$quota)) "yes" else "no"),
             rlang::set_names(purrr::map(DESIGN_ROLES[[kind]], function(r) input[[r]]), DESIGN_ROLES[[kind]]))
      p <- withProgress(message = "Building the design", value = 0.5,
                        field_set(state, APP_FIELDS, "design", v, by = "analyst"))
      design_tried(if (length(p)) v)
      if (length(p)) showNotification(paste(p, collapse = " "), type = "warning", duration = 12)
    })

    design_key <- settled(function() c(card_key(state, "design"), list(tried = design_tried())))
    output$card_design <- renderUI({
      k <- design_key()
      isolate({
        s <- field_slot(state, "design")
        if (identical(k$state, "waiting"))
          return(app_card(SEG_CARDS[["design"]], "Waits for the survey file.", NULL, "waiting"))
        tried <- design_tried()
        body <- tagList(
          field_ui(fns, fld("design"), state, evidence = if (identical(s$status, "proposed")) design_evidence(s$value),
                   control = design_control(tried %||% s$value)),
          if (!is.null(tried)) tags$div(class = "mt-2", tags$h6("R's checks on the design it refused"),
                                        design_evidence(tried)),
          if (identical(s$status, "confirmed")) design_evidence(s$value))
        p <- if (!is.null(s$value)) design_parts(s$value)
        app_card(SEG_CARDS[["design"]],
                 if (is.null(p)) "Say how the sample was drawn."
                 else paste0(DESIGN_KINDS[[p$kind]] %||% p$kind, if (p$quota) "; selected by quota" else "", ": ",
                             paste(names(p$map), "=", p$map, collapse = ", "), "."),
                 body, k$state)
      })
    })

    # ---- the battery --------------------------------------------------------------

    na_candidates <- reactive({
      raw <- seg_raw(state); cb <- seg_codebook(state)
      req(raw, cb)
      detect_na_codes(raw, candidate_items(cb)$variable)
    })
    # A ticked code is blanked on every item in the battery. Where the same
    #   number is a real answer somewhere else, ticking it turns those answers
    #   into missing, so the count is shown with the choice.
    na_clash <- reactive({
      raw <- seg_raw(state); cb <- seg_codebook(state)
      req(raw, cb)
      na_code_conflicts(raw, candidate_items(cb)$variable, na_candidates()$code)
    })

    battery_control <- function(v) {
      p <- if (!is.null(v)) battery_parts(v)
      cand <- candidate_items(seg_codebook(state))
      na <- na_candidates()
      clash <- na_clash()
      tagList(
        tags$h6("Don't know and refused"),
        help_box("na_codes"),
        ws_table(na |> dplyr::left_join(clash, by = "code") |>
                   dplyr::transmute(Code = code, Response = response, Source = source, `Items affected` = n_items,
                                    `Also a real answer` = dplyr::if_else(is.na(n_substantive), "—",
                                                                          paste0(n_substantive, " item(s), e.g. ", example)))),
        checkboxGroupInput(ns("na_codes"), NULL,
                           choices = rlang::set_names(na$code, paste0(na$code, " — ", na$response)),
                           selected = if (is.null(p)) na$code else p$na_codes, inline = TRUE),
        tags$p(class = "text-muted small", "Unchecking a code keeps it as a substantive answer category."),
        if (nrow(clash))
          warn_box("Codes ", paste(clash$code, collapse = ", "), " carry a real answer label on at least one ",
                   "other item (", paste(clash$example, collapse = "; "), "). Leaving them ticked blanks those ",
                   "answers as well, and the workflow will read them as item nonresponse. Untick any code that ",
                   "is only missing on some of the items, or choose a battery that does not mix them."),
        tags$h6("Choose the battery"),
        help_box("items"),
        selectizeInput(ns("items"), "Battery", multiple = TRUE, width = "100%",
                       choices = rlang::set_names(cand$variable, paste0(cand$variable, " — ", cand$label)),
                       selected = p$items, options = list(placeholder = "Choose the items")),
        checkboxInput(ns("complete"), "Fit on item-complete cases only", value = p$complete %||% TRUE),
        actionButton(ns("build_battery"), "Summarise and propose this battery", class = "btn-sm"))
    }

    # How people answered, as the Items screen showed it.
    battery_evidence <- function(v) {
      b <- seg_battery(state, v)
      if (inherits(b, "error")) return(tags$p(class = "text-danger", conditionMessage(b)))
      fr <- b$frame
      tagList(
        tags$h6("How people answered"),
        help_box("variation"),
        tags$p(tags$strong(format(sum(fr$in_analysis), big.mark = ",")), " of ",
               format(nrow(fr$item_dat), big.mark = ","), " respondents qualify for this battery."),
        plotOutput(ns("dist_plot"), height = "380px"),
        ws_table(b$summary |> dplyr::transmute(Item = item, Categories = categories, Answered = answered,
                                               `Shared with fewest` = min_shared, `Missing %` = missing_pct,
                                               `Modal %` = modal_pct, Flag = dplyr::coalesce(flag, ""))))
    }

    output$dist_plot <- renderPlot({
      s <- field_slot(state, "battery")
      req(s$value)
      b <- seg_battery(state, s$value)
      req(!inherits(b, "error"))
      screen_figure(plot_items(b$frame))
    }, bg = APP_PLOT_BG, res = 96)

    observeEvent(input$build_battery, {
      if (length(input$items) < 3) return(showNotification("Choose at least three items.", type = "warning"))
      v <- list(items = input$items, na_codes = input$na_codes %||% character(0),
                complete = if (isTRUE(input$complete)) "yes" else "no")
      p <- withProgress(message = "Summarising the battery", value = 0.5,
                        field_set(state, APP_FIELDS, "battery", v, by = "analyst"))
      if (length(p)) showNotification(paste(p, collapse = " "), type = "warning", duration = 12)
    })

    battery_key <- settled(function() card_key(state, "battery"))
    output$card_battery <- renderUI({
      k <- battery_key()
      isolate({
        s <- field_slot(state, "battery")
        if (identical(k$state, "waiting"))
          return(app_card(SEG_CARDS[["battery"]], "Waits for the survey file.", NULL, "waiting"))
        body <- tagList(
          field_ui(fns, fld("battery"), state, evidence = if (identical(s$status, "proposed")) battery_evidence(s$value),
                   control = battery_control(s$value)),
          if (identical(s$status, "confirmed")) battery_evidence(s$value))
        p <- if (!is.null(s$value)) battery_parts(s$value)
        app_card(SEG_CARDS[["battery"]],
                 if (is.null(p)) "Choose the questions and the nonresponse codes."
                 else paste0(length(p$items), " items: ", paste(p$items, collapse = ", "), "."),
                 body, k$state)
      })
    })

    # ---- applying what is applied -------------------------------------------------
    # One observer, in the order the screens ran: the file, the survey details,
    #   the design, the battery, then the configuration. Each step acts only
    #   when its own value changed since it last acted.
    done <- new.env(parent = emptyenv())
    changed <- function(what, v) {
      if (exists(what, envir = done, inherits = FALSE) && identical(get(what, envir = done), v)) return(FALSE)
      assign(what, v, envir = done)
      TRUE
    }

    apply_data <- function(v) {
      if (!changed("data", v) || is.null(v)) return()
      if (is.null(ensure_work_dir())) return()
      raw <- seg_raw(state)
      state$format <- survey_format(raw)
      state$data_file <- v
      state$upload_path <- seg_path(state, v)
      state$raw <- raw
      state$codebook <- seg_codebook(state)
      state$design_dat <- NULL       # a new file invalidates the design
      state$design_map <- NULL; state$item_drops <- NULL; state$domains_examined <- 0L
    }

    # The survey details as the prompts read them; not known is left out.
    apply_context <- function(ctx) {
      if (!changed("context", ctx)) return()
      given <- function(x) { x <- format_value(x); if (x %in% c(SEG_NOT_GIVEN, SEG_NO_QUESTION)) "" else x }
      info <- purrr::map(ctx[names(SURVEY_FIELDS)], given)
      state$survey <- info
      state$context <- survey_context_text(info)
      state$question <- given(ctx$question)
    }

    # Everything from the configuration on, as a design change cleared it.
    #   The search, its fits and the names stay.
    clear_from_config <- function() walk(c("cfg", "cfg_paths", "model", "model_key", "model_dat", "model_accepted",
                                          "measure", "items_decided", "scored", "score_design", "coverage", "quality",
                                          "shares", "domains", "domain_reads", "domain_draft",
                                          "report_summary", "report_not_answered"),
                                        function(nm) state[[nm]] <- NULL)

    # Today's clearing code for a design change (the Design screen's Check):
    #   staleness covers the fields, not the intervals or the domains, which are
    #   state of the four cards.
    clear_design_work <- function() {
      if (!is.null(state$measure))
        state$ws_cleared <- as.list(rlang::set_names(rep("the design changed on its card", 4),
                                                     c("c1", "c2", "c3", "c4")))
      clear_from_config()
    }

    apply_design <- function(v) {
      if (!changed("design", v)) return()
      # A design proposed in place of a confirmed one is not used until it is
      #   confirmed (field_value() is NULL meanwhile), so the configuration and
      #   everything from the intervals on are cleared now: when today's Check
      #   design cleared them.
      if (is.null(v)) {
        if (!is.null(state$design_dat) || !is.null(state$cfg)) clear_design_work()
        state$design_dat <- NULL; state$design_checks <- NULL
        return()
      }
      p <- design_parts(v)
      d <- seg_design(state, v)
      # A different design is a different replicate set, and its kind and quota
      #   box are frozen in the configuration. So the configuration and
      #   everything from the intervals on are cleared and written again.
      if (!identical(list(p$map, p$kind, p$quota), list(state$design_map, state$design_kind, state$design_quota)))
        clear_design_work()
      state$design_map <- p$map
      state$design_kind <- p$kind
      state$design_quota <- p$quota
      state$design_dat <- d$dd
      state$design_checks <- d$checks
    }

    apply_battery <- function(v) {
      if (!changed("battery", v)) return()
      if (is.null(v)) { state$item_frame <- NULL; state$item_summary <- NULL; return() }
      b <- seg_battery(state, v)
      state$item_frame <- b$frame
      state$item_summary <- b$summary
      # Carried forward: card 4 needs the same codes, so a "don't know" is
      #   missing in a demographic exactly as it is in an item.
      state$na_codes <- battery_parts(v)$na_codes
    }

    # What the Review screen's Approve did, once the design and the battery are
    #   both applied. A model fitted under the previous configuration is not
    #   this one's, so the intervals and everything after them are cleared;
    #   the search stays, and the Workspace refuses a stale one by its key.
    write_config <- function(design, battery, data) {
      ready <- !is.null(design) && !is.null(battery) && !is.null(state$design_dat) && !is.null(state$item_frame)
      if (!changed("config", if (ready) list(design, battery, data))) return()
      if (!ready) { if (!is.null(state$cfg)) clear_from_config(); return() }
      cf <- build_cfg(state)
      stamp <- format(Sys.time(), "%Y-%m-%d %H:%M")
      if (wise_failed(wise_try(assert_design_ok(state$design_checks), "Writing the configuration"))) return()
      paths <- wise_try({
        p1 <- write_cfg(cf, wise_path("output", "cfg.R"))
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
      }, "Writing the configuration")
      if (wise_failed(paths)) return()
      walk(c("model", "model_key", "model_dat", "model_accepted", "measure", "items_decided", "scored",
             "score_design", "coverage", "quality", "shares", "domains", "domain_reads", "domain_draft"),
           function(nm) state[[nm]] <- NULL)
      state$cfg <- cf
      state$cfg_paths <- paths
    }

    observe({
      data <- field_value(state, "data")
      ctx <- rlang::set_names(purrr::map(c(names(SURVEY_FIELDS), "question"), function(id) field_value(state, id)),
                              c(names(SURVEY_FIELDS), "question"))
      design <- field_value(state, "design")
      battery <- field_value(state, "battery")
      isolate({
        apply_data(data)
        apply_context(ctx)
        apply_design(design)
        apply_battery(battery)
        write_config(design, battery, data)
      })
    })
  })
}

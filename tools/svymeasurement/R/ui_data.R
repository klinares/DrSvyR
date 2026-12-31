# ui_data.R for DrSvyR
# The setup cards on the Measurement tab: the survey file, the survey details, the
#   sample design, the battery and the factor counts to explore. Each decision is a field
#   (R/fields_svymeasurement.R): the analyst's own selectors and the chat both hand
#   a value to field_set(), R checks it, and the design and the battery wait
#   for the analyst's Approve under R's summary in the chat (phase T8). The
#   file is the analyst's own choice, in a box that stays on the tab; the other
#   cards are behind Fill in by hand (hand_route()), since the chat fills them.
#   What the Project, Design, Items and Review screens did once a value was
#   chosen (read the file, build the design, summarise the battery, write the
#   configuration once both are confirmed) is in R/apply_svymeasurement.R.

# The card's own selectors are in this module's namespace; the field buttons
#   are in "fields", which mod_fields_server() (shared) observes.
SETUP_FIELDS_NS <- "fields"

# Shown on the design and battery cards once a value is confirmed.
MEAS_WITHDRAW_NOTE <- "Proposing a new one clears the results until you approve it."

# The scale choice that leaves it to the tool.
SCALE_AUTO <- "auto"

# What the tool recommends for a battery (meas_battery()), and why.
scale_recommended <- function(b) paste0(
  "The tool recommends ", tolower(MEAS_SCALES[[b$recommended]]), ": ",
  if (b$recommended == "ordinal") paste0("no item has more than ", MEAS_ORDINAL_MAX, " answers.")
  else paste0("at least one item has more than ", MEAS_ORDINAL_MAX, " answers."))

mod_setup_ui <- function(id) {
  ns <- NS(id)
  tagList(meas_card_div("data", uiOutput(ns("card_data"))), uiOutput(ns("hand")))
}

# Every card on the Measurement tab sits in one of these, so a click names it (the chat's
#   open card) and the chat can point to it.
meas_card_div <- function(card, ...) div(id = paste0("meas-card-", card), class = "meas-card", `data-card` = card, ...)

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

    data_key <- settled(function() c(card_key(state, "data"), list(files = names(meas_files(state)))))
    output$card_data <- renderUI({
      k <- data_key()
      isolate({
        raw <- meas_raw(state)
        demo <- demo_survey_path()
        body <- tagList(
          help_box("project"),
          fileInput(ns("upload"), "Upload a survey file", width = "100%", accept = c(".sav", ".zsav", ".dta"),
                    buttonLabel = "Choose file...", placeholder = "No file selected"),
          if (!is.null(demo))
            tags$p(class = "small text-muted", "No file of your own to hand? The demonstration survey that ships ",
                   "with this tool, ", tags$code(fs::path_file(demo), .noWS = "after"), ", is in the list below."),
          field_ui(fns, fld("data"), state),
          if (!is.null(raw))
            tags$p(format(nrow(raw), big.mark = ","), " respondents, ", format(ncol(raw), big.mark = ","),
                   " variables. Nothing is written back to this file; everything is deleted when you close ",
                   "the session."))
        app_card(MEAS_CARDS[["data"]],
                 if (is.null(raw)) "Choose a file." else paste0("Read: ", field_value(state, "data"), "."),
                 body, k$state)
      })
    })

    # ---- the hand route ------------------------------------------------------------
    # Every other setup card, behind Fill in by hand: the chat fills these fields, and
    #   filling them by hand ends in the same summary and the same Approve, in the chat.
    #   Redrawn only when the route opens or closes, or the key changes.
    output$hand <- renderUI(hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = tagList(
      purrr::map(c("context", "design", "battery", "counts"), function(k) meas_card_div(k, uiOutput(ns(paste0("card_", k))))))))

    # ---- the survey details ------------------------------------------------------------

    # The card is drawn again when any of its values changes. What is typed in a box and not
    #   yet used is put back: ctx_drawn holds, for each box, what it was last drawn with and
    #   the field's value then. Typed text gives way to a value set since, and to a start over.
    ctx_drawn <- new.env(parent = emptyenv())
    typed_field <- function(id) {
      f <- fld(id)
      now <- list(value = field_slot(state, id)$value, restarts = state$restarts)
      was <- ctx_drawn[[id]]
      text <- session$rootScope()$input[[fns(paste0("in_", id))]]
      keep <- !is.null(was) && !is.null(text) && identical(was$from, now) && !identical(text, was$text)
      shown <- if (keep) text else format_value(now$value)
      # A kept text is still not the field's value, so it is kept through the next drawing too.
      assign(id, list(from = now, text = if (keep) was$text else shown), envir = ctx_drawn)
      meas_field_ui(fns, f, state, control = tagList(
        textAreaInput(fns(paste0("in_", id)), f$label, value = shown, rows = 2, width = "100%"),
        actionButton(fns(paste0("use_", id)), "Use this value", class = "btn-sm mb-1")))
    }

    context_key <- settled(function() c(card_key(state, "context"), list(restarts = state$restarts)))
    output$card_context <- renderUI({
      k <- context_key()
      isolate({
        raw <- meas_raw(state)
        app_card(MEAS_CARDS[["context"]],
                 if (is.null(raw)) "Waits for the survey file." else "Who was asked, about what, and what you want to know.",
                 tagList(help_box("context"),
                         purrr::map(c(names(SURVEY_FIELDS), "question"), typed_field)),
                 # Drawn before the file is read, so the route shows what it fills; a value
                 #   given then is refused until the file is chosen.
                 if (identical(k$state, "waiting")) "open" else k$state)
      })
    })

    # ---- the design ---------------------------------------------------------------

    nominations <- reactive({
      raw <- meas_raw(state); cb <- meas_codebook(state)
      req(raw, cb)
      group_nominations(raw, nominate_design(cb))
    })

    # The last value the analyst checked that R refused, so its checks show.
    design_tried <- reactiveVal(NULL)

    design_control <- function(v) {
      p <- design_parts(v %||% list(kind = state$design_kind %||% "documented"))
      kind <- if (p$kind %in% names(DESIGN_KINDS)) p$kind else "documented"
      cb <- meas_codebook(state)
      nom <- nominations()
      # Columns whose name or label fits the role come first, and the first of them is chosen.
      #   With none, nothing is chosen: the analyst says which.
      choices_for <- function(role) {
        n <- dplyr::filter(nom, role == !!role)$variable
        if (role == "interviewer") n <- n[cb$n_distinct[match(n, cb$variable)] >= DESIGN_MIN_INTERVIEWERS]
        rest <- setdiff(cb$variable, n)
        if (length(n)) c(n, rest) else c("Choose a column" = "", rlang::set_names(rest))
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
                              paste0(paste(dup$vars, collapse = "; "), ".")),
        if (identical(field_slot(state, "design")$status, "confirmed"))
          tags$p(class = "small text-muted", MEAS_WITHDRAW_NOTE),
        actionButton(ns("check_design"), "Check and propose this design", class = "btn-sm"))
    }

    # R's checks, as the Design screen showed them: a stop halts the design, a
    #   warning changes how the estimates are read.
    design_evidence <- function(v) {
      d <- meas_design(state, v)
      if (inherits(d, "error")) return(tags$p(class = "text-danger", conditionMessage(d)))
      p <- design_parts(v)
      chk <- d$checks
      n_stop <- sum(chk$status == "stop"); n_warn <- sum(chk$status == "warn")
      tbl <- chk |> dplyr::transmute(Check = check, Value = value,
                                     Status = recode_values(status, "ok" ~ "", "warn" ~ "warn", "stop" ~ "STOP"),
                                     Note = note)
      n_psu <- n_psus(d$dd)
      w <- design_words(p$kind, p$quota, n_psu, dplyr::n_distinct(d$dd$strata))
      few <- design_few_words(n_psu, w$units, d$degf)
      tagList(
        if (!is.null(few)) warn_box(tags$strong("Read this before you approve. "), few),
        tags$p(tags$strong(checked_words(chk))),
        # The part that decides what the intervals are called, on its own line.
        tags$p(class = "meas-quota", tags$strong(paste0("Quota or opt-in selection: ", if (p$quota) "yes" else "no", ".")),
               if (p$quota) " Intervals will be called model-based." else " Intervals will be called design-based."),
        ws_table(tbl),
        if (n_stop > 0) tags$p(class = "text-danger", tags$strong(n_stop), if (n_stop == 1) " check halts" else " checks halt", " the design. ",
                               "Fix the specification before continuing.")
        else tagList(
          tags$p(class = "text-success", "Replicate weights will be ", w$name, " over ", tags$strong(n_psu), " ",
                 paste0(w$units, ".")),
          if (nzchar(w$caveat)) tags$p(class = "text-muted", w$caveat),
          if (n_warn > 0) tags$p(class = "text-warning", if (n_warn == 1) "The warning in the table does not block the analysis, but it changes"
                                 else paste("The", n_warn, "warnings in the table do not block the analysis, but they change"),
                                 " how the estimates should be read.")))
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
          return(app_card(MEAS_CARDS[["design"]], "Waits for the survey file.", NULL, "waiting"))
        tried <- design_tried()
        body <- tagList(
          meas_field_ui(fns, fld("design"), state, evidence = if (identical(s$status, "proposed")) design_evidence(s$value),
                   control = design_control(tried %||% s$value)),
          if (!is.null(tried)) tags$div(class = "mt-2", tags$h6("Checks on the design that was refused"),
                                        design_evidence(tried)),
          if (identical(s$status, "confirmed")) design_evidence(s$value))
        p <- if (!is.null(s$value)) design_parts(s$value)
        app_card(MEAS_CARDS[["design"]],
                 if (is.null(p)) "Say how the sample was drawn."
                 else paste0(DESIGN_KINDS[[p$kind]] %||% p$kind, if (p$quota) "; selected by quota" else "", ": ",
                             paste(tolower(DESIGN_ROLE_LABELS[names(p$map)]), p$map, collapse = ", "), "."),
                 body, k$state)
      })
    })

    # ---- the battery --------------------------------------------------------------

    na_candidates <- reactive({
      raw <- meas_raw(state); cb <- meas_codebook(state)
      req(raw, cb)
      detect_na_codes(raw, candidate_items(cb)$variable)
    })
    # A ticked code is blanked on every item in the battery. Where the same
    #   number is a real answer somewhere else, ticking it turns those answers
    #   into missing, so the count is shown with the choice.
    na_clash <- reactive({
      raw <- meas_raw(state); cb <- meas_codebook(state)
      req(raw, cb)
      na_code_conflicts(raw, candidate_items(cb)$variable, na_candidates()$code)
    })

    battery_control <- function(v) {
      p <- if (!is.null(v)) battery_parts(v)
      cand <- candidate_items(meas_codebook(state))
      na <- na_candidates()
      clash <- na_clash()
      tagList(
        tags$h6("Don't know and refused"),
        help_box("na_codes"),
        ws_table(na |> dplyr::left_join(clash, by = "code") |>
                   dplyr::transmute(Code = code, Response = response, Source = source, `Items affected` = n_items,
                                    `Also a real answer` = dplyr::if_else(is.na(n_substantive), "—",
                                                                          paste0(n_substantive, dplyr::if_else(n_substantive == 1L, " item", " items"), ", e.g. ", example)))),
        checkboxGroupInput(ns("na_codes"), NULL,
                           choices = rlang::set_names(na$code, paste0(na$code, " — ", na$response)),
                           selected = if (is.null(p)) na$code else p$na_codes, inline = TRUE),
        tags$p(class = "text-muted small", "Unchecking a code keeps it as a substantive answer category."),
        if (nrow(clash))
          warn_box(paste0("Codes ", paste(clash$code, collapse = ", "), " carry a real answer label on at least one ",
                   "other item (", paste(clash$example, collapse = "; "), "). Leaving them ticked blanks those ",
                   "answers as well, and the workflow will read them as item nonresponse. Untick any code that ",
                   "is only missing on some of the items, or choose a battery that does not mix them.")),
        tags$h6("Choose the battery"),
        help_box("items"),
        selectizeInput(ns("items"), "Battery", multiple = TRUE, width = "100%",
                       choices = rlang::set_names(cand$variable, paste0(cand$variable, " — ", cand$label)),
                       selected = p$items, options = list(placeholder = "Choose the items")),
        tags$h6("How the answers are treated"),
        help_box("scale"),
        radioButtons(ns("scale"), NULL, selected = if (is.null(p) || is.na(p$scale)) SCALE_AUTO else p$scale,
                     choices = c(rlang::set_names(SCALE_AUTO, "Use the tool's recommendation"),
                                 rlang::set_names(names(MEAS_SCALES), MEAS_SCALES))),
        tags$p(class = "small text-muted", textOutput(ns("scale_note"), inline = TRUE)),
        conditionalPanel("input.scale != 'ordinal'", ns = ns,
          checkboxInput(ns("complete"), "Use only respondents who answered every item", value = meas_flag(as.list(v)$complete, TRUE)),
          tags$p(class = "small text-muted", "Unticked, continuous answers also use people who skipped some items. ",
                 "Ordered categories always need an answer to every item.")),
        if (identical(field_slot(state, "battery")$status, "confirmed"))
          tags$p(class = "small text-muted", MEAS_WITHDRAW_NOTE),
        actionButton(ns("build_battery"), "Summarise and propose this battery", class = "btn-sm"))
    }

    # What the tool recommends for the items ticked now.
    output$scale_note <- renderText({
      if (length(input$items) < 3) return("Choose the items to see what the tool recommends.")
      b <- meas_battery(state, list(items = input$items, na_codes = input$na_codes %||% character(0)))
      if (inherits(b, "error")) return("")
      scale_recommended(b)
    })

    # How people answered, as the Items screen showed it.
    battery_evidence <- function(v) {
      b <- meas_battery(state, v)
      if (inherits(b, "error")) return(tags$p(class = "text-danger", conditionMessage(b)))
      fr <- b$frame
      tagList(
        tags$h6("How people answered"),
        help_box("variation"),
        tags$p(tags$strong(format(sum(fr$in_analysis), big.mark = ",")), " of ",
               format(nrow(fr$item_dat), big.mark = ","), " respondents qualify for this battery."),
        tags$p("The answers are treated as ", tags$strong(tolower(MEAS_SCALES[[b$scale]]), .noWS = "after"), ". ",
               scale_recommended(b)),
        if (identical(b$scale, "ordinal") && !is.null(state$design_dat) && length(mw <- merged_preview(state, v, fr)))
          warn_box(tags$strong("Answers counted together."), tags$ul(class = "mb-0", purrr::map(mw, tags$li))),
        plotOutput(ns("dist_plot"), height = "380px"),
        ws_table(b$summary |> dplyr::transmute(Item = item, Categories = categories, Answered = answered,
                                               `Shared with fewest` = min_shared, `Missing %` = missing_pct,
                                               `Modal %` = modal_pct, Flag = dplyr::coalesce(flag, ""))))
    }

    output$dist_plot <- renderPlot({
      s <- field_slot(state, "battery")
      req(s$value)
      b <- meas_battery(state, s$value)
      req(!inherits(b, "error"))
      screen_figure(plot_items(b$frame))
    }, bg = APP_PLOT_BG, res = 96)

    observeEvent(input$build_battery, {
      if (length(input$items) < 3) return(showNotification("Choose at least three items.", type = "warning"))
      sc <- input$scale %||% SCALE_AUTO
      v <- c(list(items = input$items, na_codes = input$na_codes %||% character(0)),
             if (sc != SCALE_AUTO) list(scale = sc),
             list(complete = if (identical(sc, "ordinal") || isTRUE(input$complete)) "yes" else "no"))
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
          return(app_card(MEAS_CARDS[["battery"]], "Waits for the survey file.", NULL, "waiting"))
        body <- tagList(
          meas_field_ui(fns, fld("battery"), state, evidence = if (identical(s$status, "proposed")) battery_evidence(s$value),
                   control = battery_control(s$value)),
          if (identical(s$status, "confirmed")) battery_evidence(s$value))
        p <- if (!is.null(s$value)) battery_parts(s$value)
        app_card(MEAS_CARDS[["battery"]],
                 if (is.null(p)) "Choose the questions and the nonresponse codes."
                 else paste0(length(p$items), " items: ", paste(p$items, collapse = ", "), "."),
                 body, k$state)
      })
    })

    # ---- the factor counts to explore ------------------------------------------------
    # k_range: the counts the search explores. The search starts on the survey's Approve,
    #   in the chat, so this card only sets the range, and says roughly how long it takes.

    counts_key <- settled(function() card_key(state, "counts"))
    output$card_counts <- renderUI({
      k <- counts_key()
      isolate({
        if (identical(k$state, "waiting"))
          return(app_card(MEAS_CARDS[["counts"]], "Waits for the survey file.", NULL, "waiting"))
        s <- field_slot(state, "k_range")
        kr <- if (!is.null(s$value)) k_range_parts(s$value)
        app_card(MEAS_CARDS[["counts"]],
                 if (is.null(kr)) "How many factors the search tries."
                 else if (kr$from == kr$to) paste0(kr$from, if (kr$from == 1) " factor." else " factors.")
                 else paste0("From ", kr$from, " to ", kr$to, " factors."),
                 meas_field_ui(fns, fld("k_range"), state, control = tagList(
                   help_box("search"),
                   sliderInput(ns("k_range"), "Factor counts to explore", min = 1, max = MEAS_MAX_K,
                               value = if (!is.null(kr$range)) c(kr$from, kr$to) else range(MEAS_FIXED$k_range),
                               step = 1, width = "100%"),
                   tags$p(class = "small text-muted", textOutput(ns("eta"), inline = TRUE)),
                   actionButton(ns("use_range"), "Use these counts", class = "btn-sm mt-2"))),
                 k$state)
      })
    })

    # What the search will do and roughly how long it takes, on the battery shown (in use or
    #   waiting for Approve): the same words the summary in the chat uses.
    output$eta <- renderText({
      req(input$k_range)
      summary_search(state, list(from = input$k_range[1], to = input$k_range[2]),
                     if (!is.null(meas_raw(state))) field_slot(state, "battery")$value)
    })

    observeEvent(input$use_range, {
      req(input$k_range)
      p <- field_set(state, APP_FIELDS, "k_range", list(from = as.integer(input$k_range[1]),
                                                       to = as.integer(input$k_range[2])), by = "analyst")
      if (length(p)) showNotification(paste(p, collapse = " "), type = "warning", duration = 12)
      else if (!is.null(attr(p, "note"))) showNotification(attr(p, "note"))
    })

    # ---- applying what is applied -------------------------------------------------
    # apply_fields() (R/apply_svymeasurement.R) writes every slot the computing
    #   code reads, from the applied fields, in the order the screens ran. The
    #   four working cards are applied by the same call.
    observe({
      fields_now(state)
      apply_fields(state)
    })

    # A start over (the shared engine's, state$restarts): before the observer above runs,
    #   what followed from the fields is emptied through the same path and each card says
    #   why (meas_restarted(), R/interview_svymeasurement.R).
    observeEvent(state$restarts, meas_restarted(state), priority = 10)
  })
}

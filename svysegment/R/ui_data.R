# ui_data.R for DrSvyR
# Screens 1 to 4: project, design, items, review.

# ---- mod_project -------------------------------------------------------

# Stage 1: choose the work folder and read the survey file.

# Two separate things, and they were previously one. The work folder is where
#   outputs, the decision log and cached fits are written, and it has to sit
#   outside the repository. The survey file is only ever read, so where it
#   lives is not a safety question at all and it may sit anywhere, including
#   inside the repository.

# Collapsing them meant the file picker could only see files in the work
#   folder, so the only way to reach the demonstration data was to nominate the
#   repository as a work folder -- which the guard then refused, correctly, with
#   a message about outputs that had nothing to do with what was being asked.

mod_project_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tags$h4("Survey file"),
    help_box("project"),

    fileInput(ns("upload"), NULL, width = "100%",
              accept = c(".sav", ".zsav", ".dta"),
              buttonLabel = "Choose file...",
              placeholder = "No file selected"),

    uiOutput(ns("demo_offer")),
    uiOutput(ns("read_status"))
  )
}


mod_project_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # The work folder is made for the analyst rather than chosen by them.

    # A per-session temporary folder (see open_session_folder() in core.R),
    #   deleted when the session ends. The report leaves as the one download on
    #   the Workspace. assert_outside_repo() is trivially satisfied and
    #   stays as the guard against a future edit pointing it at a real path.
    ensure_work_dir <- function() {
      if (!is.null(state$work_dir)) return(invisible(state$work_dir))
      res <- wise_try(open_session_folder(), "Opening the work folder")
      if (wise_failed(res)) return(invisible(NULL))
      state$work_dir <- as.character(res)
      invisible(state$work_dir)
    }

    read_file <- function(path, display_name) {
      if (is.null(ensure_work_dir())) return()

      withProgress(message = "Reading survey file", value = 0.3, {
        raw <- wise_try(read_survey(path), "Reading the survey file")
        if (wise_failed(raw)) return()
        setProgress(0.7, message = "Building codebook")
        state$format <- survey_format(raw)
        # The name the analyst recognises, not the temporary path Shiny wrote
        #   the upload to. It titles the report and names the delivered file,
        #   and "0.sav" would be neither informative nor traceable.
        state$data_file <- display_name
        state$upload_path <- path
        state$raw <- raw
        state$codebook <- build_codebook(raw)
        state$design_dat <- NULL       # a new file invalidates the design
        state$design_map <- NULL
      })
    }

    # Shiny writes the upload to a temporary path of its own and gives the
    #   original name separately. Both are needed: one to read, one to label.
    observeEvent(input$upload, {
      req(input$upload)
      ext <- tolower(fs::path_ext(input$upload$name))
      if (!ext %in% c("sav", "zsav", "dta")) {
        showNotification(
          paste0("That is a .", ext, " file. This reads SPSS (.sav, .zsav) ",
                 "and Stata (.dta)."), type = "error", duration = NULL)
        return()
      }
      read_file(input$upload$datapath, input$upload$name)
    })

    # The demonstration file ships in data/ beside app.R, so it is offered
    #   rather than uploaded. It is the only path that reads from disk.
    demo_file <- reactive(demo_survey_path())

    output$demo_offer <- renderUI({
      f <- demo_file()
      if (is.null(f)) return(NULL)
      tagList(
        tags$p(class = "text-muted",
               "No file of your own to hand? The demonstration survey that ",
               "ships with this tool is ", tags$code(fs::path_file(f)), "."),
        actionButton(ns("use_demo"), "Use the demonstration survey"))
    })

    observeEvent(input$use_demo, {
      f <- demo_file()
      req(f)
      read_file(f, fs::path_file(f))
    })

    output$read_status <- renderUI({
      req(state$raw)
      tagList(
        tags$hr(),
        tags$p(class = "text-muted", "Read: ", tags$code(state$data_file)),
        tags$p(format(nrow(state$raw), big.mark = ","), " respondents, ",
               format(ncol(state$raw), big.mark = ","), " variables."),
        tags$p(class = "text-muted",
               "Nothing is written back to this file. The report is yours to ",
               "download on the Workspace; everything is deleted when you close ",
               "the session."),
        tags$p("Continue to ", tags$strong("2. Design"), "."))
    })
  })
}



mod_design_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("gate")),
    uiOutput(ns("selectors")),
    uiOutput(ns("aliases")),
    tags$hr(),
    tableOutput(ns("checks")),
    uiOutput(ns("verdict"))
  )
}


mod_design_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    output$gate <- renderUI({
      if (is.null(state$raw))
        tags$p(class = "text-muted", "Read a survey file in Project first.")
    })

    nominations <- reactive({
      req(state$raw, state$codebook)
      group_nominations(state$raw, nominate_design(state$codebook))
    })

    # Every variable in the file is offered, with the nominated ones first, so
    #   a pattern that missed is an inconvenience rather than a dead end.
    choices_for <- function(role) {
      nom <- filter(nominations(), role == !!role)$variable
      all <- state$codebook$variable
      c(nom, setdiff(all, nom))
    }

    # One selector per role; a role the chosen kind does not name is hidden.
    #   They are all rendered, so the map always has every role to pick from.
    role_input <- function(role) {
      kinds <- names(keep(DESIGN_ROLES, function(r) role %in% r))
      conditionalPanel(
        paste0("[", paste0("'", kinds, "'", collapse = ","),
               "].indexOf(input.kind) > -1"), ns = ns, class = "col-sm-3",
        selectInput(ns(role), DESIGN_ROLE_LABELS[[role]], choices_for(role),
                    width = "100%"))
    }

    output$selectors <- renderUI({
      req(state$raw)
      tagList(
        tags$h4("Design variables"),
        help_box("design"),
        radioButtons(ns("kind"), "How was this sample drawn?",
                     set_names(names(DESIGN_KINDS), DESIGN_KINDS),
                     selected = state$design_kind %||% "documented"),
        checkboxInput(ns("quota"),
                      "Respondents were selected by quota, not at random",
                      value = isTRUE(state$design_quota)),
        do.call(fluidRow, map(names(DESIGN_ROLE_LABELS), role_input)),
        actionButton(ns("check"), "Check design", class = "btn-primary"))
    })

    # Two candidates that cut the sample the same way are interchangeable, and
    #   saying so removes a choice the analyst cannot make on the evidence.
    output$aliases <- renderUI({
      req(state$raw)
      dup <- nominations() |>
        group_by(role, group) |>
        filter(n() > 1) |>
        summarise(vars = paste(variable, collapse = " = "), .groups = "drop")
      if (!nrow(dup)) return(NULL)
      tags$p(class = "text-muted",
             "Identical partitions, either may be used: ",
             paste(dup$vars, collapse = "; "), ".")
    })

    observeEvent(input$check, {
      kind <- input$kind %||% "documented"
      quota <- isTRUE(input$quota)
      map <- c(id = input$id, strata = input$strata, psu = input$psu,
               interviewer = input$interviewer,
               weight = input$weight)[DESIGN_ROLES[[kind]]]
      dd <- wise_try(build_design_frame(state$raw, map, kind),
                     "Building the design")

      if (wise_failed(dd)) return()

      # A different design is a different replicate set, and its kind and
      #   quota box are frozen in the configuration. So the configuration and
      #   everything from the intervals on are cleared and Review asks again.
      #   The search, its fits and the names stay: they do not use the design.
      if (!identical(list(map, kind, quota), list(state$design_map,
                                                  state$design_kind,
                                                  state$design_quota))) {
        if (!is.null(state$measure))
          state$ws_cleared <- as.list(rlang::set_names(
            rep("the design changed on 2. Design", 4), c("c1", "c2", "c3", "c4")))
        walk(c("cfg", "cfg_paths", "config_readback", "model", "model_key",
               "model_dat", "model_accepted", "measure", "diag_reading",
               "items_decided", "scored", "score_design", "coverage", "quality",
               "shares", "domains", "domain_reads", "domain_draft",
               "report_summary", "report_not_answered"),
             function(nm) state[[nm]] <- NULL)
      }

      state$design_map <- map
      state$design_kind <- kind
      state$design_quota <- quota
      state$design_dat <- dd
      state$design_checks <- design_checks(dd, kind)
    })

    output$checks <- renderTable({
      req(state$design_checks)
      state$design_checks |>
        transmute(Check = check, Value = value,
                  Status = recode_values(status,
                                         "ok" ~ "", "warn" ~ "warn",
                                         "stop" ~ "STOP"),
                  Note = note)
    }, width = "100%")

    # A stop is a specification that cannot produce honest standard errors, so
    #   it blocks rather than warns. A warn is information the analyst carries
    #   forward into how they read the estimates.
    output$verdict <- renderUI({
      req(state$design_checks)
      n_stop <- sum(state$design_checks$status == "stop")
      n_warn <- sum(state$design_checks$status == "warn")

      if (n_stop > 0)
        return(tags$p(class = "text-danger",
                      tags$strong(n_stop), " check(s) halt the design. ",
                      "Fix the specification before continuing."))
      n_psu <- n_distinct(state$design_dat$psu)
      w <- design_words(state$design_kind, state$design_quota, n_psu,
                        n_distinct(state$design_dat$strata))
      tagList(
        tags$p(class = "text-success",
               "Design accepted. Replicate weights will be ", w$name,
               " over ", tags$strong(n_psu), " ", w$units, "."),
        if (nzchar(w$caveat)) tags$p(class = "text-muted", w$caveat),
        if (n_warn > 0)
          tags$p(class = "text-warning",
                 tags$strong(n_warn), " warning(s) above. These do not block ",
                 "the analysis but they change how the estimates should be ",
                 "read."))
    })
  })
}

# ---- mod_items ---------------------------------------------------------

# Stage 3: explore the candidate items and settle the battery.

# The analyst designed the questionnaire, so item content is their call and the
#   app should get out of the way. The two things they cannot see by eye are
#   variation and dimensionality, so those are computed and shown.

mod_items_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("gate")),

    uiOutput(ns("context_box")),

    tags$hr(),
    tags$h4("Don't know and refused"),
    help_box("na_codes"),
    tableOutput(ns("na_table")),
    uiOutput(ns("na_confirm")),

    tags$hr(),
    tags$h4("Choose the battery"),
    help_box("items"),
    uiOutput(ns("item_picker")),

    uiOutput(ns("variation_block")),

    tags$hr(),
    actionButton(ns("commit"), "Use this battery and continue",
                 class = "btn-primary")
  )
}


mod_items_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    output$gate <- renderUI({
      if (is.null(state$design_dat))
        tags$p(class = "text-muted", "Confirm the design first.")
    })

    # The survey and the research question travel into the prompt that names
    #   the segments, into every reading of the results and into the report's
    #   framing, so they are collected once, field by field, and shown back.
    #   state$survey keeps the fields; state$context is the same thing as the
    #   prompts read it (survey_context_text() in core.R).

    # The seed values are isolated. Without that this block reads the same
    #   state the observers below write, so every keystroke rebuilt every box
    #   -- slow to type into, and it moves the cursor. Isolated, the block
    #   re-renders only when the design changes.
    output$context_box <- renderUI({
      req(state$design_dat)
      info <- isolate(state$survey %||% list())
      line <- function(id, label, placeholder)
        textInput(ns(id), label, value = info[[id]] %||% "", width = "100%",
                  placeholder = placeholder)
      tagList(
        tags$h4("Your survey and research question"),
        help_box("context"),
        fluidRow(
          column(6, line("survey", "Survey and year", "e.g. AmericasBarometer 2023")),
          column(6, line("population", "Country and population",
                         "e.g. adults living in Ecuador"))),
        line("topic", "What this battery asks about",
             "e.g. trust in public institutions"),
        # Asked here rather than at the report, and deliberately. A question
        #   written after the results are known is a question chosen to match
        #   the answer. Written now, it can order the report without deciding
        #   what goes in it.
        textAreaInput(ns("question"), "Research question", width = "100%",
                      rows = 2, value = isolate(state$question %||% ""),
                      placeholder = paste(
                        "What you want this analysis to answer, e.g. which",
                        "groups distrust the justice system?")),
        textAreaInput(ns("notes"), "Anything else the names should reflect (optional)",
                      width = "100%", rows = 2, value = info$notes %||% "",
                      placeholder = paste(
                        "e.g. who reads the results, or terms your audience",
                        "uses for these groups")),
        actionButton(ns("save_context"), "Save"))
    })

    # Captured as it is typed, not only on the button: otherwise a question
    #   written and left while the analyst moved on is discarded silently. The
    #   button stays because an analyst wants to be told the thing was kept.
    # Debounced, because state$context is read by prompt builders on three
    #   other screens; writing it per keystroke invalidated them per character.
    CONTEXT_SETTLE <- 750

    typed <- debounce(reactive(list(
      info = map(set_names(names(SURVEY_FIELDS)), function(f) input[[f]] %||% ""),
      question = input$question %||% "")), CONTEXT_SETTLE)

    keep_context <- function(x) {
      state$survey <- x$info
      state$context <- survey_context_text(x$info)
      state$question <- x$question
    }

    observeEvent(typed(), keep_context(typed()), ignoreInit = TRUE)

    observeEvent(input$save_context, {
      keep_context(list(
        info = map(set_names(names(SURVEY_FIELDS)), function(f) input[[f]] %||% ""),
        question = input$question %||% ""))
      showNotification(
        if (nzchar(trimws(state$question)))
          "Saved. The names and the report will use your survey details and question."
        else "Saved. No research question set: the names will use the survey details only.",
        type = "message")
    })

    # ---- nonresponse codes -------------------------------------------------

    na_candidates <- reactive({
      req(state$raw, state$codebook)
      detect_na_codes(state$raw, candidate_items(state$codebook)$variable)
    })

    # A ticked code is blanked on every item in the battery, not only on the
    #   items that gave it a nonresponse label. Where the same number is a real
    #   answer somewhere else -- 8 as "no aplica" on one item and as a point on
    #   a nought-to-ten scale on another -- ticking it turns those answers into
    #   missing, and they read as item nonresponse from there on with nothing
    #   to say otherwise. The last column is the count, so the decision is made
    #   with it rather than after it.
    na_clash <- reactive({
      req(state$raw, state$codebook)
      na_code_conflicts(state$raw, candidate_items(state$codebook)$variable,
                        na_candidates()$code)
    })

    output$na_table <- renderTable({
      req(state$design_dat)
      na_candidates() |>
        left_join(na_clash(), by = "code") |>
        transmute(Code = code, Response = response, Source = source,
                  `Items affected` = n_items,
                  `Also a real answer` = if_else(
                    is.na(n_substantive), "\u2014",
                    paste0(n_substantive, " item(s), e.g. ", example)))
    })

    output$na_confirm <- renderUI({
      req(state$design_dat)
      cand <- na_candidates()
      clash <- na_clash()
      tagList(
        checkboxGroupInput(ns("na_codes"), NULL,
                           choices = set_names(cand$code,
                                               paste0(cand$code, " \u2014 ", cand$response)),
                           selected = cand$code, inline = TRUE),
        tags$p(class = "text-muted",
               "Unchecking a code keeps it as a substantive answer category."),
        if (nrow(clash))
          warn_box(
            "Codes ", paste(clash$code, collapse = ", "), " carry a real ",
            "answer label on at least one other item (",
            paste(clash$example, collapse = "; "), "). Leaving them ticked ",
            "blanks those answers as well, and the workflow will read them ",
            "as item nonresponse. Untick any code that is only missing on ",
            "some of the items, or choose a battery that does not mix them."))
    })

    # ---- items -------------------------------------------------------------

    output$item_picker <- renderUI({
      req(state$codebook)
      cand <- candidate_items(state$codebook)
      tagList(
        selectizeInput(ns("items"), "Battery", multiple = TRUE, width = "100%",
                       choices = set_names(cand$variable,
                                           paste0(cand$variable, " \u2014 ", cand$label)),
                       options = list(placeholder = "Choose the items")),
        checkboxInput(ns("complete"), "Fit on item-complete cases only",
                      value = TRUE),
        actionButton(ns("build"), "Summarise", class = "btn-primary"))
    })

    # Every failure here is a statement about the battery the analyst chose --
    #   a split ballot, an item nobody answered, too few complete responders --
    #   so it is shown rather than allowed to take the session down.
    observeEvent(input$build, {
      req(length(input$items) >= 3)
      map <- set_names(input$items, input$items)

      fr <- wise_try(build_item_frame(state$raw, map,
                                 na_codes = as.numeric(input$na_codes),
                                 complete_cases = isTRUE(input$complete)),
                "Summarising the battery")
      if (wise_failed(fr)) {
        state$item_frame <- NULL; state$item_summary <- NULL
        return()
      }

      state$item_frame <- fr
      state$item_summary <- item_summary(fr)
      # Carried forward: card 4 of the Workspace needs the same codes so a "don't
      #   know" is missing in a demographic exactly as it is in an item.
      state$na_codes <- as.numeric(input$na_codes)
    })

    # The help text appears only once there is something to read, so an empty
    #   screen is not also a wall of instructions.
    output$variation_block <- renderUI({
      req(state$item_frame)
      fr <- state$item_frame
      tagList(
        tags$h4("How people answered"),
        help_box("variation"),
        tags$p(tags$strong(format(sum(fr$in_analysis), big.mark = ",")),
               " of ", format(nrow(fr$item_dat), big.mark = ","),
               " respondents qualify for this battery."),
        plotOutput(ns("dist_plot"), height = "380px"),
        tableOutput(ns("item_tbl")))
    })

    output$dist_plot <- renderPlot({
      req(state$item_frame)
      plot_items(state$item_frame)
    }, bg = "white", res = 120)

    # modal_pct is the column to read: an item everyone answers the same way
    #   passes every fit statistic and carries no information about who differs.
    output$item_tbl <- renderTable({
      req(state$item_summary)
      state$item_summary |>
        transmute(Item = item, Categories = categories, Answered = answered,
                  `Shared with fewest` = min_shared,
                  `Missing %` = missing_pct, `Modal %` = modal_pct,
                  Flag = coalesce(flag, ""))
    }, width = "100%")

    # The battery is settled here. There is no model to choose between: this
    #   tool fits one, and whether a class model suits the battery is answered
    #   by the level-against-pattern ratio in the diagnostics after it is
    #   fitted, rather than guessed at from an eigenvalue beforehand.
    observeEvent(input$commit, {
      req(state$item_frame)
      showNotification(
        paste0("Battery set: ", length(state$item_frame$items),
               " items on ", format(sum(state$item_frame$in_analysis),
                                    big.mark = ","), " respondents."),
        type = "message")
    })
  })
}

# ---- mod_config --------------------------------------------------------

# Stage 4: review the specification and commit to it.

# The last point at which anything can be changed cheaply. After this the
#   search runs, and going back means going back through it. Domains are not
#   part of it: they are added on the Workspace and never change the model.

mod_config_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("gate")),
    uiOutput(ns("body"))
  )
}


mod_config_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    output$gate <- renderUI({
      missing <- c(
        if (is.null(state$design_dat)) "the design",
        if (is.null(state$item_frame)) "a battery")
      if (length(missing))
        tags$p(class = "text-muted",
               "Still to do: ", paste(missing, collapse = ", "), ".")
    })

    cfg <- reactive({
      req(state$design_dat, state$item_frame)
      build_cfg(state)
    })

    output$body <- renderUI({
      req(cfg())
      tagList(
        tags$h4("The analysis as configured"),
        help_box("config"),
        tableOutput(ns("summary")),

        tags$hr(),
        actionButton(ns("readback"), "Read this back in plain language"),
        tags$span(class = "text-muted", "  One call. Optional."),
        uiOutput(ns("readback_out")),

        tags$hr(),
        help_box("config_commit"),
        actionButton(ns("commit"), "Approve and write the configuration",
                     class = "btn-primary"),
        uiOutput(ns("written")))
    })

    output$summary <- renderTable({
      req(cfg())
      config_summary(state, cfg())
    }, width = "100%")

    # The model restates decisions it did not make. A paragraph that does not
    #   match the table above is a sign the configuration is not what the
    #   analyst thinks it is, which is worth one call to find out here rather
    #   than after the model is fitted.
    observeEvent(input$readback, {
      req(cfg())
      withProgress(message = "Reading back", value = 0.5, {
        res <- try(llm_write(
          prompt_config_readback(config_summary(state, cfg()),
                                 state$context %||% ""),
          "summary"), silent = TRUE)
        if (wise_failed(res)) return()
        state$config_readback <- res$summary
      })
    })

    output$readback_out <- renderUI({
      req(state$config_readback)
      advice_box(
        tags$p(state$config_readback),
        tags$p(class = "text-muted",
               "Check this against the table. If it describes something you ",
               "did not intend, go back rather than forward."))
    })

    observeEvent(input$commit, {
      req(cfg())
      cf <- cfg()
      stamp <- format(Sys.time(), "%Y-%m-%d %H:%M")

      # The choke point for the Design screen's STOP checks: a specification
      #   that cannot produce honest standard errors (a zero or negative
      #   weight, a singleton stratum) is refused here, before anything runs,
      #   and the analyst is sent back to fix it.
      blocked <- wise_try(assert_design_ok(state$design_checks),
                          "Approving the configuration")
      if (wise_failed(blocked)) {
        state$goto <- WISE_TABS[3]   # 2. Design
        return()
      }

      paths <- wise_try({
        p1 <- write_cfg(cf, wise_path("output", "cfg.R"))
        p2 <- write_data_dict(state, cf, wise_path("dict", "data-dict.yaml"))

        log_decision("scope", "Analysis configured",
                     decision = paste0(
                       "Battery of ", length(cf$items), " items, fitted on ",
                       sum(state$item_frame$in_analysis), " respondents."),
                     evidence = log_table(config_summary(state, cf)),
                     stamp = stamp)

        log_decision("design", "Design confirmed",
                     decision = paste0(
                       paste(names(state$design_map), "=", state$design_map,
                             collapse = ", "),
                       ". Variance: ", cfg_design_words(list(cfg = cf,
                         design_dat = state$design_dat))$method, "."),
                     evidence = log_table(state$design_checks), stamp = stamp)
        c(p1, p2)
      }, "Writing the configuration")

      if (wise_failed(paths)) return()

      # A model fitted under the previous configuration is not this
      #   configuration's model, so the intervals and everything after them
      #   are cleared. The search stays: the Workspace compares its key with
      #   the battery and file in front of it, and refuses a stale one.
      walk(c("model", "model_key", "model_dat", "model_accepted", "measure",
             "diag_reading", "items_decided", "scored", "score_design",
             "coverage", "quality", "shares", "domains", "domain_reads",
             "domain_draft"), function(nm) state[[nm]] <- NULL)
      state$cfg <- cf
      state$cfg_paths <- paths
      state$goto <- WISE_TABS[6]   # 5. Workspace
    })

    output$written <- renderUI({
      req(state$cfg_paths)
      tags$p(class = "text-success",
             "Configuration recorded. It goes into the report with the decision ",
             "log, which records what you chose and the evidence you had.")
    })
  })
}
